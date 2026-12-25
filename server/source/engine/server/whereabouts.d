/// Knows which account is where, decides when somebody goes to another area, and carries messages between the gate and the areas.
module engine.server.whereabouts;

import engine.core.bytes : ByteWriter, WireException;
import engine.game.changing : classToBe;
import engine.game.defs : ClassId, Stat, TalentId;
import engine.game.world : World;
import engine.game.worldrows : WorldTables;
import engine.protocol;
import engine.protocol.schema : Direction, Opcode, State;
import wire = engine.protocol.messages;
import engine.server.area : Area;
import engine.server.areamaker : AreaMaker, Running;
import engine.server.arearows : AreaEntry;
import engine.server.characters : AreaEnd, Characters, Made, Rating;
public import engine.server.entrants : Entrants;        // it is made with one
import engine.server.duels : Duels;
import engine.server.errands : Errands;
import engine.server.gate : FromGate, Gate;
import engine.server.honours : Honours;
import engine.server.items.desk : Desk;
import engine.server.items.forgedesk : ForgeDesk;
import engine.server.levels : Levels;
import engine.server.parties : Parties, PartyRulesDef;
import engine.server.presence : Presence;
import engine.server.proposals : Proposals;
import engine.server.reading : Reader;
import engine.server.seats : Seats;
import engine.server.travel : Person, Travel;
import engine.server.wholes : follow, wornBy;
import engine.server.worlds : Worlds;
import std.algorithm : map, sort;
import std.array : array;

final class Whereabouts
{
    package AreaMaker maker;
    package Characters characters;
    package const Entrants entrants;
    package Travel travel;
    package Presence presence;
    package Person[ulong] people;   /// by account
    package Person[uint] present;   /// by session, those with a connection
    package Parties parties;
    package Errands errands;
    package Duels duels;
    package Seats seats;
    package Proposals proposals;    /// for a match
    package Worlds worlds;
    package Honours honours;
    package Levels levels;
    package Desk desk;
    package ForgeDesk forge;
    private double now = 0;

    this(AreaMaker maker, Characters characters, const Entrants entrants, const PartyRulesDef party, const WorldTables worldRows = WorldTables.init)
    {
        this.maker = maker;
        this.characters = characters;
        this.entrants = entrants;
        travel = Travel(maker);
        presence = new Presence(characters);
        parties = new Parties(presence, party);
        errands = new Errands(this, party.journeyMs);
        duels = new Duels(this, party);
        seats = new Seats(this, party.inviteMs);
        proposals = new Proposals(this);
        worlds = new Worlds(this, worldRows, maker.movement);
        honours = new Honours(this);
        levels = new Levels(this);
        desk = new Desk(this, maker.items);
        forge = new ForgeDesk(this, party, maker.items.forging);
    }

    /// One step: what came in, the rules, and what goes out.
    void step(Gate gate, const FromGate[] events, double now)
    {
        this.now = now;
        const here = characters.step(now);
        maker.run = characters.run;
        presence.step(now);
        parties.step(now);
        foreach (account; here)
            if (auto person = account in people)
                list(gate, *person);
        foreach (one; characters.made)
            if (auto person = one.account in people)
                made(gate, *person, one.made);
        foreach (one; characters.rated)
            if (auto person = one.account in people)
                if (!person.loading || person.isListed)     // or they hear of it with all the others
                    tell(gate, *person, Ratings(true, [newsOf(one.rating)]));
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
        foreach (account; parties.takeChanged)     // with others beside them they look for something else
            if (auto person = account in people)
                proposals.stop(*person, Proposals.Told.all);
        proposals.step(now);
        duels.step(now);
        worlds.step(now);
        foreach (one; maker.running)
        {
            one.area.advance();
            levels.follow(one);
            if (one.area.isOver && one.endedAt != one.endedAt)
            {
                one.endedAt = now;
                const end = endOf(one);
                const gives = levels.happened(one, end);        // each of these saves it with whatever else it saves, and only one of them does
                if (end.parts.length)       // otherwise nobody was there for long enough
                    characters.ended(end, gives);
                else if (!one.row.mission)
                    characters.earn(gives);
                if (!honours.ended(one, end, gives))
                    errands.ended(one, end, gives);
                duels.ended(one, end);
            }
        }
        foreach (person; present)
            if (person.where && !person.loading)
                foreach (ref message; person.where.area.take(person.unit))
                    gate.send(person.session, message.op, message.channel, message.body_);
        duels.tell(gate);
        worlds.tell(gate);
        foreach (person; present)
            if (!person.loading)
            {
                presence.arrive(person.account, person.where ? person.where.row.area.map.value : 0);
                parties.arrive(person.account, person.where ? person.where.number.area : 0);
                if (person.where)
                    this.follow(gate, person);
            }
        parties.report(&newsOf);
        errands.step(now);                  // whoever has just come is told of their area before
        seats.step(now);
        honours.step(now);
        levels.step(now);
        desk.step();
        forge.step(now);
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
        parties.leave(account);
        honours.lose(account);
        levels.lose(account);
        desk.lose(account);
        forge.lose(account);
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
        RatingRow[] ratings;
        foreach (ref one; characters.ratings(person.account))
            ratings ~= newsOf(one);
        ratings.sort!((a, b) => a.size < b.size);
        if (ratings.length)
            tell(gate, person, Ratings(false, ratings));
        goIn(gate, person);
    }

    private static RatingRow newsOf(const Rating one)
    {
        import std.algorithm : clamp;
        import std.math : lround;

        static ushort whole(double rating) { return cast(ushort) lround(rating.clamp(0, ushort.max)); }
        return RatingRow(one.size, whole(one.now.rating), whole(one.before), one.played, one.won);
    }

    package void describe(Gate gate, const Person person)
    {
        const one = characters.of(person.account);
        tell(gate, person, wire.Characters(one.number ? [wire.CharacterRow(one.name, one.class_.value, one.played, maker.vowOf(one.kept).value)] : null));
    }

    package void create(Gate gate, Person person, in CreateCharacter m)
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
    package void goIn(Gate gate, Person person)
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
        if (characters.of(person.account).worn.length)
            tell(gate, person, this.wornBy(person));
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
            bringKept(person);
            return;
        }
        person.character = character;
        settle(person);
    }

    /// What they keep, for a unit that has stood there without them: they may have chosen it since.
    package void bringKept(Person person)
    {
        foreach (id; characters.of(person.account).kept)
            person.where.area.receive(person.unit, wire.ChooseTalent(id.value));
    }

    /// The unit stays, and stands. What it waited for is forgotten.
    private void lose(uint session, double now)
    {
        auto person = find(session);
        if (!person)
            return;
        stopSeeking(person);
        errands.lose(person.account);
        honours.lose(person.account);
        levels.lose(person.account);
        desk.lose(person.account);
        forge.lose(person.account);
        presence.leave(person.account);
        parties.leave(person.account);
        present.remove(session);
        person.session = 0;
        if (!person.loading)
            person.lostAt = now;    // who only chose has been away since before
        person.loading = false;
        if (person.where)
            person.where.area.leave(person.unit);
    }

    /// Where nobody can win, or to the next match if there is no such place.
    package void settle(Person person)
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
            proposals.enter(person);
        }
    }

    /// How this one ended, with everybody whose seat it was to the end, each as the class that they chose last. Where one may leave, with whoever was there for long enough.
    package AreaEnd endOf(const Running one)
    {
        AreaEnd as(AreaEnd.Part[] parts) 
        {
            return AreaEnd(one.number, one.row.kind.entry, cast(ubyte) one.row.area.perSide, one.row.kind.rated, one.area.winner, one.area.state.verdicts.dup, parts);
        }
        if (one.row.kind.mayLeave)
            return as(seats.partsOf(one));
        Person[] those;
        foreach (person; people)
            if (person.where is one)
                those ~= person;
        those.sort!((a, b) => a.unit.value < b.unit.value);
        AreaEnd.Part[] parts;
        foreach (person; those)
            parts ~= AreaEnd.Part(person.account, one.area.state.unit(person.unit).side, classToBe(one.area.state.unit(person.unit)));
        return as(parts);
    }

    /// For everybody on their ticket.
    package void stopSeeking(Person person)
    {
        proposals.stop(person);
    }

    /// What somebody is told of another in their party.
    private MemberNews newsOf(ulong listener, ulong member)
    {
        import std.math : ceil;
        MemberNews news;
        const who = member in people, other = listener in people;
        if (!who || !who.where)
            return news;
        const unit = &who.where.area.state.unit(who.unit);
        news.map = who.where.row.area.map.value;
        news.unit = other && other.where is who.where ? who.where.area.numberOf(who.unit) : 0;
        news.health = cast(ubyte) ceil(255.0 * unit.health / unit.stat(Stat.maxHealth));
        news.dead = !unit.alive;
        return news;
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
            const isHere = person.isHere;
            const waits = isHere || !kind.waitMs || (now - person.lostAt) * 1000 < kind.waitMs;
            if (kind.ends)
                person.where.isNeeded |= isHere || person.session && person.where.area.isOver || waits && !person.where.area.isOver;
            else if (!waits)
                travel.letGo(person);
        }
        foreach (person; people)
            if (person.session && person.where && person.where.row.kind.ends && !person.where.isNeeded)
            {
                errands.left(person);
                travel.letGo(person);
            }
        maker.close(one => one.row.kind.ends ? !one.isNeeded : !one.kept && maker.isSpare(one));
        Person[] gone;
        foreach (person; people)
            if (!person.session && !person.goal && (!person.where || person.where.row.kind.ends && !person.where.isNeeded))
                gone ~= person;
        foreach (person; gone)
        {
            errands.left(person);
            travel.keep(person, null);
            presence.forget(person.account);
            characters.forget(person.account);
            errands.forget(person.account);
            honours.forget(person.account);
            levels.forget(person.account);
            desk.forget(person.account);
            people.remove(person.account);
        }
    }

    private void pass(Gate gate, const ref FromGate event)
    {
        auto person = find(event.session);
        const isChoice = event.op == Opcode.createCharacter || event.op == Opcode.playCharacter || event.op == Opcode.chooseTalent && person && person.loading;
        const isSocial = event.op == Opcode.speak || event.op == Opcode.relate || event.op == Opcode.report
            || event.op == Opcode.partyWish || event.op == Opcode.answer;
        if (!person || (isChoice ? !person.loading : isSocial ? person.loading : !person.where))
            return;                 // sent before they learned that the match is gone, or twice
        auto reader = Reader(this, person, gate);
        try
            Dispatcher!(Direction.toServer, Reader).dispatch(reader, isChoice ? State.loggedIn : State.inArea, event.op, event.body_);
        catch (WireException)
            gate.dismiss(event.session, GoodbyeReason.badMessage);
    }

    package static void tell(T)(Gate gate, const Person person, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        gate.send(person.session, messageInfoFor!T.op, messageInfoFor!T.channel, writer.bytes);
    }
}
