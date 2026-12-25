/// A red arrow on a wide ring around the middle of the view for every enemy who is not in the picture, larger for the target. It knows what the plates
/// know: whoever hides in stealth has none, and a wall hides nobody. Where no match is played only the target is pointed at. The boss, who has a bar instead of a plate, is pointed at too. The shape and every
/// number are ours.
module engine.client.pointers;

import engine.client.ink : black, paper, triangle, write;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : PointView, ScreenView;
import std.algorithm : max;
import std.conv : text;
import std.math : abs, ceil, sqrt;

package struct Pointer
{
    uint unit;
    bool isTarget;
}

package Pointer[] pointersOf(const ref ScreenView screen) @safe
{
    Pointer[] all;
    foreach (ref plate; screen.plates)
        if (plate.hostile && (screen.hasMatch || plate.isTarget))
            all ~= Pointer(plate.unit, plate.isTarget);
    if (screen.boss.there)
        all ~= Pointer(screen.boss.unit, screen.hasTarget && screen.target.unit == screen.boss.unit);
    return all;
}

/// NameOf gives the point over a unit's head where its name belongs. A yard below it is the body.
package void drawPointers(ref FlatVertex[] paint, const Pointer[] pointers, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf)
{
    foreach (ref pointer; pointers)
    {
        const at = nameOf(pointer.unit), seen = projection * Vec4(at.x, at.y, at.z - 1, 1);
        if (seen.w > 0.2f && abs(seen.x) < seen.w && abs(seen.y) < seen.w)
            continue;
        const way = wayTo(seen, window);
        arrow(paint, onRing(way, window), way, window.y * (pointer.isTarget ? 0.040f : 0.028f), [black, paper, Vec4(0.93f, 0.07f, 0.10f, 1)]);
    }
}

/// A white arrow to the place that is held: on the ring too while it is not in the picture. In the picture the light over it is seen over every wall.
package void drawWay(ref FlatVertex[] paint, const ref PointView point, const Mat4 projection, Vec2 window)
{
    if (!point.there)
        return;
    const seen = projection * Vec4(point.at.x, point.at.y, point.at.z + 3, 1), size = window.y * 0.028f;
    if (seen.w > 0.2f && abs(seen.x) < seen.w && abs(seen.y) < seen.w)
        return;
    const way = wayTo(seen, window);
    arrow(paint, onRing(way, window), way, size, [black, black, paper]);
}

/// The blue one to where the flame of a goal is, with the yards to it. Seen is the place as the camera sees it, and colours go from the edge inwards.
package void drawGoalArrow(ref FlatVertex[] paint, Vec4 seen, Vec2 window, float grown, float yards, const Vec4[3] colours)
{
    const way = wayTo(seen, window), middle = onRing(way, window), size = window.y * 0.030f * grown;
    arrow(paint, middle, way, size, [colours[0], colours[2], colours[1]]);
    write(paint, text(cast(int) ceil(yards), " yards"), middle - way * (window.y * (0.045f + 0.03f * abs(way.x))), window.y * 0.018f, 0, colours[2], 41);
}

/// Whoever is behind the camera is below the middle, however high they stand.
private Vec2 wayTo(Vec4 seen, Vec2 window)
{
    const way = Vec2(seen.x * window.x, seen.w > 0 ? -seen.y * window.y : max(abs(seen.w) * window.y, 1));
    return way * (1 / max(1e-3f, sqrt(way.x * way.x + way.y * way.y)));
}

private Vec2 onRing(Vec2 way, Vec2 window)
{
    return Vec2(window.x * (0.5f + 0.30f * way.x), window.y * (0.47f + 0.30f * way.y));
}

private void arrow(ref FlatVertex[] paint, Vec2 middle, Vec2 way, float size, const Vec4[3] colours)
{
    const across = Vec2(-way.y, way.x);
    foreach (layer, colour; colours)
    {
        const s = size * [1.6f, 1.28f, 1][layer], tip = middle + way * s, back = middle - way * (s * 0.35f);
        foreach (side; [-1, 1])
            triangle(paint, tip, back, middle - way * (s * 0.8f) + across * (s * 0.85f * side), colour);
    }
}

unittest // the place behind one is pointed at on the ring, the one ahead is not, and without a place nothing
{
    import engine.scene.frame : Camera;

    const projection = Camera(Vec3(0, 0, 3)).projection(16 / 9.0f);
    FlatVertex[] drawn(PointView point)
    {
        FlatVertex[] paint;
        drawWay(paint, point, projection, Vec2(1600, 900));
        return paint;
    }
    assert(!drawn(PointView.init).length);
    PointView ahead = {there: true, at: Vec3(20, 0, 0)}, behind = {there: true, at: Vec3(-20, 0, 0)};
    assert(!drawn(ahead).length && drawn(behind).length == 18 && drawn(behind)[0].place.y > 600);
}

unittest // nobody in the picture is pointed at; behind is down, to the left is left, and the target's arrow is the larger
{
    import engine.scene.frame : Camera;

    const projection = Camera(Vec3(0, 0, 0)).projection(16 / 9.0f);
    FlatVertex[] arrow(Vec3 body_, bool isTarget = false)
    {
        FlatVertex[] paint;
        drawPointers(paint, [Pointer(2, isTarget)], projection, Vec2(1600, 900), unit => body_ + Vec3(0, 0, 1));
        return paint;
    }
    assert(!arrow(Vec3(10, 0, 0)).length);
    // The first corner is the tip: 0.028 * 1.6 of the height beyond the middle of the arrow. Left is +y.
    const behind = arrow(Vec3(-10, 0, 0)), left = arrow(Vec3(1, 10, 0)), right = arrow(Vec3(1, -10, 0)), large = arrow(Vec3(-10, 0, 0), true);
    assert(behind.length == 18 && abs(behind[0].place.x - 800) < 1 && abs(behind[0].place.y - (0.77f + 0.0448f) * 900) < 1);
    assert(abs(left[0].place.x - (0.2f * 1600 - 0.0448f * 900)) < 1 && abs(right[0].place.x - (0.8f * 1600 + 0.0448f * 900)) < 1);
    assert(abs(large[0].place.y - (0.77f + 0.064f) * 900) < 1);
}

unittest // enemies with a plate and the boss, but no friend
{
    import engine.uimodel.views : PlateView;

    ScreenView screen;
    PlateView friend = {unit: 2}, enemy = {unit: 3, hostile: true, isTarget: true};
    PlateView other = {unit: 5, hostile: true};
    screen.plates = [friend, enemy, other];
    assert(pointersOf(screen) == [Pointer(3, true)]);          // no match
    screen.plates = [friend, enemy];
    screen.hasMatch = true;
    assert(pointersOf(screen) == [Pointer(3, true)]);
    screen.boss.there = true;
    screen.boss.unit = 4;
    assert(pointersOf(screen) == [Pointer(3, true), Pointer(4, false)]);
}
