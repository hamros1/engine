/// One place where people play. Runs the rules, and decides what each player is told. Knows nothing of connections.
module engine.server.area;

import engine.core.bytes : ByteWriter;
import engine.core.flags : Flags;
import engine.core.table : Key, Table;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond, toMs;
import engine.game.cast_ : freeFrom;
import engine.game.collision : CollisionMap;
import engine.game.control : moveOf;
import engine.game.defs : ClassId, Hand, ModeId, SpellId, Stat;
import Event = engine.game.events;
import engine.game.events : AuraBlocked, AuraEnd, AuraRemoved, CastFailed, CastFailure, CastLaunched, CastStopped, Damaged, GameEvent, MatchEnded,
    Outcome, PowerGained, SpellLanded, UnitDied;
import engine.game.rules : Rules;
import engine.game.space : canSee, distance, limitsOf, mayTurn;
import engine.game.step : CancelAuraAction = CancelAura, Command, StartAttack, step, StopAttack, StopCastingAction = StopCasting, UseSpell;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import Wire = engine.protocol.messages;
import engine.protocol.schema : Channel;
import engine.protocol.units : decodePosition, encodeFacing, encodePosition;
import engine.server.auraplaces : AuraPlaces;
import engine.server.intent : InputQueue;
import engine.server.translate;
import std.algorithm : all, canFind, clamp, filter;
import std.array : array;
import std.sumtype : match;

/// For the server only: data/server.
@Table("areas") struct AreaDef
{
    @Key uint id;
    float sight = 0, sightEnds = 0;         /// yards: another unit appears within the first and goes beyond the second
    uint sendEvery;                         /// steps between two snapshots
}

/// Who takes part, and where they begin.
struct Seat
{
    string name;
    ClassId class_;
    ubyte level, side;
    Body start;
}

/// A message for one player. The unit is the player's own.
struct Outgoing
{
    UnitId to;
    ushort op;
    Channel channel;
    immutable(ubyte)[] body_;
}

final class Area
{
    private enum quietOwn = Ticks(ticksPerSecond / 10), quietOther = Ticks(ticksPerSecond / 4);

    private struct Told
    {
        bool known;                         /// the unit is there for this player
        uint health;
        ushort power;
        ubyte comboPoints;
        Tick at;
    }

    private struct Request
    {
        uint number;
        SpellId spell;
    }

    private struct Player
    {
        bool present, moves, ready, rejoining;
        InputQueue inputs;
        Command[] commands;
        Told[] told;                        /// by unit
        UnitId target;
        uint newestRequest;
        uint answered;                      /// the request of the cast that runs now
        Request[] open;                     /// not answered yet
        SpellId[] spells;
        Tick globalEnds;                    /// as last told
        Tick[] freeFrom;                    /// as last told, by spell
        Outgoing[] outgoing;
    }

    private const AreaDef def;
    private const uint matchId, rulesNumber;
    private const Seat[] seats;
    private const float[3] origin;
    private World world;
    private Player[] players;               /// by unit, from 1
    private AuraPlaces[] auras;             /// likewise
    private Tick[] lastGain;                /// last spell gain or refund by unit, even for viewers who select it later
    private ushort[] deaths;                /// by side
    private ubyte winner = nobody;
    private enum ubyte nobody = 255;

@safe:

    this(const AreaDef def, const Rules rules, const CollisionMap map, ModeId mode, uint matchId, uint rulesNumber, const Seat[] seats, ulong seed)
    in (seats.length > 0 && seats.length < ushort.max && def.sendEvery > 0)
    {
        this.def = def;
        this.matchId = matchId;
        this.rulesNumber = rulesNumber;
        this.seats = seats;
        world = new World(rules, map, mode, seed);
        players = new Player[seats.length];
        auras = new AuraPlaces[seats.length];
        lastGain = new Tick[seats.length];
        foreach (i, ref seat; seats)
        {
            world.spawn(seat.class_, seat.level, seat.side, seat.start);
            if (deaths.length <= seat.side)
                deaths.length = seat.side + 1;
            foreach (ref row; rules.tables.classSpells)
                if (row.class_ == seat.class_ && row.level <= seat.level && !rules.isPassive(row.spell))
                    players[i].spells ~= row.spell;
            players[i].freeFrom = new Tick[players[i].spells.length];
        }
        // positions of others are counted from here, and reach 2048 yards
        const middle = seats[0].start.position;
        origin = [middle.x - 1024, middle.y - 1024, middle.z - 1024];
    }

    // ---- what the gate calls

    /// The player is there, for the first time or again, and is told everything.
    void enter(UnitId who)
    {
        auto player = &players[who.value - 1];
        Player empty = {present: true, told: new Told[seats.length], spells: player.spells, freeFrom: new Tick[player.spells.length]};
        *player = empty;
        send(who, EnterArea(now, def.id, matchId, rulesNumber, idOf(who), origin));
        send(who, stateOfMatch());
        if (!now)
        {
            show(who, who);
            return;
        }

        player.rejoining = true;
        const appeared = showNew(who);
        const own = player.told[who.value - 1];
        if (own.comboPoints)
            send(who, Vitals(now, idOf(who), own.health, own.power, own.comboPoints));
        refresh(who, appeared, null, null);
    }

    /// The unit stays, and stands.
    void leave(UnitId who)
    {
        // Request numbers are local to the old connection. Its casts may still finish.
        auto unit = &world.unit(who);
        unit.cast_.request = 0;
        unit.queued.request = 0;
        auto player = &players[who.value - 1];
        Player empty = {spells: player.spells, freeFrom: player.freeFrom};
        *player = empty;
    }

    package void ready(UnitId who, uint match)
    {
        if (match == matchId)
            players[who.value - 1].ready = true;
    }

    package bool acceptsCommands(UnitId who) const
    {
        return !world.ended && players[who.value - 1].ready;
    }

    void receive(UnitId who, const MoveInput message)
    {
        auto player = &players[who.value - 1];
        player.inputs.receive(inputsOf(message));
        player.moves = true;
    }

    void receive(UnitId who, const CastSpell message)
    {
        auto player = &players[who.value - 1];
        if (message.request <= player.newestRequest)
            return;
        player.newestRequest = message.request;
        player.open ~= Request(message.request, SpellId(message.spell));
        ask(who, UseSpell(SpellId(message.spell), UnitId(message.target), message.request));
    }

    void receive(UnitId who, const Wire.StopCasting message)
    {
        ask(who, StopCastingAction(message.request));
    }

    void receive(UnitId who, const SetAttack message)
    {
        if (message.target)
            ask(who, StartAttack(UnitId(message.target)));
        else
            ask(who, StopAttack());
    }

    void receive(UnitId who, const Wire.CancelAura message)
    {
        ask(who, CancelAuraAction(SpellId(message.spell)));
    }

    void receive(UnitId who, const SetTarget message)
    {
        players[who.value - 1].target = UnitId(message.target);
    }

    /// What there is to send to this player, in this order. Asking empties it.
    Outgoing[] take(UnitId who)
    {
        auto taken = players[who.value - 1].outgoing;
        players[who.value - 1].outgoing = null;
        return taken;
    }

    uint now() const
    {
        return cast(uint) world.now.number;
    }

    bool isOver() const
    {
        return world.ended;
    }

    const(World) state() const
    {
        return world;
    }

    // ---- one step

    /// Nothing happens until everybody has been there.
    void advance()
    {
        if (world.ended || !world.now.number && !players.all!(player => player.present))
            return;
        Command[] commands;
        foreach (i, ref player; players)
        {
            if (player.moves)
                commands ~= Command(UnitId(cast(uint) i + 1), typeof(Command.action)(moveOf(player.inputs.take())));
            commands ~= player.commands;
            player.commands = null;
        }
        const starts = world.now.number == 0;
        const events = step(world, commands);

        AuraChanged[][] changes;
        foreach (i, ref unit; world.units)
            changes ~= auras[i].follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(events, unit.id, spell, caster));
        const matchChanged = recordEvents(events) || starts;
        foreach (i, ref player; players)
            if (player.present)
                tell(UnitId(cast(uint) i + 1), events, changes, matchChanged);
    }

    private void tell(UnitId who, const GameEvent[] events, const AuraChanged[][] changes, bool matchChanged)
    {
        auto player = &players[who.value - 1];
        const appeared = showNew(who);
        foreach (ref event; events)
            tell(who, events, event);
        answerTheRest(who);
        tellCooldowns(who);

        foreach (i, list; changes)
            if (player.told[i].known && !appeared[i])
                foreach (ref change; list)
                    send(who, AuraChanged(now, cast(ushort)(i + 1), change.slot, change.change, change.spell, known(who, UnitId(change.caster)),
                        change.stacks, change.remainingMs, change.durationMs));
        if (appeared.canFind(true))
            refresh(who, appeared, events, changes);
        // Death can reveal a hidden unit. Its spawn already reported zero health.
        const sawDeath = matchChanged && events.canFind!((ref event) => event.match!(
            (const UnitDied died) => knows(who, died.unit), (const _) => false));
        foreach (i, ref unit; world.units)
            if (player.told[i].known)
                tellVitals(who, unit);
        if (matchChanged)
            send(who, stateOfMatch());
        foreach (ref unit; world.units)
            if (player.told[unit.id.value - 1].known && !sees(who, unit, def.sightEnds))
            {
                player.told[unit.id.value - 1].known = false;
                const near = distance(world.unit(who), unit) <= def.sightEnds;
                send(who, RemoveUnit(now, idOf(unit.id), near ? RemoveReason.hidden : RemoveReason.outOfRange));
            }
        if (player.rejoining || sawDeath || world.ended || world.now.number % def.sendEvery == 0)
        {
            sendSnapshot(who);
            player.rejoining = false;
        }
    }

    /// Audit 8, section 4.6, says who hears of what. Nobody learns the name of a unit that they cannot see.
    private void tell(UnitId who, const GameEvent[] events, const ref GameEvent event)
    {
        event.match!(
            (const Event.CastStarted cast_) {
                if (cast_.caster == who)
                    answer(who, cast_.request, cast_.spell, CastFailure.none);
                if (knows(who, cast_.caster))
                    send(who, CastStarted(now, idOf(cast_.caster), cast_.spell.value, known(who, cast_.target), fitting!ushort(cast_.castMs)));
            },
            (const Event.CastDelayed cast_) {
                if (knows(who, cast_.caster))
                    send(who, CastDelayed(now, idOf(cast_.caster), fitting!ushort(cast_.ms)));
            },
            (const CastLaunched cast_) {
                if (cast_.caster == who)
                    answer(who, cast_.request, cast_.spell, CastFailure.none);
                if (knows(who, cast_.caster))
                    send(who, CastEnded(now, idOf(cast_.caster), cast_.spell.value, known(who, cast_.target), CastEnd.launched, 0));
            },
            (const CastStopped cast_) {
                if (cast_.caster == who)
                    players[who.value - 1].globalEnds = world.now;  // the stop clears even a timer reported earlier this tick
                if (knows(who, cast_.caster))
                    send(who, CastEnded(now, idOf(cast_.caster), cast_.spell.value, 0,
                        cast_.by == cast_.caster ? CastEnd.stopped : CastEnd.interrupted, known(who, cast_.by)));
            },
            (const CastFailed failed) {
                if (failed.caster == who)
                    answer(who, failed.request, failed.spell, failed.reason);
            },
            (const Damaged hit) {
                if (!knows(who, hit.target))
                    return;
                Flags!HitFlag flags;
                if (hit.periodic)
                    flags.add(HitFlag.periodic);
                if (hit.hand == Hand.off)
                    flags.add(HitFlag.offHand);
                if (hit.spell && !hit.periodic && wasTriggered(events, hit))
                    flags.add(HitFlag.triggered);
                send(who, CombatHit(now, known(who, hit.source), idOf(hit.target), hit.spell.value, cast(ubyte) hit.schools.bits, outcomeOf(hit.outcome), flags,
                    fitting!uint(hit.amount), fitting!uint(hit.absorbed), fitting!uint(hit.overkill)));
            },
            (const SpellLanded landed) {
                if (knows(who, landed.target) && !didDamage(events, landed))
                    send(who, hitWithout(who, landed.caster, landed.target, landed.spell, landed.outcome, landed.triggered));
            },
            (const AuraBlocked blocked) {
                if (knows(who, blocked.target))
                    send(who, hitWithout(who, blocked.caster, blocked.target, blocked.spell, Outcome.immune, false));
            },
            (const _) {},                   // auras, power, health and points are compared instead
        );
    }

    private CombatHit hitWithout(UnitId who, UnitId source, UnitId target, SpellId spell, Outcome outcome, bool triggered)
    {
        Flags!HitFlag flags;
        if (triggered)
            flags.add(HitFlag.triggered);
        return CombatHit(now, known(who, source), idOf(target), spell.value, cast(ubyte) world.rules.spell(spell).schools.bits, outcomeOf(outcome), flags);
    }

    // ---- the player's own casts

    private void answer(UnitId who, uint request, SpellId spell, CastFailure reason)
    {
        auto player = &players[who.value - 1];
        if (!request || reason == CastFailure.none && request == player.answered)
            return;                         // a cast that began was answered then
        if (reason == CastFailure.none)
            player.answered = request;
        player.open = player.open.filter!(open => open.number != request).array;
        sendAnswer(who, Request(request, spell), resultOf(reason));
    }

    /// Those that nothing became of: the dead are not asked, and a later press takes the place of one that waits.
    private void answerTheRest(UnitId who)
    {
        auto player = &players[who.value - 1];
        const unit = &world.unit(who);
        Request[] waiting;
        foreach (open; player.open)
        {
            if (unit.queued.spell && unit.queued.request == open.number)
                waiting ~= open;
            else
                sendAnswer(who, open, unit.alive ? CastResult.dropped : CastResult.dead);
        }
        player.open = waiting;
    }

    private void sendAnswer(UnitId who, Request request, CastResult result)
    {
        auto player = &players[who.value - 1];
        const unit = &world.unit(who);
        uint cooldownMs;
        foreach (i, spell; player.spells)
            if (spell == request.spell)
            {
                player.freeFrom[i] = freeFrom(world, *unit, spell);
                cooldownMs = msUntil(player.freeFrom[i], world.now);
            }
        player.globalEnds = unit.globalCooldownEnds;
        send(who, CastAnswer(now, request.number, request.spell.value, result, cooldownMs, fitting!ushort(msUntil(unit.globalCooldownEnds, world.now))));
    }

    private void tellCooldowns(UnitId who)
    {
        auto player = &players[who.value - 1];
        Cooldown[] list;
        foreach (i, spell; player.spells)
        {
            const free = freeFrom(world, world.unit(who), spell);
            if (free != player.freeFrom[i] && (free > world.now || player.freeFrom[i] > world.now))
                list ~= Cooldown(spell.value, msUntil(free, world.now));
            player.freeFrom[i] = free;
        }
        // A queue can start a cast after a reconnect, with no request to answer.
        const global = world.unit(who).globalCooldownEnds;
        const changed = global != player.globalEnds && (global > world.now || player.globalEnds > world.now);
        if (list.length || changed)
            send(who, Cooldowns(now, list, fitting!ushort(msUntil(global, world.now))));
        player.globalEnds = global;
    }

    // ---- what is there

    private bool sees(UnitId who, const ref Unit other, float yards) const
    {
        const viewer = &world.unit(who);
        return other.id == who || distance(*viewer, other) <= yards && canSee(world, *viewer, other);
    }

    private bool knows(UnitId who, UnitId unit) const
    {
        return unit && players[who.value - 1].told[unit.value - 1].known;
    }

    /// 0 for somebody that the player cannot see.
    private ushort known(UnitId who, UnitId unit) const
    {
        return knows(who, unit) ? idOf(unit) : 0;
    }

    /// Mark everyone first. An aura's caster can appear in the same step as its bearer.
    private bool[] showNew(UnitId who)
    {
        auto appeared = new bool[seats.length];
        auto told = players[who.value - 1].told;
        foreach (i, ref unit; world.units)
            if (!told[i].known && sees(who, unit, def.sight))
                appeared[i] = told[i].known = true;
        foreach (i, ref unit; world.units)
            if (appeared[i])
                show(who, unit.id);
        return appeared;
    }

    /// A spawn carries auras but no cast. Other units can still refer to the newcomer by zero.
    private void refresh(UnitId who, const bool[] appeared, const GameEvent[] events, const AuraChanged[][] changes)
    {
        foreach (i, ref unit; world.units)
        {
            if (!knows(who, unit.id))
                continue;
            if (!appeared[i])
                foreach (aura; auras[i].all(world.now))
                    if (aura.caster && appeared[aura.caster - 1] && !changes[i].canFind!(change => change.slot == aura.slot))
                        send(who, AuraChanged(now, idOf(unit.id), aura.slot, AuraChange.applied, aura.spell, aura.caster,
                            aura.stacks, aura.remainingMs, aura.durationMs));

            if (!unit.isCasting)
                continue;
            const running = unit.cast_;
            if (!appeared[i] && !(running.target && appeared[running.target.value - 1]))
                continue;
            if (events.canFind!(event => event.match!(
                (const Event.CastStarted start) => start.caster == unit.id, (const _) => false)))
                continue;                       // already told this step
            const elapsed = world.now - (running.ends - running.length);
            send(who, CastStarted(now, idOf(unit.id), running.spell.value, known(who, running.target),
                fitting!ushort(toMs(running.length)), fitting!ushort(toMs(elapsed))));
        }
    }

    private void show(UnitId who, UnitId id)
    {
        const unit = &world.unit(id);
        const seat = &seats[id.value - 1];
        const power = world.rules.class_(unit.class_).power;
        const told = vitalsOf(who, *unit);
        auto states = auras[id.value - 1].all(world.now);
        players[who.value - 1].told[id.value - 1] = told;
        foreach (ref state; states)
            state.caster = known(who, UnitId(state.caster));
        const at = unit.body_.position;
        // The first two reports must use the same precision or a stationary unit appears to move.
        float[3] position = [at.x, at.y, at.z];
        if (who != id)
            position = decodePosition(packedPosition(*unit), origin);
        send(who, SpawnUnit(now, idOf(id), UnitKind.player, unit.class_.value, 0, unit.side, unit.level, seat.name, position,
            encodeFacing(unit.body_.facing), told.health, fitting!uint(cast(long) unit.stat(Stat.maxHealth)), kindOf(power), told.power,
            fitting!ushort(world.maximumOf(*unit, power)), movementFlags(*unit), states));
    }

    private Flags!MoverFlag movementFlags(const ref Unit unit) const
    {
        return flagsOf(unit.body_, unit.alive, mayTurn(world, unit), limitsOf(world, unit).held);
    }

    private Told vitalsOf(UnitId who, const ref Unit unit) const
    {
        const power = world.rules.class_(unit.class_).power;
        return Told(true, fitting!uint(unit.health), fitting!ushort(unit.powers[power].whole), unit.id == who ? unit.comboPoints : 0, world.now);
    }

    /// One's own and the target's at once, except power that only grows back; of others only death.
    private void tellVitals(UnitId who, const ref Unit unit)
    {
        auto player = &players[who.value - 1];
        auto old = &player.told[unit.id.value - 1];
        const fresh = vitalsOf(who, unit);
        if (fresh.health == old.health && fresh.power == old.power && fresh.comboPoints == old.comboPoints)
            return;
        const close = unit.id == who || unit.id == player.target;
        const urgent = fresh.health != old.health && (close || fresh.health == 0)
            || close && (fresh.power < old.power || fresh.comboPoints != old.comboPoints || lastGain[unit.id.value - 1] > old.at);
        if (!world.ended && !urgent && world.now - old.at < (close ? quietOwn : quietOther))
            return;
        *old = fresh;
        send(who, Vitals(now, idOf(unit.id), fresh.health, fresh.power, fresh.comboPoints));
    }

    private void sendSnapshot(UnitId who)
    {
        const own = &world.unit(who);
        const limits = limitsOf(world, *own);
        const at = own.body_.position, speed = own.body_.velocity;
        Self self = {position: [at.x, at.y, at.z], velocity: [speed.x, speed.y, speed.z], forwardSpeed: limits.forward, backwardSpeed: limits.backward,
            flags: flagsOf(own.body_, own.alive, mayTurn(world, *own), limits.held), facing: encodeFacing(own.body_.facing)};
        Wire.Mover[] movers;
        foreach (ref unit; world.units)
            if (unit.id != who && knows(who, unit.id))
                movers ~= Wire.Mover(idOf(unit.id), packedPosition(unit), encodeFacing(unit.body_.facing), movementFlags(unit));
        enum most = 90;
        do
        {
            const part = movers.length < most ? movers.length : most;
            send(who, Snapshot(now, players[who.value - 1].inputs.lastInput, self, movers[0 .. part]));
            movers = movers[part .. $];
        }
        while (movers.length);
    }

    /// Whoever falls out of the world stays at its edge.
    private ushort[3] packedPosition(const ref Unit unit) const
    {
        const at = unit.body_.position;
        float[3] place = [at.x, at.y, at.z];
        foreach (i, ref value; place)
            value = clamp(value, origin[i], origin[i] + 2047);
        return encodePosition(place, origin);
    }

    // ---- the match

    /// Remember power gains and deaths. Return whether the match state changed.
    private bool recordEvents(const GameEvent[] events)
    {
        bool changed;
        foreach (ref event; events)
            event.match!(
                (const PowerGained gain) {
                    if (gain.amount > 0 && gain.power == world.rules.class_(world.unit(gain.unit).class_).power)
                        lastGain[gain.unit.value - 1] = world.now;
                },
                (const UnitDied died) {
                    deaths[world.unit(died.unit).side]++;
                    changed = true;
                },
                (const MatchEnded ended) {
                    winner = ended.draw ? nobody : ended.winner;
                    changed = true;
                },
                (const _) {},
            );
        return changed;
    }

    private MatchState stateOfMatch()
    {
        const phase = world.ended ? MatchPhase.over : world.now.number ? MatchPhase.running : MatchPhase.waiting;
        uint left;
        foreach (ref row; world.rules.tables.matchModes)
            if (row.id == world.mode && row.limitMs)
                left = msUntil(Tick.init + fromMs(row.limitMs), world.now);
        return MatchState(now, phase, fitting!ushort((long(left) + 999) / 1000), winner, deaths.dup);
    }

    // ---- small things

    private void ask(T)(UnitId who, T action)
    {
        players[who.value - 1].commands ~= Command(who, typeof(Command.action)(action));
    }

    private void send(T)(UnitId to, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        players[to.value - 1].outgoing ~= Outgoing(to, info.op, info.channel, writer.bytes.idup);
    }

    private static ushort idOf(UnitId id) pure nothrow @nogc
    {
        return cast(ushort) id.value;
    }
}

/// Why this aura is gone, from the events of the step.
private AuraEnd endOf(const GameEvent[] events, UnitId unit, SpellId spell, UnitId caster) @safe
{
    auto reason = AuraEnd.removed;
    foreach (ref event; events)
        event.match!(
            (const AuraRemoved gone) {
                if (gone.target == unit && gone.spell == spell && gone.caster == caster)
                    reason = gone.reason;
            },
            (const _) {},
        );
    return reason;
}

private bool wasTriggered(const GameEvent[] events, const Damaged hit) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const SpellLanded landed) => landed.triggered && landed.caster == hit.source && landed.target == hit.target && landed.spell == hit.spell,
        (const _) => false));
}

private bool didDamage(const GameEvent[] events, const SpellLanded landed) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const Damaged hit) => !hit.periodic && hit.source == landed.caster && hit.target == landed.target && hit.spell == landed.spell,
        (const _) => false));
}
