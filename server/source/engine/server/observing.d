/// What each player of an area knows, and is told after each step. Compared with what they were told before, so nothing can be forgotten.
module engine.server.observing;

import Event = engine.game.events;
import engine.core.time : Tick, Ticks, ticksPerSecond, toMs;
import engine.game.defs : Stat;
import engine.game.events : CastFailed, CastFailure, CastLaunched, CastStopped, GameEvent, PowerGained, UnitDied;
import engine.game.forms : timedOf;
import engine.game.space : canSee, distance;
import engine.game.unit : place, Travel, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.units : decodePosition, encodeFacing;
import engine.server.announcing : announce;
import engine.server.area : AreaKindDef;
import engine.server.auraplaces : AuraPlaces;
import engine.server.player : Player, Told;
import engine.server.results;
import engine.server.snapshots : movementFlags, packedPosition, snapshots, travelPoints;
import engine.server.translate;
import engine.server.vitals : vitalsOf;
import engine.server.zones : ZoneNews;
import std.algorithm : canFind;
import std.sumtype : match;

package struct Observing
{
    private enum quietOwn = Ticks(ticksPerSecond / 10), quietOther = Ticks(ticksPerSecond / 4);

    private World world;
    private AreaKindDef def;
    private float[3] origin;
    private Travel[] before;
    private ZoneNews ground;
    private Place[] places;                 /// by place, from 1
    Player[] players;                       /// likewise

    /// What is remembered of the unit in one place, whoever looks at it.
    private static struct Place
    {
        string name;
        UnitKind kind;
        AuraPlaces auras;
        AuraChanged[] changes;              /// of the latest step
        const(uint)[] looks, colours;
        Deeds shown;                        /// of what their player has done, without a time and a unit
        Tick lastGain;                      /// last spell gain or refund, even for viewers who select it later
    }

@safe:

    this(World world, const AreaKindDef def, const float[3] origin)
    {
        this.world = world;
        this.def = def;
        this.origin = origin;
    }

    /// Somebody new, in a new place or in one that another has left. Nothing of the other remains.
    void settle(UnitId who, string name, UnitKind kind, const uint[] looks = null, const uint[] colours = null)
    {
        const unit = &world.unit(who);
        const at = who.place - 1;
        if (players.length <= at)
        {
            players.length = places.length = before.length = at + 1;
            foreach (ref player; players)
                if (player.present)
                    player.told.length = at + 1;
        }
        foreach (ref player; players)
            if (player.present)
                player.told[at] = Told.init;
        places[at] = Place(name, kind);
        places[at].looks = looks.dup;
        places[at].colours = colours.dup;
        before[at] = Travel.init;
        players[at] = Player.init;
        players[at].spells = timedOf(world.rules, unit.class_, unit.level);
    }

    /// Everybody who sees them is told, when it is something else.
    void wear(UnitId who, const uint[] looks, const uint[] colours, ubyte rising)
    {
        auto place = &places[who.place - 1];
        if (place.looks == looks && place.colours == colours)
            return;
        place.looks = looks.dup;
        place.colours = colours.dup;
        foreach (i, ref player; players)
            if (player.present && player.told[who.place - 1].known)
                send(world.units[i].id, UnitLooks(now, idOf(who), looks.dup, colours.dup, rising));
    }

    /// The same with what they show of their deeds.
    void honour(UnitId who, const Deeds shown)
    {
        places[who.place - 1].shown = shown;
        foreach (i, ref player; players)
            if (player.present && player.told[who.place - 1].known)
                tellDeeds(world.units[i].id, who);
    }

    private void tellDeeds(UnitId who, UnitId of)
    {
        Deeds shown = places[of.place - 1].shown;
        shown.tick = now;
        shown.unit = idOf(of);
        send(who, shown);
    }

    /// Whom somebody goes for whom a computer plays, or nobody. Told when it changes, and never of anybody whom the listener does not see.
    void attend(UnitId who, UnitId target)
    {
        foreach (i, ref player; players)
        {
            if (!player.present || !player.told[who.place - 1].known)
                continue;
            const id = world.units[i].id, now_ = target && world.exists(target) ? known(id, target) : ushort(0);
            if (player.after.get(who.place, 0) == now_)
                continue;
            player.after[who.place] = now_;
            send(id, Attention(now, idOf(who), now_));
        }
    }

    /// This one is another under the same number: of another class, or back to life. Whoever sees them is told of them as of anybody who appears, and that it is still they.
    void renew(UnitId who)
    {
        const at = who.place - 1, unit = &world.unit(who);
        players[at].spells = timedOf(world.rules, unit.class_, unit.level);
        before[at] = Travel.init;
        foreach (i, ref player; players)
        {
            if (!player.present || world.units[i].id == who || !player.told[at].known)
                continue;
            player.told[at] = Told.init;
            player.told[at].isRenewed = true;
            player.talents.forget(who);
            player.opened.forget(who);
            player.controls.forget(who);
        }
    }

    /// Somebody else plays it from now on.
    void rename(UnitId who, string name)
    {
        places[who.place - 1].name = name;
        foreach (i, ref player; players)
            if (player.present && player.told[who.place - 1].known)
                send(world.units[i].id, Renamed(now, idOf(who), name));
    }

    /// This one has left for good.
    void forget(UnitId who)
    {
        const at = who.place - 1;
        players[at] = Player.init;
        foreach (i, ref player; players)
            if (player.present && (player.told[at].known || player.told[at].isRenewed))
            {
                player.told[at] = Told.init;
                send(world.units[i].id, RemoveUnit(now, idOf(who), RemoveReason.gone));
            }
    }

    /// Everything that is there, for somebody who has just come or come back.
    void introduce(UnitId who)
    {
        auto player = &players[who.place - 1];
        if (!now)
        {
            show(who, who);
            return;
        }
        player.rejoining = true;
        const appeared = showNew(who);
        const own = player.told[who.place - 1];
        if (own.comboPoints || own.nextPower.number)
            sendVitals(who, who, own);
        refresh(who, appeared, null);
        ground.tell(true, world, unit => known(who, unit), message => send(who, message), message => send(who, message));
    }

    /// Before the first step: whoever fights sees the others already while it counts down.
    void meet(UnitId who)
    {
        showNew(who);
    }

    /// Just before a step.
    void remember()
    {
        foreach (i, ref unit; world.units)
            before[i] = unit.body_.travel;
    }

    /// Just after it, once for all players.
    void follow(const GameEvent[] events)
    {
        foreach (i, ref unit; world.units)
            places[i].changes = unit.gone ? null : places[i].auras.follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(events, unit.id, spell, caster));
        foreach (ref event; events)
            event.match!(
                (const PowerGained gain) {
                    if (gain.amount > 0 && gain.power == world.rules.class_(world.unit(gain.unit).class_).power)
                        places[gain.unit.place - 1].lastGain = world.now;
                },
                (const _) {},
            );
        ground.follow(world, events);
    }

    void send(T)(UnitId to, const T message)
    {
        players[to.place - 1].send(to, message);
    }

    private uint now() const
    {
        return cast(uint) world.now.number;
    }

    /// One step for one player. The state of the match is sent only when it has changed.
    void tell(UnitId who, const GameEvent[] events, bool matchChanged, const MatchState match)
    {
        auto player = &players[who.place - 1];
        // Settle the attempt before taking this step’s snapshot.
        const own = &world.unit(who);
        foreach (result; player.inputs.finish(now, own.tookOff, own.body_.remembers > 0))
            send(who, result);
        const appeared = showNew(who);
        foreach (i, ref told; player.told)
            if (told.isRenewed)                 // and out of sight at the same moment
            {
                told.isRenewed = false;
                send(who, RemoveUnit(now, idOf(world.units[i].id), RemoveReason.outOfRange));
            }
        foreach (ref event; events)
            tell(who, events, event);
        player.answerTheRest(world, who);
        player.tellCooldowns(world, who);

        foreach (i, ref place; places)
            if (player.told[i].known && !appeared[i])
                foreach (ref change; place.changes)
                    send(who, AuraChanged(now, idOf(world.units[i].id), change.slot, change.change, change.spell, known(who, world.at(change.caster)),
                        change.stacks, change.remainingMs, change.durationMs, change.tickDamage, change.slow));
        if (appeared.canFind(true))
            refresh(who, appeared, events);
        ground.tell(false, world, unit => known(who, unit), message => send(who, message), message => send(who, message));
        foreach (news; player.talents.changes(world, who, unit => player.told[unit.place - 1].known))
            send(who, news);
        foreach (news; player.opened.changes(world, who, unit => player.told[unit.place - 1].known, unit => players[unit.place - 1].spells))
            send(who, news);
        foreach (news; player.controls.changes(world, unit => player.told[unit.place - 1].known))
            send(who, news);
        PointState point;
        if (player.point.changes(world, point))
            send(who, point);
        Returning way;
        if (player.point.changes(world, world.unit(who), way))
            send(who, way);
        // Death can reveal a hidden unit. Its spawn already reported zero health.
        const sawDeath = matchChanged && events.canFind!((ref event) => event.match!(
            (const UnitDied died) => knows(who, died.unit), (const _) => false));
        foreach (i, ref unit; world.units)
            if (player.told[i].known)
                tellVitals(who, unit);
        if (matchChanged)
            send(who, match);
        foreach (ref unit; world.units)
            if (player.told[unit.id.place - 1].known && !sees(who, unit, def.sightEnds))
            {
                player.told[unit.id.place - 1].known = false;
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

    /// What concerns only this player, and then what everybody hears.
    private void tell(UnitId who, const GameEvent[] events, const ref GameEvent event)
    {
        auto player = &players[who.place - 1];
        event.match!(
            (const Event.CastStarted cast_) {
                if (cast_.caster == who)
                    player.answer(world, who, cast_.request, cast_.spell, CastFailure.none);
            },
            (const CastLaunched cast_) {
                if (cast_.caster == who)
                    player.answer(world, who, cast_.request, cast_.spell, CastFailure.none);
            },
            (const CastStopped cast_) {
                if (cast_.caster == who)
                    player.globalEnds = world.now;      // the stop clears even a timer reported earlier this tick
            },
            (const CastFailed failed) {
                if (failed.caster == who)
                    player.answer(world, who, failed.request, failed.spell, failed.reason);
            },
            (const _) {},
        );
        announce(world, events, event, now, unit => known(who, unit), Voice(player, who));
    }

    private static struct Voice
    {
        Player* player;
        UnitId who;

    @safe:
        void opCall(T)(const T message) { player.send(who, message); }
    }

    /// What they are called, and what they wear.
    string nameOf(UnitId who) const { return places[who.place - 1].name; }
    UnitKind sortOf(UnitId who) const { return places[who.place - 1].kind; }
    const(uint)[] looksOf(UnitId who) const { return places[who.place - 1].looks; }
    const(uint)[] coloursOf(UnitId who) const { return places[who.place - 1].colours; }
    Deeds shownOf(UnitId who) const { return places[who.place - 1].shown; }

    // ---- what is there

    private bool sees(UnitId who, const ref Unit other, float yards) const
    {
        const viewer = &world.unit(who);
        return !other.gone && (other.id == who || distance(*viewer, other) <= yards && canSee(world, *viewer, other));
    }

    bool knows(UnitId who, UnitId unit) const
    {
        return unit && players[who.place - 1].told[unit.place - 1].known;
    }

    /// 0 for somebody that the player cannot see.
    private ushort known(UnitId who, UnitId unit) const
    {
        return knows(who, unit) ? idOf(unit) : 0;
    }

    /// Mark everyone first. An aura's caster can appear in the same step as its bearer.
    private bool[] showNew(UnitId who)
    {
        auto appeared = new bool[world.units.length];
        auto told = players[who.place - 1].told;
        foreach (i, ref unit; world.units)
            if (!told[i].known && sees(who, unit, def.sight))
                appeared[i] = told[i].known = true;
        foreach (i, ref unit; world.units)
            if (appeared[i])
                show(who, unit.id);
        return appeared;
    }

    /// A spawn carries auras but no cast. Other units can still refer to the newcomer by zero.
    private void refresh(UnitId who, const bool[] appeared, const GameEvent[] events)
    {
        foreach (i, ref unit; world.units)
        {
            if (!knows(who, unit.id))
                continue;
            if (!appeared[i])
                foreach (aura; places[i].auras.all(world.now))
                    if (aura.caster && appeared[aura.caster - 1] && !places[i].changes.canFind!(change => change.slot == aura.slot))
                        send(who, AuraChanged(now, idOf(unit.id), aura.slot, AuraChange.applied, aura.spell, aura.caster,
                            aura.stacks, aura.remainingMs, aura.durationMs, aura.tickDamage, aura.slow));

            if (!unit.isCasting)
                continue;
            const running = unit.cast_;
            if (!appeared[i] && !(running.target && appeared[running.target.place - 1]))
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
        const power = world.rules.class_(unit.class_).power;
        const told = vitalsOf(world, who, *unit);
        auto states = places[id.place - 1].auras.all(world.now);
        players[who.place - 1].told[id.place - 1] = told;
        players[who.place - 1].after.remove(id.place);
        foreach (ref state; states)
            state.caster = known(who, world.at(state.caster));
        const at = unit.body_.position;
        // The first two reports must use the same precision or a stationary unit appears to move.
        float[3] position = [at.x, at.y, at.z];
        if (who != id)
            position = decodePosition(packedPosition(*unit, origin), origin);
        send(who, SpawnUnit(now, idOf(id), places[id.place - 1].kind, unit.class_.value, 0, unit.side, unit.level, places[id.place - 1].name, position,
            encodeFacing(unit.body_.facing), told.health, fitting!uint(cast(long) unit.stat(Stat.maxHealth)), kindOf(power), told.power,
            fitting!ushort(world.maximumOf(*unit, power)), movementFlags(world, *unit), states, told.secondary, places[id.place - 1].looks.dup, places[id.place - 1].colours.dup));
        if (places[id.place - 1].shown != Deeds.init)
            tellDeeds(who, id);
    }

    /// Death and a changed visible stage are urgent even for an untargeted unit.
    private void tellVitals(UnitId who, const ref Unit unit)
    {
        auto player = &players[who.place - 1];
        auto old = &player.told[unit.id.place - 1];
        const fresh = vitalsOf(world, who, unit);
        if (fresh.health == old.health && fresh.power == old.power && fresh.comboPoints == old.comboPoints
            && fresh.secondary == old.secondary && fresh.nextPower == old.nextPower)
            return;
        const close = unit.id == who || unit.id == player.target;
        const urgent = fresh.secondary != old.secondary || fresh.nextPower != old.nextPower || fresh.health != old.health && (close || fresh.health == 0)
            || close && (fresh.power < old.power || fresh.comboPoints != old.comboPoints || places[unit.id.place - 1].lastGain > old.at);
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
}
