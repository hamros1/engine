/// How bodies move over the small arena. Distances are in yards, worked out by hand from the movement table.
module engine.game.test.moving;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.events;
import engine.game.mapdata : buildCollision, standingAt;
import engine.game.movement;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max;
import std.math : abs, PI;

private struct Walker
{
    const CollisionMap map;
    MovementDef rules;
    Body body_;

@safe:

    /// Runs toward a direction for a while and returns the greatest height on the way.
    float go(Vec3 direction, float seconds, bool jump = false)
    {
        float highest = body_.position.z;
        body_.direction = direction;
        body_.jump = jump;
        foreach (_; 0 .. cast(int)(seconds * 60 + 0.5f))
        {
            stepBody(map, rules, body_, MoveLimits.init);
            highest = max(highest, body_.position.z);
        }
        return highest;
    }
}

private Walker at(float x, float y, float z = 0) @safe
{
    return Walker(buildCollision(smallArena()), new Rules(baseline()).movement, Body(Vec3(x, y, z)));
}

private enum east = Vec3(1, 0, 0), west = Vec3(-1, 0, 0), north = Vec3(0, 1, 0), south = Vec3(0, -1, 0);
private enum still = Vec3.init;

private bool near(float a, float b, float by = 0.02f) @safe
{
    return abs(a - b) <= by;
}

@safe unittest // running, backing off, strafing
{
    auto w = at(-30, 0);
    w.go(east, 1);
    assert(near(w.body_.position.x, -23) && near(w.body_.position.z, 0, 1e-5));
    w.go(west, 1);                                  // still looks east
    assert(near(w.body_.position.x, -27.5));
    w.go(north, 1);
    assert(near(w.body_.position.y, 7) && w.body_.medium == Medium.ground);
}

@safe unittest // a jump: 7.9555 up against 19.2911 of gravity is 1.64 high and 0.825 s long
{
    auto w = at(-30, 0);
    assert(near(w.go(east, 0.8, true), 1.64) && w.body_.medium == Medium.air);
    w.go(east, 0.05);
    assert(w.body_.medium == Medium.ground && near(w.body_.position.z, 0, 0.001));
    const x = w.body_.position.x;
    w.go(east, 0.1, true);
    w.go(west, 0.5);                                // no steering in the air
    assert(near(w.body_.position.x, x + 0.6 * 7));
    w.go(still, 1);
    const landed = w.body_.position.x;
    w.go(still, 0.2, true);
    w.go(east, 0.3);                                // but a jump from standing can still go somewhere
    assert(near(w.body_.position.x, landed + 0.3 * 7));
}

@safe unittest // a wall stops, and lets slide along it
{
    auto w = at(-20, 10);
    w.go(east, 2);
    assert(near(w.body_.position.x, -14.5 - 1.0 / 3) && near(w.body_.position.y, 10));
    w.go(Vec3(1, -1, 0), 0.5);
    assert(near(w.body_.position.x, -14.5 - 1.0 / 3) && near(w.body_.position.y, 10 - 0.5 * 7 * 0.7071));
    auto jumper = at(-20, 10);
    foreach (_; 0 .. 5)
        jumper.go(east, 1, true);                   // 4 yards are too high
    assert(jumper.body_.position.x < -14.5);
}

@safe unittest // a low step is walked up and down, a ledge is not, a ramp leads up to it
{
    auto w = at(-8, 20);
    w.go(east, 1);
    assert(near(w.body_.position.z, 0.8) && near(w.body_.position.x, -1) && w.body_.medium == Medium.ground);
    w.go(east, 1.5);
    assert(near(w.body_.position.z, 0) && w.body_.position.x > 9 && w.body_.medium == Medium.ground);

    auto under = at(-28, -10);
    under.go(south, 2);
    assert(near(under.body_.position.y, -15 + 1.0 / 3) && near(under.body_.position.z, 0, 1e-5));

    auto up = at(-12, -20);
    up.body_.facing = PI;
    assert(near(up.go(west, 2), 3) && near(up.body_.position.z, 3));
    up.go(south, 0.85);
    assert(up.body_.medium == Medium.air);          // over the edge
    up.go(still, 1);
    assert(up.body_.medium == Medium.ground && near(up.body_.position.z, 0));
}

@safe unittest // a steep bank cannot be climbed, and nobody can stand on it
{
    auto w = at(26, 30);
    assert(w.go(east, 3) < 0.1 && w.body_.position.x < 28.6);
    auto dropped = at(30.5, 30, 5);
    dropped.body_.medium = Medium.air;
    dropped.go(still, 4);
    assert(dropped.body_.medium == Medium.ground && near(dropped.body_.position.z, 0) && dropped.body_.position.x < 28.7);
}

@safe unittest // the pool: in, along the surface, down, and out again on both sides
{
    auto w = at(-12, -20);
    w.go(east, 1.5);
    assert(w.body_.medium == Medium.water);
    assert(near(w.body_.position.z, -0.3 - 1.5, 0.05));     // the water carries at 1.5 over the feet
    const x = w.body_.position.x;
    w.go(Vec3(0, 1, 0), 0.5);
    assert(near(w.body_.position.x, x) && near(w.body_.position.y, -20 + 0.5 * 4.722));
    w.go(Vec3(0, 0, -1), 1);
    assert(w.body_.position.z < -2.2);
    w.go(Vec3(0, 0, 1), 3);
    assert(near(w.body_.position.z, -1.8, 0.05));
    w.go(east, 2);
    assert(w.body_.medium == Medium.ground && near(w.body_.position.z, 0) && w.body_.position.x > 9);

    auto jumper = at(0, -20, -1.9);
    assert(near(jumper.go(still, 1, true), 0.24, 0.05));    // 9.0967 up is 2.14 yards
}

@safe unittest // walls and pillars stop spells, and low things do not
{
    const map = buildCollision(smallArena());
    auto world = new World(new Rules(withoutLuck()), map, elimination, 1);
    world.spawn(mage, 80, 0, Body(Vec3(-10, 0, 0), 0));
    world.spawn(rogue, 80, 1, Body(Vec3(10, 0, 0), PI));
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastFailed[0].reason == CastFailure.notInSight);
    world.unit(second).body_.position = Vec3(10, 8, 0);
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastLaunched.length == 1);

    // hidden behind the pillar when the cast ends
    play(world, 1500);
    assert(play(world, 50, use(first, "frostbolt", second)).only!CastStarted.length == 1);
    world.unit(second).body_.position = Vec3(10, 0, 0);
    assert(play(world, 2500).only!CastFailed[0].reason == CastFailure.notInSight);

    const head = Vec3(0, 0, 2);
    assert(map.isClear(Vec3(-9, 20, 0) + head, Vec3(9, 20, 0) + head));     // over the low step
    assert(!map.isClear(Vec3(-20, 10, 0) + head, Vec3(-9, 10, 0) + head));  // through the wall
    assert(!map.isClear(Vec3(-28, -10, 0) + head, Vec3(-28, -30, 0) + head)); // through the ledge
}

@safe unittest // a root holds, and rooted is not moving: the cast goes on
{
    auto world = duel(withoutLuck(), mage, mage, 5);
    play(world, 50, use(second, "frost_nova"));
    play(world, 500, order(first, Move(Vec3(1, 0, 0), 0, true)), use(first, "fireball", second));
    assert(world.unit(first).body_.position == Vec3.init && world.unit(first).isCasting);
}

@safe unittest // wherever people run and jump, nobody gets into or out of the map
{
    const map = buildCollision(smallArena());
    const rules = new Rules(baseline()).movement;
    auto random = Random(11);
    foreach (run; 0 .. 40)
    {
        auto walker = Walker(map, rules, standingAt(smallArena(), run % 2 ? "blue" : "red"));
        const limits = MoveLimits(false, run % 4 == 0 ? 1.7 : 1, 1);
        foreach (i; 0 .. 60 * 60)
        {
            if (i % 20 == 0 && random.below(3) == 0)
                walker.body_.direction = Vec3(random.between(-100, 100), random.between(-100, 100), random.between(-50, 50));
            walker.body_.facing = random.between(-3, 3);
            walker.body_.jump = random.below(40) == 0;
            stepBody(map, rules, walker.body_, limits);
            const p = walker.body_.position;
            assert(abs(p.x) < 40 && abs(p.y) < 40 && p.z > -4.01 && p.z < 8);
            assert(map.deepest(capsuleAt(rules, p)).depth < 0.01);
        }
        walker.go(still, 5);
        assert(walker.body_.medium != Medium.air);      // nobody hangs anywhere
    }
}

@safe unittest // Baseline: losing all horizontal speed on a wall permits another choice in midair.
{
    import engine.core.flags : Flags;
    import engine.game.control : Button, MoveInput, moveOf, ownState, predict;

    auto world = new World(new Rules(baseline()), buildCollision(smallArena()), elimination, 1);
    world.spawn(mage, 80, 0, Body(Vec3(-15, 10, 0), 0));
    world.spawn(rogue, 80, 1, Body(Vec3(-20, 10, 0), PI));
    auto owner = ownState(world, first, 0);
    foreach (uint number; 1 .. 61)
    {
        auto keys = Flags!Button(number <= 2 ? Button.forward : Button.left);
        if (number == 1)
            keys.add(Button.jump);
        const input = MoveInput(number, keys);
        predict(world.map, world.rules.movement, owner, input);
        step(world, [order(first, moveOf(input))]);
        const body_ = world.unit(first).body_;
        assert(owner.body_ == body_ && owner.lastInput == number);
        if (number == 2)
        {
            // West face at -14.5, feet one radius short. Height after 2/60 s is 0.254466.
            assert(near(body_.position.x, -14.833333f, 1e-5f) && near(body_.position.z, 0.254466f, 1e-5f));
            assert(body_.medium == Medium.air && body_.velocity.x == 0 && body_.velocity.y == 0);
            owner = ownState(world, first, number);
        }
        if (number == 3)
        {
            assert(body_.medium == Medium.air && body_.velocity.y == 7);
            assert(near(body_.position.y, 10 + 7.0f / 60, 1e-5f));
        }
    }
    assert(owner.body_.medium == Medium.ground);
}

@safe unittest // Baseline: a pending standing jump lets a cast start before movement stops it in the same step.
{
    auto world = duel(baseline(), mage, rogue, 5);
    const events = step(world, [order(first, Move(still, 0, true)), use(first, "fireball", second)]);
    assert(events.length == 2);
    assert(events[0 .. 1].only!CastStarted.length == 1);
    assert(events[1 .. 2].only!CastStopped.length == 1);
    assert(!world.unit(first).isCasting && world.unit(first).body_.medium == Medium.air);
    // 7.9555 / 60 - 19.2911 / (2 * 60 * 60)
    assert(near(world.unit(first).body_.position.z, 0.129912f, 1e-6f));
}

@safe unittest // The head hits a ceiling after 0.05 yards of the first 0.129912-yard rise.
{
    import engine.game.mapdata : MapSolidDef, SolidKind;
    auto arena = smallArena();
    auto rules = new Rules(baseline()).movement;
    arena.solids ~= MapSolidDef(0, SolidKind.box, Vec3(-30, 0, rules.bodyHeight + 0.05f), Vec3(4, 4, 1));
    auto map = buildCollision(arena);
    auto body_ = Body(Vec3(-30, 0, 0));
    body_.jump = true;
    assert(canTakeOff(map, rules, body_, MoveLimits.init));
    assert(stepBody(map, rules, body_, MoveLimits.init));
    // Landing is checked before the ceiling normal cancels the upward speed.
    assert(body_.medium == Medium.air && near(body_.position.z, 0.05f, 1e-5f));
    assert(near(body_.velocity.z, 0, 1e-5f) && !canTakeOff(map, rules, body_, MoveLimits.init));
    // 19.2911 * (4/60)^2 / 2 = 0.04287 yards. The fifth falling step reaches the floor.
    foreach (i; 1 .. 6)
    {
        assert(!stepBody(map, rules, body_, MoveLimits.init));
        assert(body_.medium == (i == 5 ? Medium.ground : Medium.air));
    }
}

@safe unittest // Pool surface at -0.3. Only the top 0.2 yards past swim depth allow a water jump.
{
    foreach (z; [-1.75f, -1.9f, -2.1f, -3f])
    foreach (held; [false, true])
    {
        auto w = at(0, -20, z);
        w.body_.medium = Medium.water;
        w.body_.jump = true;
        const limits = MoveLimits(held);
        const possible = !held && z > -2;
        assert(canTakeOff(w.map, w.rules, w.body_, limits) == possible);
        assert(w.body_.medium == Medium.water && w.body_.position.z == z && w.body_.jump);
        assert(stepBody(w.map, w.rules, w.body_, limits) == possible);
        if (possible)
        {
            assert(w.body_.medium == Medium.air);
            assert(near(w.body_.velocity.z, 9.0967f - 19.2911f / 60, 1e-5f));
        }
        else if (z < -2)
            assert(w.body_.medium == Medium.water);
    }
}
