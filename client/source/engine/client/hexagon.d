/// Where a point in a hexagon stands: at one corner, or leaning to a neighbour of it. The first corner is at the top, and the others follow as on a clock.
/// Lengths are shares of the way from the middle to a corner, and y grows downwards. Ours.
module engine.client.hexagon;

import engine.core.math : Vec2;
public import engine.uimodel.natures : corners, Stand;
import std.math : atan2, cos, floor, PI, round, sin, sqrt;

@safe pure nothrow @nogc:

Vec2 cornerAt(int number)
{
    const turn = (number - 1.5f) * PI / 3;
    return Vec2(cos(turn), sin(turn));
}

/// Near the middle one stands nowhere. The rest of the round is divided into 18 equal parts: six corners, and one on either side of each.
Stand standAt(Vec2 point)
{
    enum float still = 0.3f;        // ours
    if (sqrt(point.x * point.x + point.y * point.y) < still)
        return Stand.init;
    const along = atan2(point.y, point.x) / (PI / 3) + 1.5 + corners;
    const nearest = round(along), off = along - nearest;
    const whole = cast(int) nearest % corners;
    return Stand(whole, off > 1.0 / 6 ? (whole + 1) % corners : off < -1.0 / 6 ? (whole + corners - 1) % corners : -1);
}

/// Where the point is drawn: in its corner, or a third of the way along the edge.
Vec2 placeOf(Stand stand)
{
    if (stand.whole < 0)
        return Vec2(0, 0);
    const own = cornerAt(stand.whole);
    return stand.leaning < 0 ? own : own + (cornerAt(stand.leaning) - own) * (1 / 3.0f);
}

unittest // Every one of the 18 stands is found again where it is drawn, and the middle is none
{
    assert(standAt(Vec2(0, 0)) == Stand.init && standAt(placeOf(Stand.init)) == Stand.init && standAt(Vec2(0, -1)) == Stand(0));
    foreach (i; 0 .. corners)
        foreach (leaning; [-1, (i + 1) % corners, (i + 5) % corners])
            foreach (share; [0.5f, 1.0f, 1.4f])
                assert(standAt(placeOf(Stand(i, leaning)) * share) == Stand(i, leaning));
}
