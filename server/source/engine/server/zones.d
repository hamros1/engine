/// Who hears what about the ground. Everybody in the area sees every zone, but not who laid it down if they hide.
module engine.server.zones;

import engine.core.time : toMs;
import engine.game.events : GameEvent, ZoneTaken;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.game.zones : Zone;
import engine.protocol : encodeFacing, ZoneAppeared, ZoneGone;
import engine.server.translate : idOf;
import std.algorithm : canFind;
import std.sumtype : match;

@safe:

struct ZoneNews
{
    private Zone[] told;            /// what the players know since the step before
    private Zone[] fresh;
    private ZoneGone[] gone;

    /// Once in each step, after it.
    void follow(const World world, const GameEvent[] events)
    {
        fresh = null;
        gone = null;
        foreach (ref zone; world.zones)
            if (!told.canFind!(old => old.id == zone.id && old.ends == zone.ends))
                fresh ~= zone;
        foreach (ref old; told)
        {
            if (world.zones.canFind!(zone => zone.id == old.id))
                continue;
            UnitId by;
            foreach (ref event; events)
                event.match!((const ZoneTaken taken) { if (taken.zone == old.id) by = taken.by; }, (const _) {});
            gone ~= ZoneGone(cast(uint) world.now.number, old.id, idOf(by));
        }
        told = world.zones.dup;
    }

    /// Nothing of it is there any more.
    void clear(uint now, scope void delegate(ZoneGone) @safe vanished)
    {
        foreach (ref zone; told)
            vanished(ZoneGone(now, zone.id));
        told = null;
    }

    /// Everything: for somebody who has just come. Else only what is new. Known gives 0 for whoever the player cannot see.
    void tell(bool everything, const World world, scope ushort delegate(UnitId) @safe known, scope void delegate(ZoneAppeared) @safe appeared,
        scope void delegate(ZoneGone) @safe vanished) const
    {
        const now = world.now;
        foreach (ref zone; everything ? told : fresh)
            appeared(ZoneAppeared(cast(uint) now.number, zone.id, zone.def.value, known(zone.owner), zone.side,
                [zone.at.x, zone.at.y, zone.at.z], encodeFacing(zone.facing), [zone.to.x, zone.to.y, zone.to.z], toMs(zone.ends - now), toMs(zone.ends - zone.begins)));
        if (!everything)
            foreach (message; gone)
                vanished(ZoneGone(message.tick, message.zone, known(world.at(message.by))));
    }
}
