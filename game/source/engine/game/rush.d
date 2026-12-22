/// Ours. A path through the enemy: whoever is passed is hit, whoever steers against it stops, and a wall hurts the one who runs.
module engine.game.rush;

import engine.core.math : dot, length, Vec3;
import engine.game.defs;
import engine.game.force : atWall;
import engine.game.launch : trigger;
import engine.game.space : isClear, limitsOf, mayAttack;
import engine.game.travel : braked;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : reach;
import std.algorithm : canFind, max, min;
import std.math : abs;

@safe:

/// From the point to the nearest part of the line, seen from above. Infinite for somebody above or below, as with pieces on the ground.
float beside(Vec3 from, Vec3 to, Vec3 point) pure nothrow @nogc
{
    const way = Vec3(to.x - from.x, to.y - from.y, 0), there = Vec3(point.x - from.x, point.y - from.y, 0);
    const squared = dot(way, way);
    const share = squared > 0 ? max(0f, min(1f, dot(there, way) / squared)) : 0;
    const up = point.z - from.z - (to.z - from.z) * share;
    return abs(up) <= reach ? length(there - way * share) : float.infinity;
}

/// Right after the unit has moved.
void updateRush(World world, ref Unit unit)
{
    if (!unit.rush.spell)
        return;
    const row = world.rules.pathOf(unit.rush.spell);
    const before = unit.rush.path;
    const from = unit.rush.from, to = unit.body_.position;
    unit.rush.from = to;
    unit.rush.path = unit.body_.travel;
    foreach (ref other; world.units)
        if (unit.alive && mayAttack(unit, other) && !unit.rush.passed.canFind(other.id) && beside(from, to, other.body_.position) <= row.width
            && isClear(world, unit, other))
        {
            unit.rush.passed ~= other.id;
            trigger(world, unit, row.hits, other.id);
        }
    if (unit.alive && unit.rush.path.remaining > 0 && unit.rush.path.serial == before.serial)
        return;
    unit.rush = Rush.init;
    // Over. By itself, by the last whole step, by a throw or by a hold: nothing more.
    if (!unit.alive || before.remaining <= 1 || unit.body_.travel.remaining > 0 || limitsOf(world, unit).held)
        return;
    if (braked(unit.body_.direction, before))
        trigger(world, unit, row.braked, unit.id);
    else if (atWall(world, unit, before.velocity))
        trigger(world, unit, row.wall, unit.id);
}
