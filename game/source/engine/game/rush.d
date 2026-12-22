/// Ours. A path through the enemy: whoever is passed is hit, whoever steers against it stops, and a wall hurts the one who runs.
module engine.game.rush;

import engine.game.defs;
import engine.game.force : atWall;
import engine.game.launch : trigger;
import engine.game.space : isClear, limitsOf, mayAttack;
import engine.game.travel : braked;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : beside, layTrail;
import std.algorithm : canFind;

@safe:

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
    layTrail(world, unit, unit.rush.spell, unit.rush.start, to);
    unit.rush = Rush.init;
    // Over. By itself, by the last whole step, by a throw or by a hold: nothing more.
    if (!unit.alive || before.remaining <= 1 || unit.body_.travel.remaining > 0 || limitsOf(world, unit).held)
        return;
    if (braked(unit.body_.direction, before))
        trigger(world, unit, row.braked, unit.id);
    else if (atWall(world, unit, before.velocity))
        trigger(world, unit, row.wall, unit.id);
}
