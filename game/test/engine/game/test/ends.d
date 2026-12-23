/// What ends a match by its goals instead of by the last side. The real mode with another end: 1,500,000 ms are 90,000 steps.
module engine.game.test.ends;

import engine.core.math : Vec3;
import engine.game.defs : MatchEnd, Tables;
import engine.game.events;
import engine.game.match : pursue, settle;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : Verdict, World;

private Tables withGoals() @safe
{
    auto tables = withoutLuck();
    tables.matchModes[0].ends = MatchEnd.goals;
    return tables;
}

private World alone(Tables tables) @safe
{
    auto world = new World(new Rules(tables), flatGround(), elimination, 1);
    world.spawn(mage, 80, 0, Body(Vec3(0, 0, 0), 0));
    return world;
}

private GameEvent[] steps(World world, uint count) @safe
{
    GameEvent[] all;
    foreach (_; 0 .. count)
        all ~= step(world, null).dup;
    return all;
}

@safe unittest // one living side: the last side has won in its first step, and with goals it goes on after 1,000
{
    auto last = alone(withoutLuck());
    assert(steps(last, 1).only!MatchEnded == [MatchEnded(0, false)] && last.ended);
    auto world = alone(withGoals());
    assert(!steps(world, 10).only!MatchEnded.length && !world.ended);           // nobody has any goals yet
    pursue(world, 0);
    assert(!steps(world, 990).only!MatchEnded.length && !world.ended && world.now.number == 1000);
}

@safe unittest // one side has won and the other is still at it: on it goes. Then that one goes home: over in the next step, told once
{
    auto world = duel(withGoals(), mage, rogue, 20);
    pursue(world, 0);
    pursue(world, 1);
    settle(world, 1, Verdict.won);
    assert(!steps(world, 100).only!MatchEnded.length && !world.ended);
    settle(world, 1, Verdict.lost);                         // too late, it stays what it was
    settle(world, 0, Verdict.home);
    assert(!world.ended);
    assert(steps(world, 1).only!MatchEnded == [MatchEnded(1, false)] && world.ended && world.now.number == 101);
    assert(!steps(world, 10).length && world.now.number == 101 && world.verdicts == [Verdict.home, Verdict.won]);
}

@safe unittest // a side without goals is not waited for, also when it has fallen. Two that have won are no single winner
{
    auto world = duel(withGoals(), mage, rogue, 20);
    pursue(world, 0);
    world.leave(second);
    assert(!steps(world, 60).only!MatchEnded.length);
    settle(world, 1, Verdict.lost);                         // it has none that could be lost
    assert(!steps(world, 1).only!MatchEnded.length && world.verdicts == [Verdict.open]);
    settle(world, 0, Verdict.won);
    assert(steps(world, 1).only!MatchEnded == [MatchEnded(0, false)]);

    auto both = duel(withGoals(), mage, rogue, 20);
    foreach (ubyte side; 0 .. 2)
    {
        pursue(both, side);
        settle(both, side, Verdict.won);
    }
    assert(steps(both, 1).only!MatchEnded == [MatchEnded(0, true)] && both.verdicts == [Verdict.won, Verdict.won]);
}

@safe unittest // the time is up in step 90,000: whoever has no verdict has lost, and what was won stays won
{
    auto world = duel(withGoals(), mage, rogue, 20);
    pursue(world, 0);
    pursue(world, 1);
    settle(world, 0, Verdict.won);
    foreach (_; 0 .. 89_999)
        step(world, null);
    assert(!world.ended && world.verdicts == [Verdict.won, Verdict.open]);
    assert(steps(world, 1).only!MatchEnded == [MatchEnded(0, false)] && world.verdicts == [Verdict.won, Verdict.lost]);
}
