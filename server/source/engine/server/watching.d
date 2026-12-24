/// What everybody hears of a duel who stands around it. They all hear the same, so it is put together once: only what is public, and nothing of whoever hides.
module engine.server.watching;

import engine.core.bytes : ByteWriter;
import engine.core.time : Ticks, ticksPerSecond, toMs;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, Stat;
import engine.game.events : GameEvent;
import engine.game.unit : place, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.units : encodeFacing;
import engine.server.announcing : announce;
import engine.server.area : Area, Outgoing;
import engine.server.auraplaces : AuraPlaces;
import engine.server.player : Told;
import engine.server.results : endOf;
import engine.server.snapshots : movementFlags, packedPosition;
import engine.server.translate;
import engine.server.vitals : vitalsOf;
import engine.server.zones : ZoneNews;

package final class Watching
{
    private enum quiet = Ticks(ticksPerSecond / 10);        /// between two reports of somebody's health. Ours, as for whoever fights

    private Area inside;                    /// where they fight
    private const Area around;              /// where the others stand. Its clock, its corner and its side are theirs
    private const uint sendEvery;
    private Told[] told;                    /// by unit. Known: they are seen
    private AuraPlaces[] auras;
    private ZoneNews ground;
    private Outgoing[] news;

@safe:

    this(Area inside, const Area around, uint sendEvery)
    in (around.state.units.length < watchedFrom)
    {
        this.inside = inside;
        this.around = around;
        this.sendEvery = sendEvery;
        inside.witness = &follow;
        notice;
    }

    /// The fighters have left, or their place is gone: nothing of it remains.
    Outgoing[] farewell()
    {
        news = null;
        foreach (ref unit; world.units)
            hide(unit, RemoveReason.gone);
        ground.clear(now, (ZoneGone gone) { send(moved(gone)); });
        return take;
    }

    /// What is new since the last time. Asking empties it. Once in each step, after it, also while nobody fights yet or any more.
    Outgoing[] take()
    {
        if (around.now % sendEvery == 0)
        {
            Mover[] movers;
            foreach (i, ref unit; world.units)
                if (told.length > i && told[i].known)
                    movers ~= Mover(number(unit.id), packedPosition(unit, around.beginning), encodeFacing(unit.body_.facing), movementFlags(world, unit));
            if (movers.length)
                send(WatchedMoves(now, movers));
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
            if (told[unit.id.place - 1].known && unit.isCasting)
                send(CastStarted(now, number(unit.id), unit.cast_.spell.value, known(unit.cast_.target), fitting!ushort(toMs(unit.cast_.length)),
                    fitting!ushort(toMs(world.now - (unit.cast_.ends - unit.cast_.length)))));
        ground.tell(true, world, &known, (ZoneAppeared zone) { send(moved(zone)); }, (ZoneGone gone) { send(moved(gone)); });
        auto taken = news;
        news = before;
        return taken;
    }

    /// Just after a step, with what has happened in it.
    private void follow(const GameEvent[] events)
    {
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
            auto changes = auras[i].follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(events, unit.id, spell, caster));
            if (!told[i].known || newcomers[i])
                continue;
            foreach (ref change; changes)
                send(AuraChanged(now, number(unit.id), change.slot, change.change, change.spell, known(world.at(change.caster)),
                    change.stacks, change.remainingMs, change.durationMs, change.tickDamage));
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

    /// Shows whoever is seen from now on, and says who that was.
    private bool[] notice()
    {
        auto isNew = new bool[world.units.length];
        foreach (i, ref unit; world.units)
        {
            if (told.length <= i)
            {
                told ~= Told.init;
                auras ~= AuraPlaces.init;
                auras[i].follow(world.rules, unit.auras, world.now, (spell, caster) => endOf(null, unit.id, spell, caster));
            }
            if (!told[i].known && !unit.gone && !isHidden(unit))
            {
                told[i] = vitalsOf(world, UnitId.init, unit);
                isNew[i] = true;
            }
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
        const where = unit.body_.position;
        // Nobody who looks on is an enemy of either, so both are on their side
        send(SpawnUnit(now, number(unit.id), UnitKind.player, unit.class_.value, 0, around.state.units[0].side, unit.level, inside.nameOf(unit.id),
            [where.x, where.y, where.z], encodeFacing(unit.body_.facing), told[at].health, fitting!uint(cast(long) unit.stat(Stat.maxHealth)), kindOf(power),
            told[at].power, fitting!ushort(world.maximumOf(unit, power)), movementFlags(world, unit), states, told[at].secondary));
        if (inside.looksOf(unit.id).length)
            send(UnitLooks(now, number(unit.id), inside.looksOf(unit.id).dup));
    }

    private void hide(const ref Unit unit, RemoveReason why)
    {
        const at = unit.id.place - 1;
        if (!told[at].known)
            return;
        told[at].known = false;
        send(RemoveUnit(now, number(unit.id), why));
    }

    private ZoneAppeared moved(ZoneAppeared zone) const
    {
        zone.tick = now;
        zone.zone += watchedFrom;
        zone.side = around.state.units[0].side;
        return zone;
    }

    private ZoneGone moved(ZoneGone gone) const
    {
        return ZoneGone(now, gone.zone + watchedFrom, gone.by);
    }

    private static ushort number(UnitId unit)
    {
        return cast(ushort)(watchedFrom + idOf(unit));
    }

    /// 0 for nobody, and for somebody who hides.
    private ushort known(UnitId unit)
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
