/// Knows which account is where, decides when somebody goes to another area, and carries messages between the gate and the areas.
module engine.server.whereabouts;

import engine.core.bytes : ByteWriter, WireException;
import engine.game.defs : ClassId, TalentId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.schema : Direction, Opcode, State;
import wire = engine.protocol.messages;
import engine.server.area : Area;
import engine.server.areamaker : AreaMaker, Running;
import engine.server.arearows : AreaEntry;
import engine.server.characters : AreaEnd, Characters, Made, Storage;
public import engine.server.entrants : Entrants;        // it is made with one
import engine.server.gate : FromGate, Gate;
import engine.server.presence : Presence;
import engine.server.travel : Person, Travel;
import std.algorithm : min, remove, sort;

final class Whereabouts
{
    private AreaMaker maker;
    private Characters characters;
    private const Entrants entrants;
    private Travel travel;
    private Presence presence;
    private Person[ulong] people;   /// by account
    private Person[uint] present;   /// by session, those with a connection
    private Person[] seekers;       /// of a match, the first who asked first
    private double now = 0;

    this(AreaMaker maker, Characters characters, const Entrants entrants)
    {
        this.maker = maker;
        this.characters = characters;
        this.entrants = entrants;
        travel = Travel(maker);
        presence = new Presence(characters);
    }

    /// One step: what came in, the rules, and what goes out.
    void step(Gate gate, const FromGate[] events, double now)
    {
        this.now = now;
        const here = characters.step(now);
        maker.run = characters.run;
        presence.step(now);
        foreach (account; here)
            if (auto person = account in people)
                list(gate, *person);
        foreach (one; characters.made)
            if (auto person = one.account in people)
                made(gate, *person, one.made);
        foreach (account; characters.turnedAway)
            if (auto person = account in people)
                gate.dismiss(person.session, GoodbyeReason.noStorage);
        foreach (ref event; events)
            final switch (event.kind)
            {
            case FromGate.Kind.arrived:
                arrive(event.session, event.account);
                break;
            case FromGate.Kind.left:
                lose(event.session, now);
                break;
            case FromGate.Kind.message:
                pass(gate, event);
                break;
            }
        beginMatches();
        foreach (one; maker.running)
        {
            one.area.advance();
            if (one.area.isOver && one.endedAt != one.endedAt)
            {
                one.endedAt = now;
                characters.ended(endOf(one));
            }
        }
        foreach (person; present)
            if (person.where && !person.loading)
                foreach (ref message; person.where.area.take(person.unit))
                    gate.send(person.session, message.op, message.channel, message.body_);
        foreach (person; present)
            if (!person.loading)
                presence.arrive(person.account, person.where ? person.where.row.area.map.value : 0);
        foreach (ref letter; presence.take)
            if (auto person = letter.account in people)
                gate.send(person.session, letter.op, letter.channel, letter.body_);
        tidy(now);
    }

    uint tickOf(uint session)
    {
        const person = find(session);
        return person && person.where ? person.where.area.now : 0;
    }

    /// Read-only, for comparing a rehearsal against the rules at the end of a step.
    const(World) stateOf(uint session)
    {
        const person = find(session);
        return person && person.where ? person.where.area.state : null;
    }

    /// Matches that are played.
    size_t count() const
    {
        import std.algorithm : count;
        return maker.running.count!(one => one.row.kind.entry == AreaEntry.queue);
    }

    private Person find(uint session)
    {
        auto found = session in present;
        return found ? *found : null;
    }

    /// Being loaded. A unit that waits for them goes on waiting, however long it takes.
    private void arrive(uint session, ulong account)
    {
        auto known = account in people;
        auto person = known ? *known : (people[account] = new Person(account));
        if (person.session && !person.loading)
            person.lostAt = now;    // the line before this one ends here
        present.remove(person.session);
        presence.leave(account);
        present[session] = person;
        person.session = session;
        person.loading = true;
        person.isListed = person.makes = person.wants = false;
        characters.load(account);
    }

    /// Loaded, or it has changed: whom they have.
    private void list(Gate gate, Person person)
    {
        if (!person.loading)
            return;                 // gone again
        person.isListed = true;
        describe(gate, person);
        goIn(gate, person);
    }

    private void describe(Gate gate, const Person person)
    {
        const one = characters.of(person.account);
        tell(gate, person, wire.Characters(one.number ? [wire.CharacterRow(one.name, one.class_.value, one.played, one.vow.value)] : null));
    }

    /// It is the character's from now on. The unit takes it when there is calm around it, and in a match the next one begins with it.
    private void swear(Gate gate, Person person, TalentId vow)
    {
        if (person.loading && !person.isListed)
            throw new WireException("it does not know yet whom they have");
        if (!characters.of(person.account).number || characters.of(person.account).vow == vow)
            return;
        characters.swear(person.account, vow);
        if (person.loading)
            describe(gate, person);
    }

    private void create(Gate gate, Person person, in CreateCharacter m)
    {
        if (!person.isListed || person.makes)
            throw new WireException("it does not know yet whom they have");
        const name = tidyName(m.name), class_ = ClassId(m.class_);
        const result = characters.of(person.account).number ? CharacterResult.hasCharacter : entrants.faultOf(name, class_);
        if (result != CharacterResult.created)
        {
            tell(gate, person, CharacterAnswer(m.request, result));
            return;
        }
        person.makes = true;
        person.request = m.request;
        characters.create(person.account, name, class_);
    }

    private void made(Gate gate, Person person, Made made)
    {
        if (!person.loading || !person.makes)
            return;
        person.makes = false;
        tell(gate, person, CharacterAnswer(person.request, made == Made.nameTaken ? CharacterResult.nameTaken : made == Made.hasOne ? CharacterResult.hasCharacter : CharacterResult.created));
        list(gate, person);
    }

    /// As they asked, once it is known whom they have.
    private void goIn(Gate gate, Person person)
    {
        if (!person.wants || !person.isListed || person.makes)
            return;
        person.wants = false;
        const isThere = characters.of(person.account).number != 0;
        if (!isThere || !entrants.mayPlay(person.wish))
        {
            tell(gate, person, CharacterAnswer(person.request, isThere ? CharacterResult.badClass : CharacterResult.noCharacter));
            return;
        }
        characters.play(person.account, person.wish);
        admit(person);
    }

    /// Back to the unit that waits, or somebody new.
    private void admit(Person person)
    {
        person.loading = false;
        if (person.goal)
            return;                 // they are told everything when they enter
        const character = characters.of(person.account);
        bool isSame() { return person.character.number == character.number && person.character.class_ == character.class_; }
        // In a match a seat stays what it was. Elsewhere another character is another one.
        if (person.where && !person.where.area.isOver && (person.where.row.kind.ends || isSame))
        {
            person.where.area.enter(person.unit);
            if (character.vow)          // they may have sworn it since
                person.where.area.receive(person.unit, wire.ChooseTalent(character.vow.value));
            return;
        }
        person.character = character;
        settle(person);
    }

    /// The unit stays, and stands. What it waited for is forgotten.
    private void lose(uint session, double now)
    {
        auto person = find(session);
        if (!person)
            return;
        seek(person, false);
        presence.leave(person.account);
        present.remove(session);
        person.session = 0;
        if (!person.loading)
            person.lostAt = now;    // who only chose has been away since before
        person.loading = false;
        if (person.where)
            person.where.area.leave(person.unit);
    }

    /// Where nobody can win, or to the next match if there is no such place.
    private void settle(Person person)
    {
        if (const plan = maker.first(AreaEntry.login))
        {
            travel.reserve(person, plan);
            travel.letGo(person);
            travel.enter(person);
        }
        else
        {
            travel.letGo(person);
            seek(person, true);
        }
    }

    /// How this one ended, with everybody whose seat it was to the end.
    private AreaEnd endOf(const Running one)
    {
        Person[] those;
        foreach (person; people)
            if (person.where is one)
                those ~= person;
        those.sort!((a, b) => a.unit.value < b.unit.value);
        AreaEnd.Part[] parts;
        foreach (person; those)
            parts ~= AreaEnd.Part(person.account, one.area.state.unit(person.unit).side);
        return AreaEnd(one.number, one.row.kind.entry, one.area.winner, one.area.state.verdicts.dup, parts);
    }

    private void seek(Person person, bool on)
    {
        seekers = seekers.remove!(one => one is person);
        if (!on)
            return;
        seekers ~= person;
        person.soughtAt = now;
    }

    private void beginMatches()
    {
        const plan = maker.first(AreaEntry.queue);
        if (!plan || characters.storage == Storage.away)
            return;                 // whoever seeks one goes on seeking
        const needed = maker.playersFor(plan);
        bool isAlone() { return maker.hasOpponents && plan.kind.aloneMs && seekers.length && (now - seekers[0].soughtAt) * 1000 >= plan.kind.aloneMs; }
        while (seekers.length >= needed || isAlone)
        {
            const some = min(needed, seekers.length);
            auto players = seekers[0 .. some].dup;
            seekers = seekers[some .. $].dup;
            foreach (person; players)
                person.character = characters.of(person.account);
            travel.reserve(players, plan);
            foreach (person; players)
            {
                travel.letGo(person);
                travel.enter(person);
            }
        }
    }

    /// Who goes back after a match, who has been away for too long, and what nobody needs any more.
    private void tidy(double now)
    {
        Person[] back;
        foreach (person; people)
            if (person.where && now - person.where.endedAt > person.where.row.kind.restMs / 1000.0)
                back ~= person;
        back.sort!((a, b) => a.unit.value != b.unit.value ? a.unit.value < b.unit.value : a.account < b.account);
        foreach (person; back)
        {
            if (person.session && !person.loading)
            {
                person.character = characters.of(person.account);     // they may have come back to the match as another one
                settle(person);
            }
            else
                travel.letGo(person);
        }
        foreach (one; maker.running)
            one.isNeeded = false;
        foreach (person; people)
        {
            if (person.goal)
                person.goal.isNeeded = true;
            if (!person.where)
                continue;
            const kind = &person.where.row.kind;
            const isHere = person.session && !(person.loading && person.isListed && !person.wants);       // whoever still chooses is not
            const waits = isHere || !kind.waitMs || (now - person.lostAt) * 1000 < kind.waitMs;
            if (kind.ends)
                person.where.isNeeded |= isHere || person.session && person.where.area.isOver || waits && !person.where.area.isOver;
            else if (!waits)
                travel.letGo(person);
        }
        foreach (person; people)
            if (person.session && person.where && person.where.row.kind.ends && !person.where.isNeeded)
                travel.letGo(person);
        maker.close(one => one.row.kind.ends ? !one.isNeeded : !one.kept && maker.isSpare(one));
        Person[] gone;
        foreach (person; people)
            if (!person.session && !person.goal && (!person.where || person.where.row.kind.ends && !person.where.isNeeded))
                gone ~= person;
        foreach (person; gone)
        {
            travel.keep(person, null);
            presence.forget(person.account);
            characters.forget(person.account);
            people.remove(person.account);
        }
    }

    private void pass(Gate gate, const ref FromGate event)
    {
        auto person = find(event.session);
        const isChoice = event.op == Opcode.createCharacter || event.op == Opcode.playCharacter || event.op == Opcode.chooseTalent && person && person.loading;
        const isSocial = event.op == Opcode.speak || event.op == Opcode.relate || event.op == Opcode.report;
        if (!person || (isChoice ? !person.loading : isSocial ? person.loading : !person.where))
            return;                 // sent before they learned that the match is gone, or twice
        auto reader = Reader(this, person, gate);
        try
            Dispatcher!(Direction.toServer, Reader).dispatch(reader, isChoice ? State.loggedIn : State.inArea, event.op, event.body_);
        catch (WireException)
            gate.dismiss(event.session, GoodbyeReason.badMessage);
    }

    private static void tell(T)(Gate gate, const Person person, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        gate.send(person.session, messageInfoFor!T.op, messageInfoFor!T.channel, writer.bytes);
    }

    /// Gives each message to the area. Those of the gate never come here.
    private static struct Reader
    {
        private Whereabouts all;
        private Person person;
        private Gate gate;

        // Decode even while waiting, so malformed commands are still rejected.
        private void command(T)(in T message)
        {
            if (person.where.area.acceptsCommands(person.unit))
                person.where.area.receive(person.unit, message);
        }

        @Handles(messageInfoFor!CreateCharacter.states) void on(in CreateCharacter m) { all.create(gate, person, m); }

        @Handles(messageInfoFor!PlayCharacter.states) void on(in PlayCharacter m)
        {
            person.wants = true;
            person.wish = ClassId(m.class_);
            person.request = m.request;
            all.goIn(gate, person);
        }

        @Handles(messageInfoFor!AreaReady.states) void on(in AreaReady m) { person.where.area.ready(person.unit, m.matchId); }
        @Handles(messageInfoFor!Hello.states) void on(in Hello m) { assert(0); }
        @Handles(messageInfoFor!Ping.states) void on(in Ping m) { assert(0); }
        @Handles(messageInfoFor!Goodbye.states) void on(in Goodbye m) { assert(0); }
        @Handles(messageInfoFor!MoveInput.states) void on(in MoveInput m) { command(m); }
        @Handles(messageInfoFor!CastSpell.states) void on(in CastSpell m) { command(m); }
        @Handles(messageInfoFor!StopCasting.states) void on(in StopCasting m) { command(m); }
        @Handles(messageInfoFor!SetAttack.states) void on(in SetAttack m) { command(m); }
        @Handles(messageInfoFor!CancelAura.states) void on(in CancelAura m) { command(m); }
        @Handles(messageInfoFor!ChooseTalent.states) void on(in ChooseTalent m)
        {
            if (all.maker.isVow(TalentId(m.talent)))
                all.swear(gate, person, TalentId(m.talent));
            if (person.loading)
                return;
            if (all.maker.isVow(TalentId(m.talent)))
                person.where.area.receive(person.unit, m);      // the character has it, so the unit must hear of it at any time
            else
                command(m);
        }

        @Handles(messageInfoFor!SetTarget.states) void on(in SetTarget m) { command(m); }

        @Handles(messageInfoFor!Talk.states) void on(in Talk m)
        {
            if (person.where.area.acceptsCommands(person.unit))
                person.where.area.receive(person.unit, m, all.characters.played(person.account));
        }

        @Handles(messageInfoFor!Speak.states) void on(in Speak m)
        {
            const where = person.where;
            ulong[] near(float yards)
            {
                ulong[] found;
                foreach (other; all.present)
                    if (where && other.where is where && !other.loading && where.area.isNear(person.unit, other.unit, yards))
                        found ~= other.account;
                return found;
            }
            all.presence.speak(person.account, m, !where || where.area.state.unit(person.unit).alive, where ? where.area.numberOf(person.unit) : 0, &near);
        }

        @Handles(messageInfoFor!Relate.states) void on(in Relate m) { all.presence.relate(person.account, m); }
        @Handles(messageInfoFor!Report.states) void on(in Report m) { all.presence.report(person.account, m); }

        /// Nobody leaves a match for the next one.
        @Handles(messageInfoFor!SeekMatch.states) void on(in SeekMatch m)
        {
            if (person.where.area.acceptsCommands(person.unit) && !person.where.row.kind.ends)
                all.seek(person, m.on);
        }
    }
}
