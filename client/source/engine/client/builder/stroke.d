/// The ink that one pulls over the ground, as places one after the other, and how it is drawn. All ours.
module engine.client.builder.stroke;

import engine.client.builder.fitting : grid, rounded, turnStep;
import engine.client.builder.line : flat;
import engine.core.math : Vec2, Vec3, Vec4;
import engine.scene.effects : drawnSolid, EffectVertex, Triangles;
import std.algorithm : clamp, max, min;
import std.math : abs, atan2, cos, PI, sin, tan;

struct Stroke
{
    private enum float apart = 0.25f;       // yards between two places of a free stroke
    private enum float settles = 2;         // yards after which the first way no longer turns with the hand
    private enum float leaves = 0.75f;      // so far beside its way the hand means another one
    private enum float looks = 0.7f;        // the hand's own way is that of its last yards, less than it is beside

    private Vec3[] places;                  /// that no longer change
    private Vec3 end = Vec3(0, 0, 0);
    private bool isStraight;                /// it turns only in steps of 15 degrees
    private float heading = 0, longest = 0;
    private Vec3[] lately;

    bool opCast(T : bool)() const { return places.length > 0; }

    void begin(Vec3 at, bool straight)
    {
        if (straight)
            at = Vec3(rounded(at.x, grid), rounded(at.y, grid), at.z);
        this = Stroke([at], at, straight, 0, 0, [at]);
    }

    /// True when it is another stroke now.
    bool go(Vec3 at)
    {
        const was = end;
        const count = places.length;
        if (isStraight)
            turnTo(at);
        else
            runTo(at);
        return places.length != count || flat(end - was) > 0.01f;
    }

    /// From its beginning to the hand.
    const(Vec3)[] path() const { return flat(end - places[$ - 1]) > 0.01f ? places ~ end : places; }

    private void runTo(Vec3 at)
    {
        end = at;
        if (flat(at - places[$ - 1]) < apart)
            return;
        places ~= at;
        if (places.length > 3)              // a hand trembles
            places[$ - 2] = (places[$ - 3] + places[$ - 2] * 2 + at) * 0.25f;
    }

    private void turnTo(Vec3 at)
    {
        lately ~= at;
        while (lately.length > 2 && flat(at - lately[1]) > looks)
            lately = lately[1 .. $];
        const from = places[$ - 1], way = at - from;
        if (longest < settles)
            heading = rounded(atan2(way.y, way.x), turnStep);
        const ahead = Vec3(cos(heading), sin(heading), 0);
        const far = way.x * ahead.x + way.y * ahead.y, beside = ahead.x * way.y - ahead.y * way.x;
        if (longest < settles || abs(beside) <= leaves)
        {
            longest = max(longest, far);
            end = from + ahead * max(far, 0);
            end.z = at.z;
            return;
        }
        // It has turned: by as much as the hand's way says, at least one step, and there where the new way leads to the hand
        const own = at - lately[0], side = beside > 0 ? 1 : -1;
        float turn = rounded(atan2(own.y, own.x) - heading, turnStep) * side;
        while (turn > PI)
            turn -= 2 * PI;
        while (turn < -PI)
            turn += 2 * PI;
        turn = clamp(turn, turnStep, PI - turnStep);
        const at_ = clamp(far - abs(beside) / tan(turn), 0, max(longest, far));
        auto corner = from + ahead * at_;
        corner.z = at.z;
        places ~= corner;
        heading += turn * side;
        const next = Vec3(cos(heading), sin(heading), 0), rest = at - corner;
        longest = max(settles, rest.x * next.x + rest.y * next.y);
        end = corner + next * max(0, rest.x * next.x + rest.y * next.y);
        end.z = at.z;
    }
}

/// A brush of ink on the floor through these places. Share: how much of its width is left. It is thin where the hand began and wet where it is now.
void drawInk(ref Triangles to, const Vec3[] places, float share)
{
    enum float wide = 0.34f, over = 0.04f, begins = 1.2f;       // yards
    if (places.length < 2 || share <= 0)
        return;
    const black = Vec4(0.02f, 0.015f, 0.03f, drawnSolid);
    float far = 0;
    Vec3 left, right;
    foreach (i, at; places)
    {
        const way = places[min(i + 1, $ - 1)] - places[i ? i - 1 : 0], size = max(1e-4f, flat(way));
        if (i)
            far += flat(at - places[i - 1]);
        const rough = 0.86f + 0.14f * sin(far * 2.3f) * sin(far * 0.71f + 1);
        const half = wide / 2 * share * rough * min(1, 0.25f + far / begins);
        const side = Vec3(-way.y, way.x, 0) * (half / size), up = Vec3(0, 0, over);
        const a = at + side + up, b = at - side + up;
        if (i)
            foreach (corner; [left, right, b, left, b, a])
                to ~= EffectVertex(corner, black);
        left = a;
        right = b;
    }
}

/// A ring on the floor there.
void drawRing(ref Triangles to, Vec3 middle, float radius, Vec4 colour)
{
    enum pieces = 48;
    enum float wide = 0.1f, over = 0.06f;
    foreach (i; 0 .. pieces)
    {
        const a = 2 * PI * i / pieces, b = 2 * PI * (i + 1) / pieces;
        Vec3 at(float angle, float far) { return middle + Vec3(cos(angle) * far, sin(angle) * far, over); }
        foreach (corner; [at(a, radius), at(a, radius - wide), at(b, radius - wide), at(a, radius), at(b, radius - wide), at(b, radius)])
            to ~= EffectVertex(corner, Vec4(colour.x, colour.y, colour.z, drawnSolid));
    }
}

version (unittest)
{
    import engine.core.math : length;
    import std.conv : text;

    private Stroke drawn(bool straight, const Vec3[] by)
    {
        Stroke one;
        one.begin(by[0], straight);
        foreach (i; 1 .. by.length)
        {
            const steps = 1 + cast(int)(flat(by[i] - by[i - 1]) / 0.1f);
            foreach (step; 1 .. steps + 1)
                one.go(by[i - 1] + (by[i] - by[i - 1]) * (step / float(steps)));
        }
        return one;
    }
}

unittest // On the grid a hand that goes 12 yards along x, trembling by 0.3, draws one straight line from 0, 0
{
    auto one = drawn(true, [Vec3(0.1f, -0.1f, 0), Vec3(4, 0.3f, 0), Vec3(8, -0.3f, 0), Vec3(12, 0.1f, 0)]);
    assert(one.path.length == 2 && one.path[0] == Vec3(0, 0, 0) && length(one.path[1] - Vec3(12, 0, 0)) < 0.01f, text(one.path));
}

unittest // Ten along x, then ten along y: one right angle at 10, 0, half a yard of the hand's trembling aside. Then 15 degrees more
{
    auto one = drawn(true, [Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(10, 10, 0)]);
    assert(one.path.length == 3 && length(one.path[1] - Vec3(10, 0, 0)) < 0.3f && length(one.path[2] - Vec3(10, 10, 0)) < 0.3f, text(one.path));
    one = drawn(true, [Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(10 + 10 * cos(turnStep), 10 * sin(turnStep), 0)]);
    assert(one.path.length == 3 && length(one.path[1] - Vec3(10, 0, 0)) < 0.6f && flat(one.path[2] - Vec3(19.66f, 2.59f, 0)) < 0.2f, text(one.path));
}

unittest // Off the grid it goes where the hand goes
{
    auto one = drawn(false, [Vec3(0.1f, 0.07f, 0), Vec3(3, 1, 0), Vec3(4, 5, 0)]);
    assert(one.path[0] == Vec3(0.1f, 0.07f, 0) && one.path[$ - 1] == Vec3(4, 5, 0) && one.path.length > 25);
}
