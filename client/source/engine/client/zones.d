/// What the server says about the ground, as the rules and the picture know it.
module engine.client.zones;

import engine.client.state : Picture;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.unit : UnitId;
import engine.game.zones : Zone;
import engine.game.defs : ZoneDefId;
import engine.core.math : Vec3;
import engine.protocol : decodeFacing;
import std.algorithm : sort;

/// The time left counts for the player's next step: what they press now reaches the server only after the inputs still on their way.
/// So the line is full when it is too late to walk, and not when the server fires.
Zone[] zonesIn(const ref Picture picture, Tick now, scope UnitId delegate(ushort) local)
{
    Tick next = picture.latest;
    if (picture.own)
        next = picture.reported.at + Ticks(long(picture.own.state.lastInput) - picture.reported.lastInput);
    Zone[] zones;
    foreach (id; picture.zones.keys.sort)
    {
        const seen = picture.zones[id];
        const ends = Tick(seen.tick) + fromMs(seen.remainingMs);
        const shown = now + (ends - next);
        zones ~= Zone(id, ZoneDefId(seen.definition), local(seen.owner), seen.side, Vec3(seen.position[0], seen.position[1], seen.position[2]),
            cast(float) decodeFacing(seen.facing), Vec3(seen.end[0], seen.end[1], seen.end[2]), shown - fromMs(seen.durationMs), shown);
    }
    return zones;
}
