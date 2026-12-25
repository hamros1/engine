/// When a match is over, and who won.
module engine.game.match;

import engine.core.time : fromMs, Tick;
import engine.game.defs : MatchEnd;
import engine.game.events : MatchEnded;
import engine.game.holding : ahead, hold, nobody, objectiveOf;
import engine.game.respawning : callUp;
import engine.game.rounds : beginBreak, hasCreature, isBreak, isPause, leader, modeOf, winRound;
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
    case MatchEnd.hold:
        updateHold(world);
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

/// The last side with a living unit wins, the match or a round of it. Any number of sides, and of units on each. If nobody is left, nobody has won the
/// round, and it is played again. Between rounds nobody wins one, until everybody is back. The time runs on there too, and when it is up whoever has won
/// most rounds wins the match.
private void updateLastSide(World world) @safe
{
    ubyte[] living;
    foreach (ref unit; world.units)
        if (unit.alive && !living.canFind(unit.side))
            living ~= unit.side;
    const late = isTimeUp(world), pauses = isPause(world);
    if (!late && (pauses || living.length > 1))
        return dampen(world);
    if (world.rounds.number && !(!pauses && living.length == 1 && winRound(world, living[0])))
    {
        if (!late)
            return beginBreak(world);
        living = leader(world);
    }
    end(world, living);
}

/// Won by one side, or by nobody.
private void end(World world, const ubyte[] first) @safe
{
    world.ended = true;
    if (first.length == 1)
        world.emit(MatchEnded(first[0], false));
    else
        world.emit(MatchEnded(0, true));
}

/// Whoever has held the place for long enough wins the round. Those who fell in this step no longer count for it, and wait to come back. When the time is up
/// most rounds win, and then the longest hold.
private void updateHold(World world) @safe
{
    const late = isTimeUp(world);
    if (!isBreak(world))
    {
        callUp(world);
        const row = objectiveOf(world);
        const first = row ? hold(world, *row) : nobody;
        if (first != nobody)
        {
            if (winRound(world, first))
                return end(world, [first]);
            if (!late)
                return beginBreak(world, true);
        }
    }
    if (late)
        end(world, ahead(world));
}

private void dampen(World world) @safe
{
    import engine.game.launch : trigger;
    foreach (ref row; world.rules.tables.dampening)
    {
        const after = (world.now - world.rounds.begins).count - fromMs(row.afterMs).count;
        if (row.mode != world.mode || after < 0 || after % fromMs(row.everyMs).count)
            continue;
        if (hasCreature(world))
            return;
        foreach (ref unit; world.units)
            if (unit.alive)
                trigger(world, unit, row.spell, unit.id);
    }
}

private bool isTimeUp(const World world) @safe
{
    const limitMs = modeOf(world).limitMs;
    return limitMs && world.now >= Tick.init + fromMs(limitMs);
}
