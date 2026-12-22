/// One place where people play. Runs the rules, and decides what each player is told. Knows nothing of connections.
module engine.server.area;

import engine.server.results;
public import engine.server.player : Outgoing;
import engine.server.player : Player, Request, Told;
import engine.core.flags : Flags;
import engine.core.table : Key, Table;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond, toMs;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, Hand, ModeId, SpellId, Stat, TalentId;
import Event = engine.game.events;
import engine.game.events : AuraBlocked, AuraEnd, AuraRemoved, CastFailed, CastFailure, CastLaunched, CastStopped, Damaged, GameEvent, MatchEnded,
    Outcome, PowerGained, SpellLanded, UnitDied;
import engine.game.rules : Rules;
import engine.game.space : canSee, distance;
import engine.game.step : CancelAuraAction = CancelAura, ChooseTalentAction = ChooseTalent, Command, StartAttack, step, StopAttack, StopCastingAction = StopCasting, UseSpell;
import engine.game.unit : Travel, Body, Unit, UnitId, WaitingStop;
import engine.game.world : World;
import engine.protocol;
import Wire = engine.protocol.messages;
import engine.protocol.units : decodePosition, encodeFacing;
import engine.server.auraplaces : AuraPlaces;
import engine.server.snapshots : travelPoints, movementFlags, packedPosition, snapshots;
import engine.server.translate;
import engine.server.vitals : vitalsOf;
import engine.server.zones : ZoneNews;
import std.algorithm : all, canFind;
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

final class Area
{
    private enum quietOwn = Ticks(ticksPerSecond / 10), quietOther = Ticks(ticksPerSecond / 4);

    private const AreaDef def;
    private const uint matchId, rulesNumber;
    private const Seat[] seats;
    private const float[3] origin;
    private World world;
    private Travel[] before;
    private ZoneNews ground;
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
        before = new Travel[seats.length];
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
        Player empty = {present: true, told: new Told[seats.length], spells: player.spells};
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
        if (own.comboPoints || own.nextPower.number)
            sendVitals(who, who, own);
        refresh(who, appeared, null, null);
        ground.tell(true, world, unit => known(who, unit), message => send(who, message), message => send(who, message));
    }

    /// The unit stays, and stands.
    void leave(UnitId who)
    {
        // Request numbers are local to the old connection. Its casts may still finish.
        auto unit = &world.unit(who);
        unit.body_.travel.request = 0;
        unit.body_.direction = typeof(unit.body_.direction).init;
        unit.body_.jump = false;
        unit.cast_.request = 0;
        unit.queued.request = 0;
        unit.waitingStop = WaitingStop.init;
        auto player = &players[who.value - 1];
        Player empty = {spells: player.spells};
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
        // Catch-up and coalescing can settle a press before the next step.
        foreach (result; player.inputs.receive(inputsOf(message), now))
            send(who, result);
        player.moves = true;
    }

    void receive(UnitId who, const CastSpell message)
    {
        auto player = &players[who.value - 1];
        if (message.request <= player.newestRequest)
            return;
        player.newestRequest = message.request;
        player.open ~= Request(message.request, SpellId(message.spell));
        auto use = UseSpell(SpellId(message.spell), UnitId(message.target), message.request);
        if (!travelInputOf(message, world.rules.displacement(use.spell), use.travelInput))
            return; // answerTheRest drops malformed combinations without reserving the queue
        if (message.stopInput)
            player.stopInputs[message.request] = message.stopInput;
        ask(who, use);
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

    void receive(UnitId who, const Wire.ChooseTalent message)
    {
        ask(who, ChooseTalentAction(TalentId(message.talent)));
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
            const who = UnitId(cast(uint) i + 1);
            player.append(commands, world.unit(who));
        }
        const starts = world.now.number == 0;
        foreach (i, ref unit; world.units)
            before[i] = unit.body_.travel;
        const events = step(world, commands);

        AuraChanged[][] changes;
        foreach (i, ref unit; world.units)
            changes ~= auras[i].follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(events, unit.id, spell, caster));
        const matchChanged = recordEvents(events) || starts;
        ground.follow(world, events);
        foreach (i, ref player; players)
            if (player.present)
                tell(UnitId(cast(uint) i + 1), events, changes, matchChanged);
    }

    private void tell(UnitId who, const GameEvent[] events, const AuraChanged[][] changes, bool matchChanged)
    {
        auto player = &players[who.value - 1];
        // Settle the attempt before taking this step’s snapshot.
        foreach (result; player.inputs.finish(now, world.unit(who).tookOff))
            send(who, result);
        const appeared = showNew(who);
        foreach (ref event; events)
            tell(who, events, event);
        player.answerTheRest(world, who);
        player.tellCooldowns(world, who);

        foreach (i, list; changes)
            if (player.told[i].known && !appeared[i])
                foreach (ref change; list)
                    send(who, AuraChanged(now, cast(ushort)(i + 1), change.slot, change.change, change.spell, known(who, UnitId(change.caster)),
                        change.stacks, change.remainingMs, change.durationMs, change.tickDamage));
        if (appeared.canFind(true))
            refresh(who, appeared, events, changes);
        ground.tell(false, world, unit => known(who, unit), message => send(who, message), message => send(who, message));
        foreach (news; player.talents.changes(world, who, unit => player.told[unit.value - 1].known))
            send(who, news);
        foreach (news; player.controls.changes(world, unit => player.told[unit.value - 1].known))
            send(who, news);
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
        travelPoints(world, who, origin, now, before, appeared, *player);
        if (player.rejoining || sawDeath || world.ended || world.now.number % def.sendEvery == 0)
        {
            snapshots(world, who, origin, now, player.inputs, player.newestRequest,
                id => knows(who, id), message => send(who, message));
            player.rejoining = false;
        }
    }

    /// Audit 8, section 4.6, says who hears of what. Nobody learns the name of a unit that they cannot see.
    private void tell(UnitId who, const GameEvent[] events, const ref GameEvent event)
    {
        event.match!(
            (const Event.CastStarted cast_) {
                if (cast_.caster == who)
                    players[who.value - 1].answer(world, who, cast_.request, cast_.spell, CastFailure.none);
                if (knows(who, cast_.caster))
                    send(who, CastStarted(now, idOf(cast_.caster), cast_.spell.value, known(who, cast_.target), fitting!ushort(cast_.castMs)));
            },
            (const Event.CastDelayed cast_) {
                if (knows(who, cast_.caster))
                    send(who, CastDelayed(now, idOf(cast_.caster), fitting!ushort(cast_.ms)));
            },
            (const CastLaunched cast_) {
                if (cast_.caster == who)
                    players[who.value - 1].answer(world, who, cast_.request, cast_.spell, CastFailure.none);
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
                    players[who.value - 1].answer(world, who, failed.request, failed.spell, failed.reason);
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
                    send(who, hitWithout(world, known(who, landed.caster), landed.target, landed.spell, landed.outcome, landed.triggered));
            },
            (const AuraBlocked blocked) {
                if (knows(who, blocked.target))
                    send(who, hitWithout(world, known(who, blocked.caster), blocked.target, blocked.spell, Outcome.immune, false));
            },
            (const _) {},                   // auras, power, health and points are compared instead
        );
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
                            aura.stacks, aura.remainingMs, aura.durationMs, aura.tickDamage));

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
        const told = vitalsOf(world, who, *unit);
        auto states = auras[id.value - 1].all(world.now);
        players[who.value - 1].told[id.value - 1] = told;
        foreach (ref state; states)
            state.caster = known(who, UnitId(state.caster));
        const at = unit.body_.position;
        // The first two reports must use the same precision or a stationary unit appears to move.
        float[3] position = [at.x, at.y, at.z];
        if (who != id)
            position = decodePosition(packedPosition(*unit, origin), origin);
        send(who, SpawnUnit(now, idOf(id), UnitKind.player, unit.class_.value, 0, unit.side, unit.level, seat.name, position,
            encodeFacing(unit.body_.facing), told.health, fitting!uint(cast(long) unit.stat(Stat.maxHealth)), kindOf(power), told.power,
            fitting!ushort(world.maximumOf(*unit, power)), movementFlags(world, *unit), states, told.secondary));
    }

    /// Death and a changed visible stage are urgent even for an untargeted unit.
    private void tellVitals(UnitId who, const ref Unit unit)
    {
        auto player = &players[who.value - 1];
        auto old = &player.told[unit.id.value - 1];
        const fresh = vitalsOf(world, who, unit);
        if (fresh.health == old.health && fresh.power == old.power && fresh.comboPoints == old.comboPoints
            && fresh.secondary == old.secondary && fresh.nextPower == old.nextPower)
            return;
        const close = unit.id == who || unit.id == player.target;
        const urgent = fresh.secondary != old.secondary || fresh.nextPower != old.nextPower || fresh.health != old.health && (close || fresh.health == 0)
            || close && (fresh.power < old.power || fresh.comboPoints != old.comboPoints || lastGain[unit.id.value - 1] > old.at);
        if (!world.ended && !urgent && world.now - old.at < (close ? quietOwn : quietOther))
            return;
        *old = fresh;
        sendVitals(who, unit.id, fresh);
    }

    private void sendVitals(UnitId who, UnitId of, const Told told)
    {
        const next = told.nextPower.number ? msUntil(told.nextPower, world.now) : 0;
        send(who, Vitals(now, idOf(of), told.health, told.power, told.comboPoints, told.secondary, fitting!ushort(next)));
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
        return MatchState(now, phaseOf(world), secondsLeft(world), winner, deaths.dup);
    }

    // ---- small things

    private void ask(T)(UnitId who, T action)
    {
        players[who.value - 1].commands ~= Command(who, typeof(Command.action)(action));
    }

    private void send(T)(UnitId to, const T message)
    {
        players[to.value - 1].send(to, message);
    }
}
