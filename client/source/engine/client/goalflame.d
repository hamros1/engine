/// The blue flame over what one has to go to, in the blue of the lanterns, and the arrow to it while it is outside the picture. All ours.
module engine.client.goalflame;

import engine.client.ink : stroke, triangle;
import engine.client.pointers : drawGoalArrow;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : GoalMark;
import std.algorithm : clamp, max, min;
import std.math : abs, cos, PI, pow, sin, sqrt;

/// Those of the thing way_lantern, from its edge to its light.
package enum Vec4[3] lanternBlues = [Vec4(0.08f, 0.12f, 0.30f, 1), Vec4(0.30f, 0.74f, 0.95f, 1), Vec4(0.74f, 0.96f, 1, 1)];

package struct GoalFlame
{
    private enum float flares = 1.2f;       // seconds

    private GoalMark mark;
    private uint stuck;
    private float clock = 0, flared = flares;
    Vec4 place = Vec4(0, 0, 0, 0);          /// where it stood in the last picture, in pixels, or nothing while it is outside

    /// Stuck is another number each time that the player gets no further: then it flares up once.
    void show(const GoalMark mark, uint stuck, float seconds)
    {
        clock += seconds;
        flared += seconds;
        if (stuck != this.stuck && mark.there)
            flared = 0;
        this.stuck = stuck;
        this.mark = mark;
    }

    /// 0 at rest, 1 at the height of flaring up.
    float flare() const { return flared < flares ? sin(PI * sqrt(flared / flares)) : 0; }

    /// NameOf gives the point over the head of somebody, or over a thing, and wordsOf where the upper edge of what stands
    /// there already is, their name or their words, in pixels, or infinity.
    void draw(ref FlatVertex[] paint, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf, scope float delegate(uint unit) wordsOf)
    {
        place = Vec4(0, 0, 0, 0);
        if (!mark.there)
            return;
        const at = mark.unit ? nameOf(mark.unit) + Vec3(0, 0, 0.1f) : mark.at, seen = projection * Vec4(at.x, at.y, at.z, 1);
        if (!isInside(seen))
            return drawGoalArrow(paint, seen, window, 1 + 0.6f * flare, mark.yards, lanternBlues);
        const near = clamp(11 / seen.w, 0.6f, 1.1f), high = window.y * 0.055f * max(near, 0.9f) * (1 + 0.9f * flare);
        auto foot = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y);
        if (mark.unit)
            foot.y = min(foot.y, wordsOf(mark.unit) - window.y * 0.008f);
        foot.y = max(foot.y, high * 1.2f);
        place = Vec4(foot.x - high / 2, foot.y - high, foot.x + high / 2, foot.y);
        flame(paint, foot, high, clock, flare);
    }

    private static bool isInside(Vec4 seen)
    {
        return seen.w > 0.2f && abs(seen.x) < seen.w && abs(seen.y) < seen.w;
    }
}

/// Foot is its lowest point, and it is so high and half as wide. Its tip never stands still.
private void flame(ref FlatVertex[] paint, Vec2 foot, float high, float clock, float flare)
{
    if (flare > 0.05f)                      // rays around it while it flares up
        foreach (i; 0 .. 9)
        {
            const turn = (i + 0.5f) / 9 * 2 * float(PI), way = Vec2(cos(turn), sin(turn)), middle = foot - Vec2(0, high * 0.4f);
            stroke(paint, middle + way * (high * 0.62f), middle + way * (high * (0.62f + 0.45f * flare)), high * 0.07f, lanternBlues[2]);
        }
    void tongue(Vec2 foot, float high, float wide, float lean, float turns, Vec4 colour)
    {
        enum pieces = 10;
        Vec2[2] last = [foot, foot];
        foreach (i; 1 .. pieces + 1)
        {
            const up = i / float(pieces), half = wide * 1.45f * sqrt(up) * pow(1 - up, 0.85f) / 2;
            const middle = foot + Vec2((lean * up * up + 0.10f * up * up * sin(clock * 7 + turns + up * 3)) * high, -up * high);
            const Vec2[2] now = [middle - Vec2(half, 0), middle + Vec2(half, 0)];
            triangle(paint, last[0], last[1], now[0], colour);
            triangle(paint, now[0], last[1], now[1], colour);
            last = now;
        }
    }
    foreach (i, colour; lanternBlues)
    {
        const share = [1.0f, 0.84f, 0.46f][i], down = Vec2(0, -high * [0.0f, 0.045f, 0.09f][i]);
        if (i < 2)
            foreach (side; [-1, 1])
                tongue(foot + down + Vec2(side * high * 0.13f, -high * 0.03f), high * share * (0.58f + 0.06f * sin(clock * 5 + side)), high * share * 0.36f, side * 0.24f, side * 2.0f, colour);
        tongue(foot + down, high * share, high * share * 0.62f, 0, 0, colour);
    }
}

unittest // In the picture it stands on the place, 0.055 * 900 * 0.9 = 44.6 pixels high at 20 yards; behind one there is only the arrow. It flares up once for 1.2 s
{
    import engine.scene.frame : Camera;

    const projection = Camera(Vec3(0, 0, 0)).projection(16 / 9.0f);
    GoalFlame one;
    FlatVertex[] drawn(GoalMark mark, uint stuck, float seconds)
    {
        FlatVertex[] paint;
        one.show(mark, stuck, seconds);
        one.draw(paint, projection, Vec2(1600, 900), unit => Vec3(10, 0, -0.1f), unit => 300);
        return paint;
    }
    static float height(const FlatVertex[] all)
    {
        float low = float.infinity, high = 0;
        foreach (ref corner; all)
            low = min(low, corner.place.y), high = max(high, corner.place.y);
        return high - low;
    }
    const ahead = GoalMark(true, 0, Vec3(20, 0, 0), 20), behind = GoalMark(true, 0, Vec3(-20, 0, 0), 20);
    assert(!drawn(GoalMark.init, 0, 1).length);
    const flames = drawn(ahead, 0, 1);
    assert(abs(height(flames) - 44.55f) < 0.2f);
    foreach (ref corner; flames)
        assert(abs(corner.place.x - 800) < 20 && corner.place.y < 450.1f && corner.place.y > 405);
    drawn(ahead, 1, 0.1f);
    assert(height(drawn(ahead, 1, 0.3f)) > 80);             // 0.3 of 1.2 s: sin(pi / 2) = 1, so 1.9 times as high, and the rays
    drawn(ahead, 1, 1);
    assert(one.flare == 0);
    foreach (ref corner; drawn(behind, 1, 1))
        assert(corner.place.y > 600);
    const said = drawn(GoalMark(true, 7, Vec3(-20, 0, 0), 20), 1, 1);      // over somebody it asks where their name is, and stands over their words
    assert(said.length == flames.length);
    foreach (ref corner; said)
        assert(corner.place.y <= 300 - 7.1f);
}
