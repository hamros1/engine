/// When a match is over, and who won.
module engine.game.match;

import engine.core.time : fromMs, Tick;
import engine.game.defs : MatchEnd, MatchModeDef;
import engine.game.events : MatchEnded;
import engine.game.world : Verdict, World;
import std.algorithm : canFind, count, countUntil;

/// Without a mode there is nothing to win, and no rule ends it.
void updateMatch(World world) @safe
{
    if (!world.mode)
        return;
    final switch (modeOf(world).ends)
    {
    case MatchEnd.lastSide:
        updateLastSide(world);
        break;
    case MatchEnd.goals:
        updateGoals(world);
        break;
    }
}

/// This side has goals from now on. Between two steps, like settle.
void pursue(World world, ubyte side) @safe
{
    if (world.verdicts.length <= side)
        world.verdicts.length = side + 1;
    if (world.verdicts[side] == Verdict.none)
        world.verdicts[side] = Verdict.open;
}

/// How it came out for this side. The first word counts. Before a step and not after it, or nobody would be told of the end.
void settle(World world, ubyte side, Verdict verdict) @safe
in (verdict > Verdict.open)
{
    if (side < world.verdicts.length && world.verdicts[side] == Verdict.open)
        world.verdicts[side] = verdict;
}

/// Over when nobody with goals has open ones. Several sides can have won, so the event names a winner only if there is exactly one.
private void updateGoals(World world) @safe
{
    const late = isTimeUp(world);
    if (late)
        foreach (ref verdict; world.verdicts)
            if (verdict == Verdict.open)
                verdict = Verdict.lost;
    if (!late && (world.verdicts.canFind(Verdict.open) || !world.verdicts.canFind!(verdict => verdict != Verdict.none)))
        return;
    world.ended = true;
    if (world.verdicts.count(Verdict.won) == 1)
        world.emit(MatchEnded(cast(ubyte) world.verdicts.countUntil(Verdict.won), false));
    else
        world.emit(MatchEnded(0, true));
}

/// The last side with a living unit wins. Any number of sides, and of units on each.
private void updateLastSide(World world) @safe
{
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
    const limitMs = modeOf(world).limitMs;
    return limitMs && world.now >= Tick.init + fromMs(limitMs);
}

private MatchModeDef modeOf(const World world) @safe
{
    foreach (ref row; world.rules.tables.matchModes)
        if (row.id == world.mode)
            return row;
    return MatchModeDef.init;
}
