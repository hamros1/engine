/// Knows which account is where, moves people from one area to another, and carries messages between the gate and the areas.
module engine.server.whereabouts;

import engine.core.bytes : WireException;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.schema : Direction, State;
import engine.server.area : Area;
import engine.server.areamaker : AreaMaker, Character, Running;
import engine.server.arearows : AreaEntry;
import engine.server.gate : FromGate, Gate;
import std.algorithm : canFind, min, remove, sort;

final class Whereabouts
{
    /// One account that is in an area or waits for one. Nobody is ever in two.
    private static final class Person
    {
        ulong account;
        uint session;               /// 0 while there is no connection
        double lostAt;              /// since when
        Character character;
        Running where;
        UnitId unit;
        double soughtAt;            /// a match, since when
        uint played;                /// matches, to their end, for as long as they stay
        Running home;               /// the last one without an end, to go back to
    }

    private AreaMaker maker;
    private Character delegate(ulong account) characterOf;
    private Person[] people;
    private Person[] seekers;       /// of a match, the first who asked first
    private double now = 0;

    this(AreaMaker maker, Character delegate(ulong account) characterOf)
    {
        this.maker = maker;
        this.characterOf = characterOf;
    }

    /// One step: what came in, the rules, and what goes out.
    void step(Gate gate, const FromGate[] events, double now)
    {
        this.now = now;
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
            if (person.session && person.where)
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
        return maker.running.count!(one => one.row.kind.entry == AreaEntry.queue);
    }

    private Person find(uint session)
    {
        foreach (person; people)
            if (person.session == session)
                return person;
        return null;
    }

    /// Back to the unit that waits, or somebody new.
    private void arrive(uint session, ulong account)
    {
        const character = characterOf(account);
        Person person;
        foreach (one; people)
            if (one.account == account)
                person = one;
        // In a match a seat stays what it was. Elsewhere another character is another one.
        if (person && person.where && !person.where.area.isOver && (person.where.row.kind.ends || person.character == character))
        {
            person.session = session;
            person.where.area.enter(person.unit);
            return;
        }
        if (person)
        {
            if (person.where && person.where.area.isOver)
                finish(person);
            takeOut(person);
        }
        else
        {
            person = new Person;
            person.account = account;
            people ~= person;
        }
        person.session = session;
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
        person.lostAt = now;
        if (person.where)
            person.where.area.leave(person.unit);
    }

    /// Where nobody can win, or to the next match if there is no such place.
    private void settle(Person person)
    {
        if (const plan = maker.first(AreaEntry.login))
        {
            person.where = person.home = maker.join(plan, person.home, person.character, person.unit);
            person.where.area.enter(person.unit);
        }
        else
            seek(person, true);
    }

    /// Only matches count: other places end too.
    private void finish(Person person)
    {
        if (person.where.row.kind.entry == AreaEntry.queue)
            person.played++;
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
        const plan = maker.first(AreaEntry.queue);
        if (!plan)
            return;
        const needed = maker.playersFor(plan);
        bool isAlone() { return maker.hasOpponents && plan.kind.aloneMs && seekers.length && (now - seekers[0].soughtAt) * 1000 >= plan.kind.aloneMs; }
        while (seekers.length >= needed || isAlone)
        {
            const some = min(needed, seekers.length);
            auto players = seekers[0 .. some].dup;
            seekers = seekers[some .. $].dup;
            Character[] characters;
            foreach (person; players)
            {
                takeOut(person);
                person.character = characterOf(person.account);
                characters ~= person.character;
            }
            auto match = maker.open(plan, characters);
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
            if (person.where && now - person.where.endedAt > person.where.row.kind.restMs / 1000.0)
                back ~= person;
        back.sort!((a, b) => a.unit.value < b.unit.value);
        foreach (person; back)
        {
            finish(person);
            takeOut(person);
            if (person.session)
            {
                person.character = characterOf(person.account);     // they may have come back to the match as another one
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
        people = people.remove!(person => !person.session && (!person.where || !maker.running.canFind!(one => one is person.where)));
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
