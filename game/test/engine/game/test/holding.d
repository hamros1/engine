/// A place that sides fight over. The real row: 10 s with one more, 5 s with three more, 100 s to win, after a break of 8 s, which is 480 steps.
module engine.game.test.holding;

import engine.core.math : Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.holding;
import engine.game.partner : Partner;
import engine.game.rules : Rules, RulesException;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.exception : assertThrown;
import std.math : PI_2;

package enum holdMode = ModeId(4);
package enum breakSteps = 480;

/// So many of each side on the place, a yard apart, in the first step of the first round's fight.
package World onPlace(const uint[] sides, Tables tables = withoutLuck()) @safe
{
    auto world = new World(new Rules(tables), flatGround(), holdMode, 1);
    foreach (side, count; sides)
        foreach (i; 0 .. count)
            world.spawn(mage, 80, cast(ubyte) side, Body(Vec3(i, side, 0), 0));
    pass(world, breakSteps);
    return world;
}

package GameEvent[] pass(World world, uint count) @safe
{
    GameEvent[] all;
    foreach (_; 0 .. count)
        all ~= step(world, null).dup;
    return all;
}

package void kill(World world, UnitId who) @safe
{
    Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e7};
    apply(world, hit);
    assert(!world.unit(who).alive);
}

private void stand(World world, UnitId who, Vec3 where) @safe
{
    world.unit(who).body_.position = where;
}

private enum away = Vec3(0, 100, 0);

@safe unittest // the difference counts: 1 or 3 against 2 takes 600 steps, 2 more 400, and 3 or 6 more 300
{
    foreach (one; [[1, 0, 600], [3, 2, 600], [2, 0, 400], [3, 0, 300], [6, 0, 300], [0, 1, 600]])
    {
        auto world = onPlace([one[0], one[1]]);
        const side = one[0] > one[1] ? 0 : 1;
        pass(world, one[2] - 1);
        assert(world.holding.holder == nobody && world.holding.taker == side, text(one));
        pass(world, 1);
        assert(world.holding.holder == side && world.holding.bar == fullBar(*objectiveOf(world)), text(one));
    }
}

@safe unittest // three sides, 3, 2 and 2: one more than the next, 600 steps
{
    auto world = onPlace([3, 2, 2]);
    pass(world, 599);
    assert(world.holding.holder == nobody);
    pass(world, 1);
    assert(world.holding.holder == 0);
}

@safe unittest // as many on both sides, or nobody: the bar stands still. Whoever holds it goes on earning, and earned nothing before
{
    auto world = onPlace([1, 1]);
    pass(world, 1000);
    assert(!world.holding.bar && world.holding.holder == nobody);
    stand(world, second, away);
    pass(world, 300);
    const half = world.holding.bar;
    assert(2 * half == fullBar(*objectiveOf(world)));
    stand(world, first, away);
    pass(world, 1000);
    assert(world.holding.bar == half && !world.holding.held.length);
    stand(world, first, Vec3.init);
    pass(world, 300);
    assert(world.holding.holder == 0 && !world.holding.held.length);
    stand(world, second, Vec3(1, 0, 0));
    pass(world, 60);
    stand(world, first, away);
    stand(world, second, away);
    pass(world, 540);
    assert(world.holding.held == [600] && percentOf(world, 0) == 10 && percentOf(world, 1) == 0);
}

@safe unittest // the enemy's: one of ours alone makes it nobody's in 600 steps, while the enemy still earns, and ours in 1,200
{
    auto world = onPlace([1, 1]);
    stand(world, first, away);
    pass(world, 600);
    assert(world.holding.holder == 1);
    stand(world, first, Vec3.init);
    stand(world, second, away);
    pass(world, 599);
    assert(world.holding.holder == 1 && world.holding.taker == 1);
    pass(world, 1);
    assert(world.holding.holder == nobody && world.holding.held == [0, 600]);
    pass(world, 599);
    assert(world.holding.holder == nobody && world.holding.taker == 0);
    pass(world, 1);
    assert(world.holding.holder == 0 && world.holding.held == [0, 600]);
}

@safe unittest // who counts: 8 yards and no further, and nobody who hides
{
    auto world = onPlace([1, 0]);
    stand(world, first, Vec3(8.1f, 0, 0));
    pass(world, 10);
    assert(!world.holding.bar);
    stand(world, first, Vec3(7.9f, 0, 0));
    pass(world, 10);
    const seen = world.holding.bar;
    assert(seen > 0);

    auto hidden = new World(new Rules(withoutLuck()), flatGround(), holdMode, 1);
    hidden.spawn(rogue, 80, 0, Body(Vec3.init, 0));
    pass(hidden, breakSteps);
    step(hidden, [use(first, "stealth")]);
    pass(hidden, 100);
    assert(!hidden.holding.bar);
    step(hidden, [order(first, CancelAura(spell("stealth")))]);
    assert(hidden.holding.bar);
}

@safe unittest // held from step 600 it wins at 6,600: 100 s. Then 2 s of pause, although nobody fell, and 8 of break with everything as in the beginning
{
    auto world = onPlace([1, 0]);
    pass(world, 6599);
    assert(!world.rounds.won.length && percentOf(world, 0) == 99);
    pass(world, 1);
    assert(world.rounds.won == [1] && percentOf(world, 0) == 100 && world.rounds.number == 2 && !world.ended);
    assert(world.rounds.begins.number == breakSteps + 6600 + 120 + 480);
    pass(world, 120);
    assert(percentOf(world, 0) == 100);
    pass(world, 1);
    assert(!world.holding.held.length && !world.holding.bar && world.holding.holder == nobody);
    pass(world, 479 + 6599);
    assert(!world.ended);
    assert(pass(world, 1).only!MatchEnded == [MatchEnded(0, false)] && world.rounds.won == [2]);
}

@safe unittest // an enemy on the place at 6,600: at 99% it waits, until they go or fall
{
    foreach (falls; [false, true])
    {
        auto world = onPlace([2, 1]);
        pass(world, 7000);
        assert(!world.rounds.won.length && percentOf(world, 0) == 99);
        if (falls)
            kill(world, UnitId(3));
        else
            stand(world, UnitId(3), away);
        pass(world, 1);
        assert(world.rounds.won == [1]);
    }
}

@safe unittest // the last two fall in the same step: the dead count for nobody, and the holder has won
{
    auto world = onPlace([2, 1]);
    pass(world, 7000);
    foreach (i; 1 .. 4)
        kill(world, UnitId(i));
    pass(world, 1);
    assert(world.rounds.won == [1]);
}

@safe unittest // 20 minutes are 72,000 steps. Most rounds win, then most of the place in this round, and nobody if both are equal
{
    World late(const ubyte[] won, const long[] held)
    {
        auto world = onPlace([1, 1]);
        world.now = typeof(world.now)(71_998);
        world.rounds.won = won.dup;
        world.holding.held = held.dup;
        pass(world, 1);
        assert(!world.ended);
        return world;
    }
    assert(pass(late([1, 0], [0, 5000]), 1).only!MatchEnded == [MatchEnded(0, false)]);
    assert(pass(late([1, 1], [0, 5000]), 1).only!MatchEnded == [MatchEnded(1, false)]);
    assert(pass(late(null, [3, 2]), 1).only!MatchEnded == [MatchEnded(0, false)]);
    assert(pass(late([1, 1], [7, 7]), 1).only!MatchEnded == [MatchEnded(0, true)]);
    assert(pass(late(null, null), 1).only!MatchEnded == [MatchEnded(0, true)]);
}

@safe unittest // rows that make no sense are refused
{
    void broken(scope void delegate(ref Tables) @safe change)
    {
        auto tables = baseline();
        change(tables);
        assertThrown!RulesException(new Rules(tables));
    }

    broken((ref Tables t) { t.matchObjectives = null; });
    broken((ref Tables t) { t.matchObjectives[0].mode = elimination; });
    broken((ref Tables t) { t.matchObjectives[0].fastMs = 20_000; });
    broken((ref Tables t) { t.matchObjectives[0].mostMore = 1; });
    broken((ref Tables t) { t.matchModes[0].waveMs = 10_000; });
    broken((ref Tables t) { t.matchModes[$ - 1].joinMs = 10_000; });
}

unittest // A computer 10 yards from the place, which an enemy at 14.9 keeps there. At 15.1 it wants to go on, but finishes its Fireball first
{
    auto world = new World(new Rules(withoutLuck()), flatGround(), holdMode, 1);
    world.spawn(mage, 80, 0, Body(Vec3(10, 0, 0), PI_2));
    world.spawn(mage, 80, 1, Body(Vec3(10, 14.9f, 0), -PI_2));
    auto partner = Partner(true);
    pass(world, breakSteps);
    step(world, [use(first, "fireball", second)]);
    assert(world.unit(first).isCasting);
    stand(world, second, Vec3(10, 15.1f, 0));
    const ends = world.unit(first).cast_.ends;
    bool launched;
    while (world.now < ends)
        launched |= step(world, partner.think(world, first)).only!CastLaunched.length > 0;
    assert(launched && world.unit(first).body_.position == Vec3(10, 0, 0));
    foreach (_; 0 .. 120)
        step(world, partner.think(world, first));
    assert(world.unit(first).body_.position.x < 4.1f, text(world.unit(first).body_.position));
}
