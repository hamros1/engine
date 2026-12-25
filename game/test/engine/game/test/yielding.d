/// Fights that nobody dies of, on the real rows of the flag duel: border 50 yards, back within 40, 10 s, which are 600 steps. One runs 7 yards a second.
module engine.game.test.yielding;

import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.test.support;
import engine.game.travel : beginTravel;
import engine.game.unit;
import engine.game.world : World;
import engine.game.yielding : borderOf;
import std.math : abs, PI;

private enum flagDuel = ModeId(5);

/// They face each other, with the middle between them unless it is said.
private World flagged(ClassId a, ClassId b, Vec3 from, Vec3 to, Vec3 middle = Vec3.init) @safe
{
    auto world = new World(new Rules(withoutLuck), flatGround(), flagDuel, 1);
    world.middle = middle;
    world.spawn(a, 80, 0, Body(from, 0));
    world.spawn(b, 80, 1, Body(to, PI));
    return world;
}

private void strike(World world, UnitId from, UnitId to, double amount) @safe
{
    Hit hit = {source: from, target: to, schools: Schools(School.holy), amount: amount};
    apply(world, hit);
}

private Command[] runs(UnitId who, float x, float facing) @safe
{
    return [order(who, Move(Vec3(x, 0, 0), facing))];
}

@safe unittest // the blow that would fell leaves 1: out, kneeling, and the other has won. Elsewhere the same blow kills
{
    auto world = flagged(mage, rogue, Vec3(-10, 0, 0), Vec3(10, 0, 0));
    play(world, 100);
    strike(world, first, second, 1_000_000);
    const unit = &world.unit(second);
    assert(unit.health == 1 && !unit.alive && unit.yielded == Yielded.beaten && world.unit(first).yielded == Yielded.no);
    assert(world.events.only!UnitDied == [UnitDied(second, first)]);
    assert(step(world, null).only!MatchEnded == [MatchEnded(0, false)] && world.ended);

    auto arena = duel(withoutLuck, mage, rogue, 20);
    strike(arena, first, second, 1_000_000);
    assert(!arena.unit(second).health && !arena.unit(second).alive && !arena.unit(second).yielded);
}

@safe unittest // a blow that leaves 1 by itself fells nobody, and the next one does
{
    auto world = flagged(mage, rogue, Vec3(-10, 0, 0), Vec3(10, 0, 0));
    Hit hit = {source: first, target: second, schools: Schools(School.holy), amount: 1000};
    const whole = world.unit(second).health;
    apply(world, hit);
    const blow = whole - world.unit(second).health;
    assert(blow > 0);
    world.unit(second).health = blow + 1;
    apply(world, hit);
    assert(world.unit(second).health == 1 && world.unit(second).alive);
    apply(world, hit);
    assert(world.unit(second).health == 1 && !world.unit(second).alive);
}

@safe unittest // two spears of ice that land in the same step: both are out, and nobody has won
{
    auto world = flagged(mage, mage, Vec3(-10, 0, 0), Vec3(10, 0, 0));
    world.unit(first).health = world.unit(second).health = 1;
    const events = play(world, 3000, use(first, "ice_lance", second), use(second, "ice_lance", first));
    assert(events.only!UnitDied.length == 2 && events.only!MatchEnded == [MatchEnded(0, true)]);
    foreach (ref unit; world.units)
        assert(unit.health == 1 && unit.yielded == Yielded.beaten);
}

@safe unittest // who bleeds and is beaten bleeds no more, and nothing ticks after the end: not on the winner either
{
    auto world = flagged(rogue, rogue, Vec3(-1, 0, 0), Vec3(1, 0, 0));
    foreach (id; [first, second])
    {
        world.unit(id).comboPoints = 5;
        world.unit(id).comboTarget = id == first ? second : first;
    }
    play(world, 100, useOnly(first, "rupture", second) ~ useOnly(second, "rupture", first));
    assert(world.unit(first).auras.length && world.unit(second).auras.length);
    world.unit(first).health = 1;           // the next tick would fell the winner
    strike(world, first, second, 1_000_000);
    const events = play(world, 5000);
    assert(events.only!MatchEnded == [MatchEnded(0, false)] && !events.only!Damaged.length);
    assert(world.unit(first).alive && world.unit(first).health == 1 && world.unit(second).health == 1);
    foreach (ref aura; world.unit(second).auras)
        assert(world.rules.isPassive(aura.spell));
}

@safe unittest // from 49.95 yards a step of 7/60 = 0.1167 leads to 50.07: warned in step 1, and fled in step 601. Whoever flees keeps their health
{
    auto world = flagged(mage, rogue, Vec3(49.95, 0, 0), Vec3(10, 0, 0));
    const whole = world.unit(first).health;
    step(world, runs(first, 1, 0));
    assert(world.unit(first).awayUntil == Tick(601) && !world.unit(second).awayUntil.number, "warned");
    step(world, runs(first, 0, 0));
    foreach (_; 2 .. 600)
        step(world, null);
    assert(world.now == Tick(600) && !world.ended && world.unit(first).alive);
    assert(step(world, null).only!MatchEnded == [MatchEnded(1, false)] && world.unit(first).yielded == Yielded.fled && world.unit(first).health == whole);
}

@safe unittest // at 50 exactly nobody is warned. Back at 45 the time runs on, and at 40 it is over: 10.07 yards at 7 a second are 87 steps
{
    auto world = flagged(mage, rogue, Vec3(50, 0, 0), Vec3(10, 0, 0));
    step(world, null);
    assert(!world.unit(first).awayUntil.number);
    step(world, runs(first, 1, 0));
    assert(world.unit(first).awayUntil == Tick(602));
    uint steps;
    for (; world.unit(first).awayUntil.number; steps++)
    {
        assert(world.unit(first).body_.position.x > 40 && steps < 200);
        step(world, runs(first, -1, PI));
    }
    assert(steps == 87 && world.unit(first).alive, "back");
    // and it begins anew the next time
    world.unit(first).body_.position = Vec3(60, 0, 0);
    step(world, runs(first, 0, 0));
    assert(world.unit(first).awayUntil == world.now + (Tick(600) - Tick(0)));
}

@safe unittest // thrown over the border from 48 to 53: the same warning and the same time, and 13 yards back are 112 steps. High up counts too
{
    auto world = flagged(mage, rogue, Vec3(48, 0, 0), Vec3(40, 0, 0));
    step(world, null);
    auto unit = &world.unit(first);
    assert(beginTravel(world.map, world.rules.movement, unit.body_, Vec3(30, 0, 0), 5, 0, 30, true));
    foreach (_; 0 .. 10)                    // 5 yards at 30 a second
        step(world, null);
    assert(abs(unit.body_.position.x - 53) < 0.01f && unit.awayUntil.number && unit.alive);
    foreach (_; 0 .. 111)
        step(world, runs(first, -1, PI));
    assert(unit.awayUntil.number);
    step(world, runs(first, -1, PI));
    assert(!unit.awayUntil.number && !world.ended);

    auto high = flagged(mage, rogue, Vec3(30, 0, 41), Vec3(0, 0, 0));       // 30 across and 41 up are 50.8 away
    step(high, null);
    assert(high.unit(first).awayUntil.number);
}

@safe unittest // giving up loses with all one's health. Where nobody yields it is not heard
{
    auto world = flagged(mage, rogue, Vec3(-10, 0, 0), Vec3(10, 0, 0));
    const whole = world.unit(second).health;
    const events = step(world, [order(second, GiveUp())]);
    assert(events.only!MatchEnded == [MatchEnded(0, false)] && world.unit(second).yielded == Yielded.gaveUp && world.unit(second).health == whole);
    auto arena = duel(withoutLuck, mage, rogue, 20);
    step(arena, [order(second, GiveUp())]);
    assert(!arena.ended && arena.unit(second).alive && !borderOf(arena).id);
}

@safe unittest // two against one: whoever is out cannot be struck any more, and the friend fights on
{
    auto world = flagged(mage, rogue, Vec3(-10, 0, 0), Vec3(10, 0, 0));
    const third = world.spawn(mage, 80, 1, Body(Vec3(10, 3, 0), PI));
    play(world, 100);
    strike(world, first, second, 1_000_000);
    assert(!step(world, null).only!MatchEnded.length && !world.ended);
    strike(world, first, second, 1_000_000);
    assert(world.unit(second).health == 1);
    strike(world, first, third, 1_000_000);
    assert(step(world, null).only!MatchEnded == [MatchEnded(0, false)]);
}

@safe unittest // the same commands give the same fight
{
    World played()
    {
        auto world = flagged(rogue, mage, Vec3(48, 0, 0), Vec3(44, 0, 0));
        play(world, 4000, runs(first, 1, 0) ~ use(second, "frostbolt", first));
        return world;
    }
    const a = played, b = played;
    assert(a.unit(first).awayUntil.number && a.unit(first).awayUntil == b.unit(first).awayUntil && a.unit(first).health == b.unit(first).health && a.unit(first).body_ == b.unit(first).body_);
}
