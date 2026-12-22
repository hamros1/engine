/// Puts whoever has logged in into matches, and carries messages between the gate and the areas. Until there is matchmaking.
module engine.server.matches;

import engine.core.bytes : WireException;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, ModeId;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.schema : Direction, State;
import engine.server.area : Area, AreaDef, Seat;
import engine.server.gate : FromGate, Gate;
import std.algorithm : all, countUntil, remove;

struct Character
{
    string name;
    ClassId class_;
    ubyte level;
}

struct MatchPlan
{
    AreaDef area;
    const Rules rules;
    const CollisionMap map;
    ModeId mode;
    uint rulesNumber;
    const(Body)[] starts;           /// one for each side
    uint perSide = 1;
    double restSeconds = 10;        /// between the end and the next match
}

final class Matches
{
    private static struct Match
    {
        Area area;
        ulong[] accounts;           /// by seat
        uint[] sessions;            /// likewise; 0 for nobody
        double endedAt;
    }

    private static struct Waiting
    {
        uint session;
        ulong account;
    }

    private MatchPlan plan;
    private Character delegate(ulong account) characterOf;
    private ulong seed;
    private uint lastMatch;
    private Match*[] matches;
    private Waiting[] waiting;

    this(MatchPlan plan, Character delegate(ulong account) characterOf, ulong seed)
    in (plan.starts.length && plan.perSide)
    {
        this.plan = plan;
        this.characterOf = characterOf;
        this.seed = seed;
    }

    /// One step: what came in, the rules, and what goes out.
    void step(Gate gate, const FromGate[] events, double now)
    {
        foreach (ref event; events)
            final switch (event.kind)
            {
            case FromGate.Kind.arrived:
                arrive(event.session, event.account);
                break;
            case FromGate.Kind.left:
                leave(event.session);
                break;
            case FromGate.Kind.message:
                pass(gate, event);
                break;
            }
        begin();
        foreach (match; matches)
        {
            match.area.advance();
            if (match.area.isOver && match.endedAt != match.endedAt)
                match.endedAt = now;
            foreach (i, session; match.sessions)
                if (session)
                    foreach (ref message; match.area.take(UnitId(cast(uint) i + 1)))
                        gate.send(session, message.op, message.channel, message.body_);
        }
        foreach (match; matches)
            if (now - match.endedAt > plan.restSeconds)
                foreach (i, ref session; match.sessions)
                    if (session)
                    {
                        waiting ~= Waiting(session, match.accounts[i]);
                        session = 0;
                    }
        matches = matches.remove!(match => match.sessions.all!(session => session == 0));
    }

    uint tickOf(uint session)
    {
        const seat = find(session);
        return seat.match ? seat.match.area.now : 0;
    }

    /// Read-only, for comparing a rehearsal against the rules at the end of a step.
    const(World) stateOf(uint session)
    {
        const seat = find(session);
        return seat.match ? seat.match.area.state : null;
    }

    size_t count() const
    {
        return matches.length;
    }

    private static struct Place
    {
        Match* match;
        size_t seat;
    }

    private Place find(uint session)
    {
        foreach (match; matches)
        {
            const seat = match.sessions.countUntil(session);
            if (seat >= 0)
                return Place(match, seat);
        }
        return Place.init;
    }

    private void arrive(uint session, ulong account)
    {
        foreach (match; matches)
        {
            const seat = match.accounts.countUntil(account);
            if (seat < 0 || match.area.isOver)
                continue;
            match.sessions[seat] = session;
            match.area.enter(UnitId(cast(uint) seat + 1));
            return;
        }
        waiting ~= Waiting(session, account);
    }

    private void leave(uint session)
    {
        waiting = waiting.remove!(one => one.session == session);
        auto place = find(session);
        if (!place.match)
            return;
        place.match.sessions[place.seat] = 0;
        place.match.area.leave(UnitId(cast(uint) place.seat + 1));
    }

    private void begin()
    {
        const needed = plan.starts.length * plan.perSide;
        while (waiting.length >= needed)
        {
            const players = waiting[0 .. needed].dup;
            waiting = waiting[needed .. $].dup;
            auto match = new Match;
            Seat[] seats;
            foreach (i, ref player; players)
            {
                const character = characterOf(player.account);
                const side = i % plan.starts.length;
                seats ~= Seat(character.name, character.class_, character.level, cast(ubyte) side, plan.starts[side]);
                match.accounts ~= player.account;
                match.sessions ~= player.session;
            }
            lastMatch++;
            match.area = new Area(plan.area, plan.rules, plan.map, plan.mode, lastMatch, plan.rulesNumber, seats, seed + lastMatch);
            foreach (i; 0 .. needed)
                match.area.enter(UnitId(cast(uint) i + 1));
            matches ~= match;
        }
    }

    private void pass(Gate gate, const ref FromGate event)
    {
        auto place = find(event.session);
        if (!place.match)
            return;                 // sent before they learned that the match is gone
        auto reader = Reader(place.match.area, UnitId(cast(uint) place.seat + 1));
        try
            Dispatcher!(Direction.toServer, Reader).dispatch(reader, State.inArea, event.op, event.body_);
        catch (WireException)
            gate.dismiss(event.session, GoodbyeReason.badMessage);
    }
}

/// Gives each message to the area. Those of the gate never come here.
private struct Reader
{
    private Area area;
    private UnitId who;

    // Decode even while waiting, so malformed commands are still rejected.
    private void command(T)(in T message)
    {
        if (area.acceptsCommands(who))
            area.receive(who, message);
    }

    @Handles(messageInfoFor!AreaReady.states) void on(in AreaReady m) { area.ready(who, m.matchId); }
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
}
