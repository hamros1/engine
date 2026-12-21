/// Hand calculations for a moving capsule with one horizontal budget.
module engine.game.test.force;

import engine.core.math : Vec3;
import engine.game.collision : CollisionMap, Triangle, Water;
import engine.game.control : MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.movement : capsuleAt, MoveLimits, stepBody;
import engine.game.rules : Rules;
import engine.game.sweep : firstContact;
import engine.game.test.support;
import engine.game.travel : beginTravel, endTravel;
import engine.game.unit;
import std.algorithm : reverse;
import std.math : abs;

@safe:

private Triangle[] floor(float x, float end, float low = 0, float high = 0)
{
    const a = Vec3(x, -2, low), b = Vec3(end, -2, high), c = Vec3(end, 2, high), d = Vec3(x, 2, low);
    return [Triangle(a, b, c), Triangle(a, c, d)];
}

private Triangle wall(float x)
{
    return Triangle(Vec3(x, -4, -1), Vec3(x, 4, -1), Vec3(x, 0, 6));
}

private bool near(float x, float expected) => abs(x - expected) < 0.0001f;

private void start(CollisionMap map, const ref MovementDef rules, ref Body b, float yards = 5)
{
    assert(beginTravel(map, rules, b, Vec3(30, 0, 0), yards, 0, 30, true));
    assert(b.travel.forced && b.travel.serial == 1 && !b.travel.request);
}

unittest // Jump 49 steps. The descending chord meets support at 0.482023 of the next step.
{
    const r = new Rules(baseline()).movement;
    foreach (stop; [0.125f, 0.241012f, 0.4f, 0.5f, 6f])
    foreach (reversed; [false, true])
    {
        auto triangles = floor(-1, 8) ~ wall(stop + r.bodyRadius);
        if (reversed)
            triangles.reverse;
        auto map = new CollisionMap(triangles, []);
        Body b;
        b.jump = true;
        foreach (i; 0 .. 49)
            assert(stepBody(map, r, b, MoveLimits.init) == (i == 0));
        assert(near(b.position.z, 0.06394568f) && near(b.velocity.z, -7.798898f));
        start(map, r, b);
        auto owner = OwnState.init;
        owner.alive = true;
        owner.body_ = b;
        b.jump = true;
        assert(!stepBody(map, r, b, MoveLimits.init));
        assert(!predict(map, r, owner, MoveInput.init));
        assert(owner.body_ == b && !b.jump);
        assert(b.medium == Medium.ground && near(b.position.z, 0));
        assert(near(b.position.x, stop > 5 ? 0.5f : stop));
        assert(b.travel.remaining == (stop > 5 ? 9 : 0));
        foreach (_; 0 .. 9)
            stepBody(map, r, b, MoveLimits.init);
        assert(near(b.position.x, stop > 5 ? 5 : stop) && !b.travel.remaining);
    }
}

unittest // Wall before landing, a hold before the next step and clean expiry keep gravity.
{
    const r = new Rules(baseline()).movement;
    foreach (mode; ["wall", "held", "end", "free", "blocked carry"])
    {
        auto triangles = floor(-2, 8);
        if (mode == "wall" || mode == "blocked carry")
            triangles ~= wall(r.bodyRadius + (mode == "wall" ? 0.125f : 0.32f));
        auto map = new CollisionMap(triangles, []);
        Body b = {position: Vec3(0, 0, 2), medium: Medium.air, velocity: Vec3(7, 0, -6)};
        start(map, r, b, 0.25f); // half a step, gravity still gets the entire step
        if (mode == "end")
            endTravel(b);
        stepBody(map, r, b, MoveLimits(mode == "held"));
        assert(!b.travel.remaining && b.medium == Medium.air);
        assert(near(b.velocity.z, -6.321518f) && near(b.position.z, 1.897321f));
        assert(near(b.position.x, mode == "wall" ? 0.125f : mode == "held" || mode == "end" ? 0 : 0.25f));
        assert(b.velocity.x == (mode == "free" ? 7 : 0));
        const x = b.position.x;
        stepBody(map, r, b, MoveLimits.init);
        assert(near(b.position.x, x + (mode == "free" ? 7f / 60 : 0)));
    }
}

unittest // An existing jump retains its apex and full vertical motion. No second jump or air steering.
{
    const r = new Rules(baseline()).movement;
    auto map = flatGround();
    foreach (offset; [1, 20, 45])
    {
        Body b;
        b.direction = Vec3(0, 1, 0);
        b.jump = true;
        foreach (_; 0 .. offset)
            stepBody(map, r, b, MoveLimits.init);
        Body original = b;
        start(map, r, b);
        foreach (i; 0 .. 10)
        {
            b.direction = Vec3(-1, 0, 0);
            b.jump = true;
            stepBody(map, r, original, MoveLimits.init);
            assert(!stepBody(map, r, b, MoveLimits.init));
            assert(near(b.position.z, original.position.z) && near(b.velocity.z, original.velocity.z));
            assert(b.medium == original.medium && near(b.position.x, (i + 1) * 0.5f));
        }
        assert(!b.travel.remaining && b.velocity.y == (offset == 45 ? 0 : 7));
    }
}

unittest // Land on a 3:4 ramp. The sphere centre is r / cos(theta) above the surface.
{
    const r = new Rules(baseline()).movement;
    auto map = new CollisionMap(floor(-2, 6, -1.5f, 4.5f), []);
    Body b = {position: Vec3(0, 0, 0.3f), medium: Medium.air, velocity: Vec3(0, 0, -6)};
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    assert(b.medium == Medium.ground && b.travel.remaining == 9);
    assert(near(b.position.x, 0.5f) && near(b.position.z, 0.375f + 0.25f * r.bodyRadius));
    assert(map.deepest(capsuleAt(r, b.position)).depth <= 0.0001f);
}

unittest // A grazing edge between clear endpoints, an exact wall and deep water
{
    const r = new Rules(baseline()).movement;
    const corner = Triangle(Vec3(0.25f, 0.32f, 0), Vec3(0.25f, 1, 0), Vec3(0.25f, 0.32f, 3));
    auto map = new CollisionMap(floor(-1, 3) ~ corner, []);
    Body b = {position: Vec3(0, 0, 0.5f), medium: Medium.air};
    const hit = firstContact(map, r, capsuleAt(r, b.position), Vec3(0.5f, 0, 0));
    // 0.25 - sqrt(r^2 - 0.32^2)
    assert(!hit.unresolved && hit.blocked && near(hit.fraction * 0.5f, 0.156668f));
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    assert(!b.travel.remaining && near(b.position.x, 0.156668f));
    map = new CollisionMap(floor(-1, 3) ~ wall(r.bodyRadius), []);
    b = Body(Vec3(0, 0, 0.5f));
    b.medium = Medium.air;
    assert(!beginTravel(map, r, b, Vec3(30, 0, 0), 5, 0, 30, true));
    map = new CollisionMap(floor(-1, 3), [Water(Vec3(0.3f, -1, -1), Vec3(0.31f, 1, 3))]);
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    assert(!b.travel.remaining && near(b.position.x, 0.3f));
}

unittest // Rising into a horizontal ceiling at 0.05 yd. The rest of the tick starts falling.
{
    const r = new Rules(baseline()).movement;
    const z = 1.05f + r.bodyHeight;
    auto map = new CollisionMap(floor(-2, 6) ~ floor(-2, 6, z, z), []);
    Body b = {position: Vec3(0, 0, 1), medium: Medium.air, velocity: Vec3(0, 0, 6)};
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    const fraction = 0.05f / (6f / 60 - r.gravity / 7200);
    const left = (1 - fraction) / 60;
    assert(near(b.position.x, 0.5f * fraction) && !b.travel.remaining);
    assert(near(b.velocity.z, -r.gravity * left) && near(b.position.z, 1.05f - r.gravity * left * left / 2));
}

unittest // Terminal speed, a wall aloft and a ledge must never grant another step.
{
    const r = new Rules(baseline()).movement;
    auto map = new CollisionMap(floor(-1, 2) ~ wall(r.bodyRadius + 0.125f), []);
    Body b = {position: Vec3(0, 0, 3), medium: Medium.air, velocity: Vec3(7, 0, -r.fallSpeedMax)};
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    assert(near(b.position.x, 0.125f) && near(b.position.z, 3 - r.fallSpeedMax / 60));
    assert(!b.travel.remaining && b.velocity == Vec3(0, 0, -r.fallSpeedMax));
    map = new CollisionMap(floor(-2, 0.05f), []);
    b = Body.init;
    start(map, r, b);
    stepBody(map, r, b, MoveLimits.init);
    // 0.05 + radius x sin(50 degrees)
    assert(near(b.position.x, 0.305348f) && !b.travel.remaining);
}

unittest // Full endpoint contact on a wall aloft consumes gravity once. The fall continues.
{
    const r = new Rules(baseline()).movement;
    auto map = new CollisionMap(floor(-2, 6) ~ wall(r.bodyRadius + 0.5f), []);
    Body b = {position: Vec3(0, 0, 2), medium: Medium.air, velocity: Vec3(7, 0, -6)};
    Body falling = b;
    falling.velocity.x = 0;
    start(map, r, b);
    foreach (i; 0 .. 20)
    {
        stepBody(map, r, b, MoveLimits.init);
        stepBody(map, r, falling, MoveLimits.init);
        assert(near(b.position.x, 0.5f) && !b.travel.remaining);
        assert(b.medium == falling.medium && near(b.position.z, falling.position.z));
        assert(near(b.velocity.z, falling.velocity.z) && near(b.velocity.x, 0));
    }
    assert(b.medium == Medium.ground);
}

unittest // Travel parallel to a wall and voluntary full steps still complete normally.
{
    const r = new Rules(baseline()).movement;
    const stride = 32f / 60;
    auto map = new CollisionMap(floor(-2, 6) ~ wall(r.bodyRadius + stride), []);
    Body b;
    assert(beginTravel(map, r, b, Vec3(32, 0, 0), 8, 1, 32));
    stepBody(map, r, b, MoveLimits.init);
    assert(near(b.position.x, stride) && b.travel.remaining == 14);
    stepBody(map, r, b, MoveLimits.init);
    assert(near(b.position.x, stride) && !b.travel.remaining);

    // Normal diagonal walking slides along the wall.
    b.direction = Vec3(1, 1, 0);
    stepBody(map, r, b, MoveLimits.init);
    assert(near(b.position.x, stride) && near(b.position.y, 0.082496f));
    const y = b.position.y;
    assert(beginTravel(map, r, b, Vec3(0, 30, 0), 5, 0, 30, true));
    stepBody(map, r, b, MoveLimits.init);
    assert(near(b.position.x, stride) && near(b.position.y, y + 0.5f) && b.travel.remaining == 9);
}

unittest // One geometry query reports the attained point independently of the goal.
{
    import engine.game.sweep : sweep;
    const r = new Rules(baseline()).movement;
    const map = new CollisionMap(floor(-2, 6) ~ wall(0.5f + r.bodyRadius), []);
    const start = Vec3.init;
    const shortStep = sweep(map, r, start, Vec3(0.49f, 0, 0));
    assert(shortStep.reached && !shortStep.contact && near(shortStep.end.x, 0.49f));
    const exact = sweep(map, r, start, Vec3(0.5f, 0, 0));
    assert(exact.reached && exact.contact && near(exact.end.x, 0.5f));
    const beyond = sweep(map, r, start, Vec3(1, 0, 0));
    assert(!beyond.reached && beyond.contact && beyond.end == exact.end);
    const blocked = sweep(map, r, exact.end, Vec3(1, 0, 0));
    assert(!blocked.reached && blocked.end == exact.end);
    const parallel = sweep(map, r, exact.end, Vec3(0.5f, 0.5f, 0));
    assert(parallel.reached && !parallel.contact && near(parallel.end.y, 0.5f));
    const away = sweep(map, r, exact.end, start);
    assert(away.reached && !away.contact && near(away.end.x, 0));
}
