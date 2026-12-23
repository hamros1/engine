/// Where somebody who runs will be, for an attack that aims ahead of them. Ours.
module engine.game.leading;

import engine.core.math : dot, length, Vec3;
import engine.core.time : Ticks, ticksPerSecond;
import engine.game.unit : Body;
import std.algorithm : clamp, max;
import std.math : cos, PI, sin;

/// If they keep the way they have now around this middle: as fast round it, and as fast to it or from it. Whoever stands stays.
Vec3 aheadOf(Vec3 middle, const ref Body body_, Ticks time) @safe
{
    enum float least = 1;           // yards. So near the middle there is no way round it
    const way = Vec3(body_.position.x - middle.x, body_.position.y - middle.y, 0);
    const far = length(way);
    if (far < least)
        return body_.position;
    const outwards = way / far, across = Vec3(-outwards.y, outwards.x, 0);
    const seconds = time.count / float(ticksPerSecond);
    const turned = clamp(dot(body_.velocity, across) * seconds / far, -float(PI), float(PI));
    const then = max(least, far + dot(body_.velocity, outwards) * seconds);
    return Vec3(middle.x, middle.y, body_.position.z) + (outwards * cos(turned) + across * sin(turned)) * then;
}

unittest // Once round in 5 s at 7 yards a second is 5.57 yards from the middle: a quarter in 1.25 s. Straight away it is a line, and whoever stands stays.
{
    import std.math : isClose;
    Body body_ = {position: Vec3(35 / (2 * float(PI)), 0, 2), velocity: Vec3(0, 7, 0)};
    const quarter = aheadOf(Vec3(0, 0, 0), body_, Ticks(75));
    assert(isClose(quarter.x, 0, 1e-3, 1e-3) && isClose(quarter.y, 5.570, 1e-3) && quarter.z == 2);
    body_.velocity = Vec3(7, 0, 0);
    assert(isClose(aheadOf(Vec3(0, 0, 0), body_, Ticks(60)).x, 12.570, 1e-3));
    body_.velocity = Vec3(0, 0, 0);
    assert(length(aheadOf(Vec3(0, 0, 0), body_, Ticks(60)) - body_.position) < 1e-4);
}
