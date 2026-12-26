/// What everybody in one place hears of another that lies in or around it: the village of a duel, and whoever duels in the village of the village. They all hear
/// the same, so it is put together once: only what is public, and nothing of whoever hides.
module engine.server.watching;

import engine.core.bytes : ByteWriter;
import engine.core.time : Ticks, ticksPerSecond, toMs;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, Stat;
import engine.game.events : GameEvent;
import engine.game.unit : place, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.units : decodePosition, encodeFacing;
import engine.server.announcing : announce, Witness;
import engine.server.area : Area, Outgoing;
import engine.server.auraplaces : AuraPlaces;
import engine.server.player : Told;
import engine.server.results : endOf;
import engine.server.snapshots : movementFlags, packedPosition;
import engine.server.translate;
import engine.server.vitals : vitalsOf;
import engine.server.zones : ZoneNews;
import std.algorithm : canFind, min;

package final class Watching : Witness
{
    private enum quiet = Ticks(ticksPerSecond / 10);        /// between two reports of somebody's health. Ours, as for whoever fights

    private Area inside;                    /// what is seen
    private const Area around;              /// where those stand who see it. The clock, the corner and the side are theirs
    private const Area place;               /// where people meet, in or around both. Its clock never stands still, so all places are told by it
    private const uint first, firstZone;    /// the numbers that they know it by begin after these
    private const uint sendEvery;
    private Told[] told;                    /// by unit. Known: they are seen
    private UnitId[] who;                   /// they were. Another can get the place of one who has left
    private AuraPlaces[] auras;
    private ZoneNews ground;
    private Outgoing[] news;

@safe:

    this(Area inside, const Area around, const Area place, uint sendEvery, uint first = watchedFrom, uint firstZone = watchedZones)
    in (around.state.units.length < watchedFrom)
    {
        this.first = first;
        this.firstZone = firstZone;
        this.inside = inside;
        this.around = around;
        this.place = place;
        this.sendEvery = sendEvery;
        inside.witnesses ~= this;
        changesOf(null);
        notice;
    }

    /// Nobody looks on any more.
    void end()
    {
        import std.algorithm : remove;
        inside.witnesses = inside.witnesses.remove!(one => one is this);
    }

    /// The fighters have left, or their place is gone: nothing of it remains.
    Outgoing[] farewell()
    {
        end;
        news = null;
        foreach (ref unit; world.units)
            hide(unit, RemoveReason.gone);
        ground.clear(now, (ZoneGone gone) { send(moved(gone)); });
        return take;
    }

    /// What is new since the last time. Asking empties it. Once in each step, after it, also while nobody fights yet or any more.
    Outgoing[] take()
    {
        if (place.now % sendEvery == 0)
        {
            Mover[] movers;
            foreach (i, ref unit; world.units)
                if (told.length > i && told[i].known)
                    movers ~= Mover(number(unit.id), packedPosition(unit, around.beginning), encodeFacing(unit.body_.facing), movementFlags(world, unit));
            enum most = 64;
            for (; movers.length; movers = movers[min($, most) .. $])
                send(WatchedMoves(place.now, movers[0 .. min($, most)]));
        }
        auto taken = news;
        news = null;
        return taken;
    }

    /// Everything that is there, for whoever has just come.
    Outgoing[] introduction()
    {
        auto before = news;
        news = null;
        foreach (ref unit; world.units)
            if (told[unit.id.place - 1].known)
                show(unit);
        foreach (ref unit; world.units)
            if (told[unit.id.place - 1].known)
                tellCast(unit);
        ground.tell(true, world, &known, (ZoneAppeared zone) { send(moved(zone)); }, (ZoneGone gone) { send(moved(gone)); });
        auto taken = news;
        news = before;
        return taken;
    }

    /// Just after a step, with what has happened in it.
    void follow(const GameEvent[] events)
    {
        foreach (i, ref unit; world.units)
            if (i < who.length && who[i] != unit.id)
            {
                forget(i);
                auras[i] = AuraPlaces.init;
            }
        const changes = changesOf(events);      // first, or a newcomer is shown with what they had a step ago
        const newcomers = notice;
        foreach (ref event; events)
            announce(world, events, event, now, &known, Voice(this));
        foreach (i, ref unit; world.units)
        {
            if (unit.gone)
            {
                hide(unit, RemoveReason.gone);
                continue;
            }
            if (!told[i].known || newcomers[i])
                continue;
            foreach (ref change; changes[i])
                send(AuraChanged(now, number(unit.id), change.slot, change.change, change.spell, known(world.at(change.caster)),
                    change.stacks, change.remainingMs, change.durationMs, change.tickDamage, change.slow));
            // What somebody laid on this one who was hidden until now came from nobody while they were
            foreach (ref aura; auras[i].all(world.now))
                if (aura.caster && newcomers[aura.caster - 1] && !changes[i].canFind!(change => change.slot == aura.slot))
                    send(AuraChanged(now, number(unit.id), aura.slot, AuraChange.applied, aura.spell, number(world.at(aura.caster)),
                        aura.stacks, aura.remainingMs, aura.durationMs, aura.tickDamage, aura.slow));
            const fresh = vitalsOf(world, UnitId.init, unit);
            const old = told[i];
            const isNew = fresh.health != old.health || fresh.power != old.power || fresh.secondary != old.secondary;
            if (isNew && (!fresh.health || fresh.secondary != old.secondary || world.ended || world.now - old.at >= quiet))
            {
                told[i] = fresh;
                send(Vitals(now, number(unit.id), fresh.health, fresh.power, 0, fresh.secondary));
            }
            if (isHidden(unit))
                hide(unit, RemoveReason.hidden);
        }
        ground.follow(world, events);
        ground.tell(false, world, &known, (ZoneAppeared zone) { send(moved(zone)); }, (ZoneGone gone) { send(moved(gone)); });
    }

    /// What each of them has on them now that they did not have before.
    private AuraChanged[][] changesOf(const GameEvent[] events)
    {
        auto changes = new AuraChanged[][world.units.length];
        auras.length = told.length = who.length = world.units.length;       // whoever has left keeps their place
        foreach (i, ref unit; world.units)
        {
            who[i] = unit.id;
            changes[i] = auras[i].follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(events, unit.id, spell, caster));
        }
        return changes;
    }

    /// Shows whoever is seen from now on, and says who that was.
    private bool[] notice()
    {
        auto isNew = new bool[world.units.length];
        foreach (i, ref unit; world.units)
            if (!told[i].known && !unit.gone && !isHidden(unit))
            {
                told[i] = vitalsOf(world, UnitId.init, unit);
                isNew[i] = true;
            }
        foreach (i, ref unit; world.units)
            if (isNew[i])
                show(unit);
        return isNew;
    }

    private bool isHidden(const ref Unit unit) const
    {
        return hasAura(world, unit, AuraKind.stealth);
    }

    private void show(const ref Unit unit)
    {
        const at = unit.id.place - 1, power = world.rules.class_(unit.class_).power;
        auto states = auras[at].all(world.now);
        foreach (ref state; states)
            state.caster = known(world.at(state.caster));
        const where = decodePosition(packedPosition(unit, around.beginning), around.beginning);     // as in the moves, or somebody who stands still would seem to move
        // Nobody who looks on is an enemy of either, so both are on their side
        send(SpawnUnit(now, number(unit.id), inside.sortOf(unit.id), unit.class_.value, 0, around.state.units[0].side, unit.level, inside.nameOf(unit.id),
            where, encodeFacing(unit.body_.facing), told[at].health, fitting!uint(cast(long) unit.stat(Stat.maxHealth)), kindOf(power),
            told[at].power, fitting!ushort(world.maximumOf(unit, power)), movementFlags(world, unit), states, told[at].secondary,
            inside.looksOf(unit.id).dup, inside.coloursOf(unit.id).dup));
        Deeds shown = inside.shownOf(unit.id);
        if (shown == Deeds.init)
            return;
        shown.tick = now;
        shown.unit = number(unit.id);
        send(shown);
    }

    private void tellCast(const ref Unit unit)
    {
        if (unit.isCasting)
            send(CastStarted(now, number(unit.id), unit.cast_.spell.value, known(unit.cast_.target), fitting!ushort(toMs(unit.cast_.length)),
                fitting!ushort(toMs(world.now - (unit.cast_.ends - unit.cast_.length)))));
    }

    private void hide(const ref Unit unit, RemoveReason why)
    {
        const at = unit.id.place - 1;
        if (!told[at].known)
            return;
        told[at].known = false;
        send(RemoveUnit(now, number(unit.id), why));
    }

    /// Somebody else has this place now.
    private void forget(size_t at)
    {
        if (told[at].known)
            send(RemoveUnit(now, cast(ushort)(first + at + 1), RemoveReason.gone));
        told[at] = Told.init;
    }

    private ZoneAppeared moved(ZoneAppeared zone) const
    {
        zone.tick = now;
        zone.zone += firstZone;
        zone.side = around.state.units[0].side;
        return zone;
    }

    private ZoneGone moved(ZoneGone gone) const
    {
        return ZoneGone(now, gone.zone + firstZone, gone.by);
    }

    private ushort number(UnitId unit) const
    {
        return cast(ushort)(first + idOf(unit));
    }

    /// 0 for nobody, and for somebody who hides.
    package ushort known(UnitId unit) const
    {
        return unit && told[unit.place - 1].known ? number(unit) : 0;
    }

    private const(World) world() const { return inside.state; }
    private uint now() const { return around.now; }

    private static struct Voice
    {
        Watching to;

    @safe:
        void opCall(T)(const T message) { to.send(message); }
    }

    private void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        news ~= Outgoing(UnitId.init, info.op, info.channel, writer.bytes.idup);
    }
}
