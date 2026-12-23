/// Who is fighting whom. It ends some time after the last hostile act between the two.
module engine.game.combat;

import engine.core.time : fromMs;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter;
import std.array : array;

void enterCombat(World world, UnitId a, UnitId b) @safe
{
    link(world, a, b);
    link(world, b, a);
}

private void link(World world, UnitId from, UnitId to) @safe
{
    if (!world.unit(from).alive || !world.unit(to).alive)
        return;
    const ends = world.now + fromMs(world.rules.combat.pvpCombatMs);
    if (!world.unit(from).inCombat)
        world.unit(from).fightBegan = world.now;
    foreach (ref entry; world.unit(from).combat)
        if (entry.with_ == to)
        {
            entry.ends = ends;
            return;
        }
    world.unit(from).combat ~= CombatLink(to, ends);
}

void leaveCombat(World world, ref Unit unit) @safe
{
    unit.combat = null;
    const id = unit.id;
    foreach (ref other; world.units)
        other.combat = other.combat.filter!(entry => entry.with_ != id).array;
}

void updateCombat(World world, ref Unit unit) @safe
{
    const now = world.now;
    if (unit.combat.length)
        unit.combat = unit.combat.filter!(entry => entry.ends > now).array;
}
