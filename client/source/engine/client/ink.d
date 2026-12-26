/// The hand that draws the fight interface: slanted strips with rough edges, strokes, stars and brushed numbers, all as triangles. No picture
/// and no font is used. Every shape and number here is ours. Lengths are in pixels, and y grows downwards.
module engine.client.ink;

import engine.client.lettering;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : clamp, max, min;
import std.array : staticArray;
import std.math : abs, cos, floor, sin, sqrt;

enum Vec4 black = Vec4(0.03f, 0.02f, 0.05f, 1), paper = Vec4(0.95f, 0.91f, 0.84f, 1);

/// The same as long as nothing excites the hand, and else drawn anew so many times a second.
uint drawing(uint seed, float clock, bool excited) pure nothrow @nogc @safe
{
    enum perSecond = 10;
    return excited ? seed + cast(uint)(clock * perSecond) * 977 : seed;
}

Vec4 mixed(Vec4 a, Vec4 b, float share) pure nothrow @nogc @safe
{
    return a + (b - a) * share;
}

/// White over what is ready again or has just come, for so many seconds. Left is what remains of them. Ours
enum float flashes = 0.3f;
Vec4 flash(float left) pure nothrow @nogc @safe { return Vec4(1, 1, 1, 0.9f * left / flashes); }

/// How far the edges of frames and bars go sideways for each step up.
enum float leans = 0.18f;

/// A strip that leans: its top lies slant further to the right than its foot. Rough is how far its long edges wander.
struct Strip
{
    Vec4 box;
    float slant = 0, rough = 0;
    uint seed;

    float width() const pure nothrow @nogc @safe { return box.z - box.x; }
    float height() const pure nothrow @nogc @safe { return box.w - box.y; }

    /// Along the strip from its left end, and across it from 0 at the top to 1 at the foot. The edges depend on the place alone, so they
    /// stay where they are when the strip grows shorter.
    Vec2 at(float along, float across, float grow = 0) const pure nothrow @nogc @safe
    {
        float top = void, foot = void;
        edges(along, grow, top, foot);
        return Vec2(box.x + along + slant * (0.5f - across), top + (foot - top) * across);
    }

    /// How high its two long edges are there.
    private void edges(float along, float grow, ref float top, ref float foot) const pure nothrow @nogc @safe
    {
        const step = max(4.0f, height * 0.4f), cell = along / step, first = floor(cell);
        float wander(uint edge)
        {
            const k = seed + cast(uint)(cast(int) first + 64) * 2 + edge;
            return (chance(k) + (chance(k + 2) - chance(k)) * (cell - first)) * rough;
        }
        top = box.y - wander(0) - grow;
        foot = box.w + wander(1) + grow;
    }

    /// The part between two shares of its length and of its height. Grow makes it larger on every side.
    void draw(ref FlatVertex[] paint, Vec4 colour, float from = 0, float to = 1, float grow = 0, float high = 0, float low = 1) const
    {
        const begin = from * width - grow, end = to * width + grow, step = max(4.0f, height * 0.4f);
        if (end <= begin)
            return;
        float next(float here) { return min(end, (floor(here / step + 1e-3f) + 1) * step); }
        size_t many;
        for (float here = begin; here < end; here = next(here))
            many++;
        auto corners = more(paint, 6 * many);       // all at once: asking for the memory of each step took longer than drawing it
        float here = begin;
        Vec2[2][2] ends = void;             // of this step and of the one before, above and below
        void reach(size_t which)
        {
            float top = void, foot = void;
            edges(here, grow, top, foot);
            ends[which][0].x = box.x + here + slant * (0.5f - high);
            ends[which][0].y = top + (foot - top) * high;
            ends[which][1].x = box.x + here + slant * (0.5f - low);
            ends[which][1].y = top + (foot - top) * low;
        }
        reach(0);
        for (size_t now = 1; here < end; now = 1 - now)
        {
            here = next(here);
            reach(now);
            fill(corners[0 .. 6], ends[1 - now][0], ends[now][0], ends[1 - now][1], ends[now][1], colour);
            corners = corners[6 .. $];
        }
    }

    /// A part of a strip with smooth edges, from one colour at the top to another at the foot.
    void shade(ref FlatVertex[] paint, Vec4 top, Vec4 foot, float from, float to, float high = 0, float low = 1) const
    {
        if (to <= from)
            return;
        const a = at(from * width, high), b = at(to * width, high), c = at(from * width, low), d = at(to * width, low);
        auto corners = more(paint, 6);
        corners[0].set(a, top);
        corners[1].set(b, top);
        corners[2].set(c, foot);
        corners[3].set(c, foot);
        corners[4].set(b, top);
        corners[5].set(d, foot);
    }

    /// Torn teeth at a share of its length, to the right or, with a length below 0, to the left.
    void tear(ref FlatVertex[] paint, Vec4 colour, float share, float length_) const
    {
        enum teeth = 4;
        const x = share * width;
        foreach (i; 0 .. teeth)
        {
            const far = length_ * (0.35f + 0.65f * chance(seed + i * 7 + 301));
            triangle(paint, at(x, i / float(teeth)), at(x, (i + 1) / float(teeth)), at(x + far, (i + 0.5f) / teeth), colour);
        }
    }
}

/// So many more corners at the end, for whoever sets every one of them. Asking for them one by one took longer than setting them.
private FlatVertex[] more(ref FlatVertex[] paint, size_t count)
{
    paint.length += count;
    return paint[$ - count .. $];
}

void triangle()(ref FlatVertex[] paint, auto ref const Vec2 a, auto ref const Vec2 b, auto ref const Vec2 c, auto ref const Vec4 colour)
{
    auto corners = more(paint, 3);
    corners[0].set(a, colour);
    corners[1].set(b, colour);
    corners[2].set(c, colour);
}

private void put()(ref FlatVertex[] paint, auto ref const Vec2 a, auto ref const Vec2 b, auto ref const Vec2 c, auto ref const Vec2 d, auto ref const Vec4 colour)
{
    fill(more(paint, 6), a, b, c, d, colour);
}

private void fill()(FlatVertex[] corners, auto ref const Vec2 a, auto ref const Vec2 b, auto ref const Vec2 c, auto ref const Vec2 d, auto ref const Vec4 colour)
{
    corners[0].set(a, colour);
    corners[1].set(b, colour);
    corners[2].set(c, colour);
    corners[3].set(c, colour);
    corners[4].set(b, colour);
    corners[5].set(d, colour);
}

/// Three points on a band, the middle one the highest, on this line.
void crown(ref FlatVertex[] paint, Vec2 foot, float wide, Vec4 colour)
{
    const half = wide / 2;
    foreach (i; -1 .. 2)
        triangle(paint, foot + Vec2((i - 0.9f) * half * 0.75f, 0), foot + Vec2((i + 0.9f) * half * 0.75f, 0), foot + Vec2(i * half, -wide * (i ? 0.62f : 0.85f)), colour);
}

/// One stroke: thick where it is set down and sharp where it leaves.
void stroke(ref FlatVertex[] paint, Vec2 from, Vec2 to, float thick, Vec4 colour, float tip = 0.25f)
{
    const way = to - from, size = sqrt(way.x * way.x + way.y * way.y);
    if (size < 1e-3f)
        return;
    const side = Vec2(-way.y, way.x) * (thick / 2 / size);
    put(paint, from + side, to + side * tip, from - side, to - side * tip, colour);
}

/// A crack from the top of a strip to its foot, always broken in the same way.
void crack(ref FlatVertex[] paint, const Strip strip, float share, float thick, uint seed, Vec4 colour = black)
{
    enum bends = 4;
    Vec2 before = strip.at(share * strip.width, 0);
    foreach (i; 1 .. bends + 1)
    {
        const next = strip.at(share * strip.width + (chance(seed + i) - 0.5f) * strip.height * 0.9f, i / float(bends));
        stroke(paint, before, next, thick * (1.3f - 0.2f * i), colour, 0.7f);
        if (i == 2)
            stroke(paint, next, next + Vec2(chance(seed + 9) - 0.5f, 0.3f) * strip.height, thick * 0.7f, colour);
        before = next;
    }
}

/// A star with wild points. Reach is that of its longest points to the side and up. Only what lies below the line shows.
void star(ref FlatVertex[] paint, Vec2 centre, Vec2 reach, int points, uint seed, Vec4 colour, float below = -float.infinity)
{
    Vec2 rim(int i, bool point)
    {
        const turn = (i % points + (point ? 0.5f : 0) + 0.3f * chance(seed + i % points)) / points * 6.2831853f;
        const far = point ? 0.7f + 0.3f * chance(seed + i % points * 3 + 1) : 0.6f;
        return centre + Vec2(cos(turn) * reach.x, sin(turn) * reach.y) * far;
    }
    const whole = !(below > -float.infinity);
    auto corners = whole ? more(paint, 6 * max(points, 0)) : null;
    Vec2 c = rim(0, false);
    foreach (i; 0 .. points)
    {
        const a = c, b = rim(i, true);
        c = rim(i + 1, false);
        if (whole)
        {
            foreach (k, at; [centre, a, c, a, b, c].staticArray)
                corners[6 * i + k].set(at, colour);
            continue;
        }
        const Triangle[2] parts = [[centre, a, c], [a, b, c]];
        foreach (ref part; parts)
        {
            static Triangle[] kept;             // used again, as in write
            kept.length = 0;
            kept.assumeSafeAppend;
            clip(kept, part, Vec2(0, 1), below);
            foreach (ref one; kept)
                triangle(paint, one[0], one[1], one[2], colour);
        }
    }
}

/// Our own letters with a black edge. Side is -1 when the place is their left end, 0 for the middle and 1 for the right end.
void write(ref FlatVertex[] paint, const(char)[] what, Vec2 place, float height, int side, Vec4 colour, uint seed)
{
    float width = 0;
    foreach (dchar code; what)
        width += stepOf(code);
    foreach (weight; [0.11f, 0.0f])
    {
        float pen = -(side + 1) / 2.0f * width;
        foreach (i, dchar code; what)
        {
            static Triangle[] shape;
            shape.length = 0;
            shape.assumeSafeAppend;
            brush(shape, letterOf(code), weight, 1, 0.012f, seed + cast(uint) i * 131);
            foreach (ref one; shape)
            {
                foreach (ref corner; one)
                    corner = place + Vec2(pen + 0.1f + corner.x - (corner.y - 0.5f) * 0.2f, corner.y - 0.5f) * height;
                triangle(paint, one[0], one[1], one[2], weight ? black : colour);
            }
            pen += stepOf(code);
        }
    }
}

version (unittest) private float area(const FlatVertex[] all)
{
    float sum = 0;
    for (size_t i = 0; i < all.length; i += 3)
    {
        const a = all[i].place, b = all[i + 1].place, c = all[i + 2].place;
        sum += abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2;
    }
    return sum;
}

unittest // 200 by 20 covers 4000 however far it leans, a quarter of it 1000, and one more on every side 202 by 22
{
    foreach (slant; [0, 12])
    {
        const strip = Strip(Vec4(100, 50, 300, 70), slant);
        FlatVertex[] whole, part, large;
        strip.draw(whole, black);
        strip.draw(part, black, 0.5f, 0.75f);
        strip.draw(large, black, 0, 1, 1);
        assert(abs(area(whole) - 4000) < 0.5f && abs(area(part) - 1000) < 0.5f && abs(area(large) - 4444) < 0.5f);
    }
}

unittest // a rough edge stays where it is when the strip grows shorter, and never eats into it
{
    const strip = Strip(Vec4(0, 0, 200, 20), 0, 3, 7);
    foreach (x; 0 .. 200)
    {
        const top = strip.at(x, 0), foot = strip.at(x, 1);
        assert(top.y <= 0 && top.y >= -3 && foot.y >= 20 && foot.y <= 23);
    }
    FlatVertex[] whole, half;
    strip.draw(whole, black);
    strip.draw(half, black, 0, 0.4f);
    assert(half[0 .. 30] == whole[0 .. 30]);
}

unittest // of a star that is cut at its middle nothing is left above
{
    FlatVertex[] all, low;
    star(all, Vec2(50, 50), Vec2(20, 20), 9, 3, black);
    star(low, Vec2(50, 50), Vec2(20, 20), 9, 3, black, 50);
    assert(low.length && area(low) < area(all));
    foreach (ref corner; low)
        assert(corner.place.y > 50 - 1e-3f);
    foreach (ref corner; all)
        assert(abs(corner.place.x - 50) <= 20.01f && abs(corner.place.y - 50) <= 20.01f);
}
