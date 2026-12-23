/// Knows which account is where, moves people from one area to another, and carries messages between the gate and the areas.
module engine.server.whereabouts;

import engine.core.bytes : WireException;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.schema : Direction, State;
import engine.server.area : Area;
import engine.server.areamaker : AreaMaker, Running;
import engine.server.characters : Character, Characters;
import engine.server.gate : FromGate, Gate;
import std.algorithm : canFind, min, remove, sort;

/// Between the end of a match and the way back. Ours.
private enum double restSeconds = 10;

final class Whereabouts
{
    /// One account that is in an area or waits for one. Nobody is ever in two.
    private static final class Person
    {
        ulong account;
        uint session;               /// 0 while there is no connection
        double lostAt;              /// since when
        bool loading;               /// logged in, and characters has not answered yet
        Character character;
        Running where;
        UnitId unit;
        double soughtAt;            /// a match, since when
        uint played;                /// matches, to their end, for as long as they stay
        Running home;               /// the last one without an end, to go back to
    }

    private AreaMaker maker;
    private Characters characters;
    private Person[] people;
    private Person[] seekers;       /// of a match, the first who asked first
    private double now = 0;

    this(AreaMaker maker, Characters characters)
    {
        this.maker = maker;
        this.characters = characters;
    }

    /// One step: what came in, the rules, and what goes out.
    void step(Gate gate, const FromGate[] events, double now)
    {
        this.now = now;
        const here = characters.step();
        maker.run = characters.run;
        foreach (account; here)
            admit(account);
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
                one.endedAt = now;
        }
        foreach (person; people)
            if (person.session && person.where && !person.loading)
                foreach (ref message; person.where.area.take(person.unit))
                    gate.send(person.session, message.op, message.channel, message.body_);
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
        return maker.running.count!(one => one.row.kind.ends);
    }

    private Person find(uint session)
    {
        foreach (person; people)
            if (person.session == session)
                return person;
        return null;
    }

    private Person of(ulong account)
    {
        foreach (person; people)
            if (person.account == account)
                return person;
        return null;
    }

    /// Being loaded. A unit that waits for them goes on waiting, however long it takes.
    private void arrive(uint session, ulong account)
    {
        auto person = of(account);
        if (!person)
        {
            person = new Person;
            person.account = account;
            people ~= person;
        }
        person.session = session;
        person.loading = true;
        characters.load(account);
    }

    /// Loaded: back to the unit that waits, or somebody new.
    private void admit(ulong account)
    {
        auto person = of(account);
        if (!person || !person.loading)
            return;                 // gone again
        person.loading = false;
        const character = characters.of(account);
        bool isSame() { return person.character.number == character.number && person.character.class_ == character.class_; }
        // In a match a seat stays what it was. Elsewhere another character is another one.
        if (person.where && !person.where.area.isOver && (person.where.row.kind.ends || isSame))
        {
            person.where.area.enter(person.unit);
            return;
        }
        if (person.where && person.where.area.isOver)
            person.played++;
        takeOut(person);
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
        person.session = 0;
        person.loading = false;
        person.lostAt = now;
        if (person.where)
            person.where.area.leave(person.unit);
    }

    /// Where nobody can win, or to the next match if there is no such place.
    private void settle(Person person)
    {
        if (const plan = maker.first(false))
        {
            person.where = person.home = maker.join(plan, person.home, person.character, person.unit);
            person.where.area.enter(person.unit);
        }
        else
            seek(person, true);
    }

    private void takeOut(Person person)
    {
        if (person.where && !person.where.area.isOver)
            person.where.area.remove(person.unit);
        person.where = null;
        person.unit = UnitId.init;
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
        const plan = maker.first(true);
        if (!plan)
            return;
        const needed = maker.playersFor(plan);
        bool isAlone() { return maker.hasOpponents && plan.kind.aloneMs && seekers.length && (now - seekers[0].soughtAt) * 1000 >= plan.kind.aloneMs; }
        while (seekers.length >= needed || isAlone)
        {
            const some = min(needed, seekers.length);
            auto players = seekers[0 .. some].dup;
            seekers = seekers[some .. $].dup;
            Character[] team;
            foreach (person; players)
            {
                takeOut(person);
                person.character = characters.of(person.account);
                team ~= person.character;
            }
            auto match = maker.open(plan, team);
            foreach (i, person; players)
            {
                person.where = match;
                person.unit = UnitId(cast(uint) i + 1);
                match.area.enter(person.unit);
            }
        }
    }

    /// Who goes back after a match, who has been away for too long, and what nobody needs any more.
    private void tidy(double now)
    {
        Person[] back;
        foreach (person; people)
            if (person.where && now - person.where.endedAt > restSeconds)
                back ~= person;
        back.sort!((a, b) => a.unit.value < b.unit.value);
        foreach (person; back)
        {
            person.played++;
            takeOut(person);
            if (person.session && !person.loading)
            {
                person.character = characters.of(person.account);     // they may have come back to the match as another one
                settle(person);
            }
        }
        foreach (person; people)
            if (!person.session && person.where)
            {
                const waits = person.where.row.kind.waitMs;
                if (waits && !person.where.row.kind.ends && (now - person.lostAt) * 1000 >= waits)
                    takeOut(person);
            }
        maker.close((one) => one.row.kind.ends ? !people.canFind!(person => person.where is one
                && (person.session || !one.area.isOver && (now - person.lostAt) * 1000 < one.row.kind.waitMs))
            : maker.isSpare(one) && !people.canFind!(person => person.where is one || person.home is one));
        bool isGone(Person person) { return !person.session && (!person.where || !maker.running.canFind!(one => one is person.where)); }
        foreach (person; people)
            if (isGone(person))
                characters.forget(person.account);
        people = people.remove!isGone;
    }

    private void pass(Gate gate, const ref FromGate event)
    {
        auto person = find(event.session);
        if (!person || !person.where)
            return;                 // sent before they learned that the match is gone
        auto reader = Reader(this, person);
        try
            Dispatcher!(Direction.toServer, Reader).dispatch(reader, State.inArea, event.op, event.body_);
        catch (WireException)
            gate.dismiss(event.session, GoodbyeReason.badMessage);
    }

    /// Gives each message to the area. Those of the gate never come here.
    private static struct Reader
    {
        private Whereabouts all;
        private Person person;

        // Decode even while waiting, so malformed commands are still rejected.
        private void command(T)(in T message)
        {
            if (person.where.area.acceptsCommands(person.unit))
                person.where.area.receive(person.unit, message);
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
        @Handles(messageInfoFor!ChooseTalent.states) void on(in ChooseTalent m) { command(m); }
        @Handles(messageInfoFor!SetTarget.states) void on(in SetTarget m) { command(m); }

        @Handles(messageInfoFor!Talk.states) void on(in Talk m)
        {
            if (person.where.area.acceptsCommands(person.unit))
                person.where.area.receive(person.unit, m, person.played);
        }

        /// Nobody leaves a match for the next one.
        @Handles(messageInfoFor!SeekMatch.states) void on(in SeekMatch m)
        {
            if (person.where.area.acceptsCommands(person.unit) && !person.where.row.kind.ends)
                all.seek(person, m.on);
        }
    }
}
