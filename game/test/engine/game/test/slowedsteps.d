/// How high a rim one walks up does not depend on how fast one is.
///
/// The ball under the feet has a radius r of 1/3 yard, and stands on an edge only where the edge's normal points up by 0.6428 or more: with its middle no more than
/// 0.766 r = 0.2553 yards before the edge. A rim of height h stops it sqrt(r² - (r - h)²) before the edge, and from a third of a yard up at r. So one step has to be
/// as long as what lies between: 0 for 0.1 yards (the ball rolls over anything up to 0.119), 0.0502 for 0.2, and 0.0780 for a third and everything higher. In 1/60 s
/// a run of 7 yards a second makes 0.1167. Going back makes 0.0750, and a run slowed by 30, 50, 70 and 90 percent 0.0817, 0.0583, 0.0350 and 0.0117.
module engine.game.test.slowedsteps;

import engine.core.math : normalized, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.movement;
import engine.game.rules : Rules;
import engine.game.test.support : baseline;
import engine.game.unit : Body, Medium;
import std.algorithm : max, min;
import std.conv : text;
import std.math : abs, PI, sqrt;

private struct Pace { float slow; bool back; float speed; }
private enum paces = [Pace(0, false, 7), Pace(0.3f, false, 4.9f), Pace(0.5f, false, 3.5f), Pace(0.7f, false, 2.1f), Pace(0.9f, false, 0.7f),
    Pace(0, true, 4.5f), Pace(0.3f, true, 3.15f), Pace(0.5f, true, 2.25f), Pace(0.7f, true, 1.35f), Pace(0.9f, true, 0.45f)];

/// Level ground, and from x = 0 on something of this height, so wide and so deep.
private CollisionMap rimmed(float height, float deep = 20)
{
    MapTables map;
    map.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1)), MapSolidDef(2, SolidKind.box, Vec3(deep / 2, 0, 0), Vec3(deep, 60, height))];
    return buildCollision(map);
}

private MoveLimits limitsOf(Pace pace) { return MoveLimits(false, 1 - pace.slow, 1 - pace.slow); }

unittest // Every height that may be stepped, at every pace: one is up, on the ground all the way, and hardly sooner than the way takes
{
    const rules = new Rules(baseline()).movement;
    foreach (height; [0.1f, 0.2f, 1 / 3f, 0.5f, 0.8f, 1])
    {
        const map = rimmed(height);
        foreach (pace; paces)
        {
            auto body_ = Body(Vec3(-1, 0, 0), pace.back ? PI : 0);
            body_.direction = Vec3(1, 0, 0);
            const steps = cast(int)(2 * 60 / pace.speed + 0.5f);        // for the two yards to 1 yard behind the rim
            foreach (step; 1 .. steps + 1)
            {
                const before = body_.position.x;
                stepBody(map, rules, body_, limitsOf(pace));
                assert(body_.medium == Medium.ground, text(height, pace, step));
                // Never further in one step than a run makes, and never behind what the pace makes by a whole step
                assert(body_.position.x - before <= 7 / 60f + 1e-4f && body_.position.x - before > -1e-4f, text(height, pace, step));
            }
            assert(abs(body_.position.z - height) < 0.001f, text(height, pace, body_.position));
            // It is ahead by no more than the 0.078 yards that it was short of the edge and a quarter of a run's step
            const ahead = body_.position.x - (-1 + steps * pace.speed / 60);
            assert(ahead > -7 / 60f && ahead < 0.0780f + 7 / 240f + 0.001f, text(height, pace, ahead));
        }
    }
}

unittest // What is too high for a run is too high at every pace. A yard up and a run's step on, the ball's middle is 0.3333 - 0.1167 = 0.2167 yards before the edge, and
// it rolls up if the edge is 0.2167 * 0.6428 / 0.7660 = 0.1818 or more below it: 1.3333 - 0.1818 = 1.1515 yards
{
    const rules = new Rules(baseline()).movement;
    foreach (height; [1.145f, 1.158f, 1.5f])
        foreach (pace; paces)
        {
            auto body_ = Body(Vec3(-1, 0, 0), pace.back ? PI : 0);
            body_.direction = Vec3(1, 0, 0);
            const map = rimmed(height);
            foreach (_; 0 .. cast(int)(3 * 60 / pace.speed))
                stepBody(map, rules, body_, limitsOf(pace));
            if (height < 1.15f)
                assert(abs(body_.position.z - height) < 0.001f, text(height, pace, body_.position));
            else
                assert(abs(body_.position.z) < 0.001f && abs(body_.position.x + 1 / 3f) < 0.001f, text(height, pace, body_.position));
        }
}

unittest // Four steps of 0.3 up, 0.4 yards deep, and the same again down: nobody hangs, and slowed one gains no more than those few hundredths on each
{
    const rules = new Rules(baseline()).movement;
    MapTables stairs;
    stairs.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1))];
    foreach (i; 0 .. 4)                                                 // from 0.4 i to 6 - 0.4 i
        stairs.solids ~= MapSolidDef(2 + i, SolidKind.box, Vec3(3, 0, 0.3f * i), Vec3(6 - 0.8f * i, 8, 0.3f));
    const map = buildCollision(stairs);
    foreach (pace; paces)
    {
        auto body_ = Body(Vec3(-1, 0, 0), pace.back ? PI : 0);
        body_.direction = Vec3(1, 0, 0);
        int steps;
        float top = 0;
        for (; body_.position.x < 10; steps++)                          // a run falls off the last of them, and is down again there
        {
            stepBody(map, rules, body_, limitsOf(pace));
            top = max(top, body_.position.z);
            assert(steps < 2 * 11 * 60 / pace.speed, text(pace, body_.position));
        }
        assert(abs(top - 1.2f) < 0.001f && abs(body_.position.z) < 0.001f, text(pace, top, body_.position));
        assert(steps * pace.speed / 60 > 11 - 4 * 0.11f - 0.2f, text(pace, steps));
    }
}

unittest // Whoever comes at a slant gets up where a run gets up, at any pace, and slides along where a run slides
{
    const rules = new Rules(baseline()).movement;
    const map = rimmed(0.8f);
    foreach (slant; [0.3f, 1, 4])                                       // yards aside for each yard ahead. 4: 0.0283 of a run's 0.1167 go ahead, too little
        foreach (pace; paces)
        {
            if (pace.back)
                continue;
            auto body_ = Body(Vec3(-0.4f, -20, 0), 0);
            body_.direction = normalized(Vec3(1, slant, 0));
            foreach (_; 0 .. cast(int)(1.5f * sqrt(1 + slant * slant) * 60 / pace.speed))
                stepBody(map, rules, body_, limitsOf(pace));
            assert(abs(body_.position.z - (slant < 2 ? 0.8f : 0)) < 0.001f, text(slant, pace, body_.position));
        }
}

unittest // Along a wall at 45 degrees one goes on at 0.7071 of the pace, on level ground and up a slope of 1 in 4: looking further ahead moves nobody further
{
    const rules = new Rules(baseline()).movement;
    MapTables level;
    level.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1)), MapSolidDef(2, SolidKind.box, Vec3(1, 0, 0), Vec3(2, 60, 8))];
    MapTables slope = level;
    slope.solids = level.solids ~ MapSolidDef(3, SolidKind.ramp, Vec3(-5, 0, 0), Vec3(20, 10, 5), 90);
    foreach (places; [level, slope])
        foreach (pace; paces)
        {
            const map = buildCollision(places);
            auto body_ = Body(Vec3(-0.4f, -11, 0), pace.back ? -3 * PI / 4 : PI / 4);
            body_.direction = normalized(Vec3(1, 1, 0));
            const steps = cast(int)(6 * 60 / pace.speed);
            foreach (_; 0 .. steps)
                stepBody(map, rules, body_, limitsOf(pace));
            const wanted = -11 + steps * pace.speed / 60 / sqrt(2.0f);
            assert(abs(body_.position.y - wanted) < 0.01f && abs(body_.position.x + 1 / 3f) < 0.001f, text(places.solids.length, pace, body_.position, wanted));
        }
}

unittest // A wall, a steep bank and a low roof stop whoever is slowed as they stop a run
{
    const rules = new Rules(baseline()).movement;
    MapTables roofed;
    roofed.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1)), MapSolidDef(2, SolidKind.box, Vec3(5, 0, 0), Vec3(10, 60, 0.5f)),
        MapSolidDef(3, SolidKind.box, Vec3(5, 0, 2.4f), Vec3(10, 60, 1))];     // 1.9 yards between, and a body is 2.03 high
    MapTables bank;
    bank.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1)), MapSolidDef(2, SolidKind.ramp, Vec3(1, 0, 0), Vec3(2, 60, 3))];    // 56 degrees
    foreach (places; [roofed, bank])
        foreach (pace; paces)
        {
            auto body_ = Body(Vec3(-1, 0, 0), pace.back ? PI : 0);
            body_.direction = Vec3(1, 0, 0);
            const map = buildCollision(places);
            foreach (_; 0 .. cast(int)(3 * 60 / pace.speed))
                stepBody(map, rules, body_, limitsOf(pace));
            assert(body_.position.z < 0.1f && body_.position.x < 0, text(places.solids.length, pace, body_.position));
        }
}
