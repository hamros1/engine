/// Coming back to life in groups. The real row: 10 s after the first of a side has fallen, with whoever falls within 5 s of that.
module engine.game.test.respawning;

import engine.core.math : Vec3;
import engine.core.time : Ticks, ticksPerSecond;
import engine.game.cast_ : cooldownEnds;
import engine.game.defs;
import engine.game.events;
import engine.game.presence : raise;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.test.holding : breakSteps, holdMode, kill, pass;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.math : PI;

/// Four of side 0 and one of side 1, 28 yards away.
private World field() @safe
{
    auto world = new World(new Rules(withoutLuck()), flatGround(), holdMode, 1);
    foreach (i; 0 .. 4)
        world.spawn(mage, 80, 0, Body(Vec3(-50, 2 * i, 0), 0));
    world.spawn(mage, 80, 1, Body(Vec3(-22, 0, 0), PI));
    return world;
}

/// It falls in this step.
private void killIn(World world, UnitId who, uint number) @safe
{
    pass(world, number - 1 - cast(uint) world.now.number);
    kill(world, who);
    pass(world, 1);
    assert(world.now.number == number);
}

@safe unittest // whoever falls in steps 1000, 1250 and 1300 comes back in 1600, and 1301 is a group of its own, in 1901. A side that is dead does not end the round
{
    auto world = field();
    killIn(world, UnitId(1), 1000);
    killIn(world, UnitId(2), 1250);
    killIn(world, UnitId(3), 1300);
    killIn(world, UnitId(4), 1301);
    pass(world, 1599 - 1301);
    foreach (i; 1 .. 5)
        assert(!world.unit(UnitId(i)).alive);
    world.unit(first).body_.position = Vec3(7, 7, 0);
    pass(world, 1);
    assert(world.returned == [UnitId(1), UnitId(2), UnitId(3)]);
    const back = &world.unit(first);
    assert(back.alive && back.health == cast(int) back.stat(Stat.maxHealth) && back.body_.position == Vec3(-50, 0, 0) && !back.returnsAt.number);
    pass(world, 300);
    assert(!world.unit(UnitId(4)).alive && !world.returned.length);
    pass(world, 1);
    assert(world.unit(UnitId(4)).alive && world.returned == [UnitId(4)] && !world.ended && !world.rounds.won.length);
}

@safe unittest // the other side has groups of its own
{
    auto world = field();
    killIn(world, UnitId(1), 1000);
    killIn(world, UnitId(5), 1100);
    pass(world, 500);
    assert(world.unit(first).alive && !world.unit(UnitId(5)).alive);
    pass(world, 100);
    assert(world.unit(UnitId(5)).alive);
}

@safe unittest // a shot that is in the air when they fall and when they come back does nothing to them
{
    auto world = field();
    pass(world, breakSteps);
    step(world, [use(UnitId(5), "frostbolt", first)]);
    foreach (_; 0 .. 5 * ticksPerSecond)
        if (!world.projectiles.length)
            step(world, null);
    assert(world.projectiles.length == 1);
    world.projectiles[0].arrives = world.now + Ticks(700);
    kill(world, first);
    const events = pass(world, 800);
    const unit = &world.unit(first);
    assert(unit.alive && unit.health == cast(int) unit.stat(Stat.maxHealth) && !events.only!SpellLanded.length);
}

@safe unittest // 30 s of Ice Barrier, used 5 s before they fall: 15 are left when they are back after 10
{
    auto world = field();
    pass(world, breakSteps);
    step(world, [use(first, "ice_barrier")]);
    killIn(world, first, cast(uint) world.now.number + 300);
    pass(world, 600);
    assert(world.unit(first).alive);
    assert((cooldownEnds(world, world.unit(first), world.rules.spell(spell("ice_barrier"))) - world.now).count == 900);
}

@safe unittest // raised by a friend after 5 s: they do not come back a second time, and the group goes on without them
{
    auto world = field();
    killIn(world, first, 1000);
    killIn(world, second, 1100);
    pass(world, 200);
    raise(world, world.unit(first), world.unit(UnitId(3)), 50);
    pass(world, 300);
    assert(world.returned == [second] && world.unit(first).alive && world.unit(first).health < world.unit(second).health);
}

@safe unittest // in elimination nobody comes back
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    world.spawn(rogue, 80, 1, Body(Vec3(50, 0, 0), 0));
    kill(world, second);
    pass(world, 2000);
    assert(!world.unit(second).alive && !world.unit(second).returnsAt.number && !world.ended);
}
