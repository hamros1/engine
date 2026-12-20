module engine.game.test.travel;

import engine.core.math : Vec3;
import engine.game.collision : CollisionMap, Triangle, Water;
import engine.game.mapdata : buildCollision;
import engine.game.movement : stepBody, MoveLimits, steer, Move;
import engine.game.rules : Rules;
import engine.game.test.support;
import engine.game.travel;
import engine.game.unit;
import std.math : abs;

@safe:

private enum east = Vec3(42, 0, 0);

private Triangle[] floor(float x, float end, float low = 0, float high = 0)
{
    const a = Vec3(x, -1, low), b = Vec3(end, -1, high), c = Vec3(end, 1, high), d = Vec3(x, 1, low);
    return [Triangle(a, b, c), Triangle(a, c, d)];
}

unittest // the first 0.7 yd crosses a zero-thickness wall between two clear endpoints
{
    const r = new Rules(baseline()).movement;
    const wall = Triangle(Vec3(0.35f, -2, 0), Vec3(0.35f, 2, 0), Vec3(0.35f, 0, 4));
    const map = new CollisionMap(floor(-1, 2) ~ wall, []);
    Body body_;
    assert(beginTravel(map, r, body_, east, 15, 1));
    stepBody(map, r, body_, MoveLimits.init);
    assert(abs(body_.position.x - (0.35f - r.bodyRadius)) < 0.0001f);
    assert(!body_.travel.remaining);
    body_.jump = true;
    assert(!beginTravel(map, r, body_, east, 15, 2) && body_.jump);
    assert(beginTravel(map, r, body_, -east, 15, 3));
    assert(!stepBody(map, r, body_, MoveLimits.init));
    assert(body_.position.x < -0.68f && !body_.jump);
}

unittest // a corner grazes the capsule even though the centre line misses
{
    const r = new Rules(baseline()).movement;
    const wall = Triangle(Vec3(0.35f, 0.32f, 0), Vec3(0.35f, 1, 0), Vec3(0.35f, 0.32f, 3));
    const map = new CollisionMap(floor(-1, 2) ~ wall, []);
    Body b;
    assert(beginTravel(map, r, b, east, 15, 1));
    stepBody(map, r, b, MoveLimits.init);
    assert(!b.travel.remaining && abs(b.position.x - 0.256668f) < 0.0001f);
}

unittest // a gap that the ball can bridge, then a loss of support wholly inside the tick
{
    const r = new Rules(baseline()).movement;
    foreach (gap; [0f, 0.2f, 0.6f])
    {
        const map = new CollisionMap(floor(-1, 0.05f) ~ floor(0.05f + gap, 2), []);
        Body b;
        assert(beginTravel(map, r, b, east, 15, 1));
        stepBody(map, r, b, MoveLimits.init);
        if (gap < 0.6f)
            assert(b.position.x == 0.7f && b.travel.remaining);
        else // support ends 0.333333 sin(50 degrees) past the lip
            assert(abs(b.position.x - 0.30534f) < 0.001f && !b.travel.remaining);
    }
}

unittest // connected ramp, too steep, deep and shallow water
{
    const r = new Rules(baseline()).movement;
    foreach (rise; [1f, 2f])
    {
        const map = new CollisionMap(floor(-1, 0.3f) ~ floor(0.3f, 1.3f, 0, rise), []);
        Body b;
        assert(beginTravel(map, r, b, east, 15, 1));
        stepBody(map, r, b, MoveLimits.init);
        if (rise == 1)
            assert(b.travel.remaining && abs(b.position.z - 0.53807f) < 0.001f);
        else
            assert(!b.travel.remaining && b.position.x < 0.3f);
    }
    foreach (depth; [1f, 2f])
    {
        const map = new CollisionMap(floor(-1, 2), [Water(Vec3(0.3f, -1, -1), Vec3(0.31f, 1, depth))]);
        Body b;
        assert(beginTravel(map, r, b, east, 15, 1));
        stepBody(map, r, b, MoveLimits.init);
        if (depth == 1)
            assert(b.travel.remaining);
        else
            assert(!b.travel.remaining && b.position.x < 0.3f && b.position.x > 0.299f);
    }
}

unittest // 15 yards at 42 yards/s takes 21 full ticks and 0.3 yards
{
    const map = buildCollision(smallArena());
    const r = new Rules(baseline()).movement;
    Body b = Body(Vec3(-30, 0, 0));
    assert(beginTravel(map, r, b, east, 15, 3));
    assert(!beginTravel(map, r, b, -east, 15, 4));
    foreach (_; 0 .. 21)
    {
        steer(b, Move(Vec3(0, 1, 0), 1, true), true);
        assert(!stepBody(map, r, b, MoveLimits(false, 0.5f, 0.5f)));
        assert(b.facing == 1 && b.travel.remaining && b.position.y == 0);
    }
    assert(abs(b.position.x + 15.3f) < 0.001f);
    stepBody(map, r, b, MoveLimits.init);
    assert(abs(b.position.x + 15) < 0.001f && !b.travel.remaining);
    stepBody(map, r, b, MoveLimits.init);
    assert(b.position.y > 0);
}

unittest // starting in contact, moving parallel, then moving away
{
    const r = new Rules(baseline()).movement;
    const map = buildCollision(smallArena());
    Body b = Body(Vec3(13.5f - r.bodyRadius, 10, 0));
    assert(!beginTravel(map, r, b, east, 15, 1));
    assert(beginTravel(map, r, b, Vec3(0, 42, 0), 15, 2));
    stepBody(map, r, b, MoveLimits.init);
    assert(b.travel.remaining && abs(b.position.y - 10.7f) < 0.001f);
    stepBody(map, r, b, MoveLimits(true));
    assert(!b.travel.remaining && beginTravel(map, r, b, -east, 15, 3));
}
