/// A red arrow on a wide ring around the middle of the view for every enemy who is not in the picture, larger for the target. It knows what the plates
/// know: whoever hides in stealth has none, and a wall hides nobody. Where no match is played only the target is pointed at. The boss, who has a bar instead of a plate, is pointed at too. The shape and every
/// number are ours.
module engine.client.pointers;

import engine.client.ink : black, paper, triangle;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : ScreenView;
import std.algorithm : max;
import std.math : abs, sqrt;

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
        // Whoever is behind the camera is below the middle, however high they stand.
        auto way = Vec2(seen.x * window.x, seen.w > 0 ? -seen.y * window.y : max(abs(seen.w) * window.y, 1));
        way = way * (1 / max(1e-3f, sqrt(way.x * way.x + way.y * way.y)));
        const middle = Vec2(window.x * (0.5f + 0.30f * way.x), window.y * (0.47f + 0.30f * way.y));
        const size = window.y * (pointer.isTarget ? 0.040f : 0.028f), across = Vec2(-way.y, way.x);
        foreach (layer; 0 .. 3)
        {
            const s = size * [1.6f, 1.28f, 1][layer], tip = middle + way * s, back = middle - way * (s * 0.35f);
            foreach (side; [-1, 1])
                triangle(paint, tip, back, middle - way * (s * 0.8f) + across * (s * 0.85f * side), [black, paper, Vec4(0.93f, 0.07f, 0.10f, 1)][layer]);
        }
    }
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
