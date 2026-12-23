/// When a match is over, and who won.
module engine.game.match;

import engine.core.time : fromMs, Tick;
import engine.game.events : MatchEnded;
import engine.game.world : World;
import std.algorithm : canFind;

/// The last side with a living unit wins. Any number of sides, and of units on each.
/// Without a mode there is nothing to win, and it never ends.
void updateMatch(World world) @safe
{
    if (!world.mode)
        return;
    ubyte[] living;
    foreach (ref unit; world.units)
        if (unit.alive && !living.canFind(unit.side))
            living ~= unit.side;
    if (living.length > 1 && !isTimeUp(world))
        return dampen(world);
    world.ended = true;
    if (living.length == 1)
        world.emit(MatchEnded(living[0], false));
    else
        world.emit(MatchEnded(0, true));
}

private void dampen(World world) @safe
{
    import engine.game.launch : trigger;
    foreach (ref row; world.rules.tables.dampening)
    {
        const after = (world.now - Tick.init).count - fromMs(row.afterMs).count;
        if (row.mode != world.mode || after < 0 || after % fromMs(row.everyMs).count)
            continue;
        if (hasCreature(world))
            return;
        foreach (ref unit; world.units)
            if (unit.alive)
                trigger(world, unit, row.spell, unit.id);
    }
}

/// A fight against a creature is no contest between players, and has its own end.
private bool hasCreature(const World world) @safe
{
    foreach (ref unit; world.units)
        foreach (ref row; world.rules.tables.creatures)
            if (row.class_ == unit.class_)
                return true;
    return false;
}

private bool isTimeUp(const World world) @safe
{
    foreach (ref row; world.rules.tables.matchModes)
        if (row.id == world.mode)
            return row.limitMs && world.now >= Tick.init + fromMs(row.limitMs);
    return false;
}
