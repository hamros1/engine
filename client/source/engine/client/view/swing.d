/// Which part of a swing is the strike. An arm reaches back first and comes back afterwards, and only what lies between leaves light behind it. The sense in which
/// the blade turns tells them apart, for between two pictures it can turn so far that its places alone say nothing. Every number here is ours.
module engine.client.view.swing;

import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import std.math : atan2, ceil, PI, sin;

/// A blade at one moment: the hand, whereto it points, how long it is, and when.
struct Held
{
    Vec3 hand, way;
    float reach = 0, age = 0;

    Vec3 tip() const pure nothrow @nogc @safe
    {
        return hand + way * reach;
    }
}

/// Between two moments, along the arc and at an even speed.
Held between(const ref Held a, const ref Held b, float t) pure nothrow @nogc @safe
{
    const angle = angleOf(a.way, b.way), whole = sin(angle);
    Held at = {hand: lerp(a.hand, b.hand, t), way: b.way, reach: a.reach + (b.reach - a.reach) * t, age: a.age + (b.age - a.age) * t};
    if (whole > 1e-3f)
        at.way = normalized(a.way * (sin((1 - t) * angle) / whole) + b.way * (sin(t * angle) / whole), b.way);
    return at;
}

private float angleOf(const Vec3 a, const Vec3 b) pure nothrow @nogc @safe
{
    return atan2(length(cross(a, b)), dot(a, b));
}

/// What is known of a swing so far.
struct Sweep
{
    private Held last;
    private Vec3 turn;
    private float fastest = 0;
    private bool isBack;            /// the arm goes the other way, but slowly

    /// The next moment. How many places it adds, none more than 12 degrees from the one before it; between() gives them, out of from. A turn the other way that
    /// is at least half as fast as the last sweep was is a new sweep, which begins at from. A slower one is only the arm that comes back, and adds nothing.
    uint follow(const Held now, out Held from, out bool isNew) pure nothrow @nogc @safe
    {
        enum float least = 0.5f * PI / 180, most = 12 * PI / 180;
        from = last;
        if (!last.reach)
        {
            from = last = now;
            isNew = true;
            return 0;
        }
        const angle = angleOf(last.way, now.way);
        if (now.age <= last.age || angle < least)
            return 0;
        const speed = angle / (now.age - last.age), way = cross(last.way, now.way);
        last = now;
        if (isBack || dot(way, turn) < 0)
        {
            isBack = speed < fastest / 2;
            if (isBack)
                return 0;
            isNew = true;
            fastest = 0;
        }
        turn = way;
        fastest = speed > fastest ? speed : fastest;
        return cast(uint) ceil(angle / most - 1e-3f);
    }
}

version (unittest)
{
    import std.math : cos, isClose;

    private Held held(float degrees, float age)
    {
        const angle = degrees * float(PI) / 180;
        return Held(Vec3(0, 0, 1), Vec3(cos(angle), sin(angle), 0), 2, age);
    }
}

unittest // Back by 30 degrees in 20 ms, 1.5 a millisecond. The strike comes at 6 and is new, 120 in ten places. Then the arm comes back at 1 and at 2, less than 3
{
    Sweep sweep;
    Held from;
    bool isNew;
    assert(sweep.follow(held(90, 0), from, isNew) == 0 && isNew);
    assert(sweep.follow(held(120, 20), from, isNew) == 3 && !isNew);
    assert(sweep.follow(held(0, 40), from, isNew) == 10 && isNew && from.age == 20);
    assert(sweep.follow(held(20, 60), from, isNew) == 0 && !isNew);
    assert(sweep.follow(held(60, 80), from, isNew) == 0 && !isNew);
    assert(sweep.follow(held(0, 100), from, isNew) == 5 && isNew && from.age == 80);
}

unittest // More than a right angle between two pictures is still one sense: from 0 over 120 to 240
{
    Sweep sweep;
    Held from;
    bool isNew;
    sweep.follow(held(0, 0), from, isNew);
    assert(sweep.follow(held(120, 16), from, isNew) == 10 && !isNew);
    assert(sweep.follow(held(240, 32), from, isNew) == 10 && !isNew);
}

unittest // Half of the way from 0 to 120 degrees points to 60, as long as before, and not through the hand
{
    const a = held(0, 10), b = held(120, 30), middle = between(a, b, 0.5f);
    assert(length(middle.way - Vec3(0.5f, 0.8660254f, 0)) < 1e-5 && middle.age == 20 && length(middle.tip - middle.hand).isClose(2, 1e-5));
}
