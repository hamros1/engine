/// Flames, smoke, rings, strokes and the stars of a hit as they are drawn by hand: flat colours, hard edges, uneven lines, and pieces that become small instead of pale.
/// Each is a pure function of its number and its age, like the rest of matter.d, and every shape and factor here is ours.
module engine.client.view.drawn;

import engine.client.view.matter : chance, Matter;
import engine.core.math : cross, length, lerp, normalized, Vec2, Vec3, Vec4;
import engine.scene.effects : drawnSolid, EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min, sort;
import std.math : cos, floor, PI, sin, sqrt;

private enum up = Vec3(0, 0, 1);

/// The cosine and the sine of each of so many steps round a circle, from the first to the first again. Discs, clouds and rings ask for them thousands of times
/// in every picture.
package ref const(Vec2[sides + 1]) stepsRound(size_t sides)()
{
    static Vec2[sides + 1] steps;
    static bool known;
    if (!known)
        foreach (i, ref step; steps)
        {
            const angle = 2 * float(PI) * i / sides;
            step = Vec2(cos(angle), sin(angle));
        }
    known = true;
    return steps;
}

/// In exactly this colour, and nothing shines through.
package EffectVertex solid(Vec3 at, Vec3 colour) pure nothrow @nogc @safe
{
    return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, drawnSolid));
}

package void triangle()(ref Matter m, auto ref const Vec3 a, auto ref const Vec3 b, auto ref const Vec3 c, auto ref const Vec3 colour)
{
    triangle(m.loose, a, b, c, colour);
}

package void triangle(ref Triangles to, const ref Vec3 a, const ref Vec3 b, const ref Vec3 c, const ref Vec3 colour, float thick = drawnSolid)
{
    auto corners = to.more(3);
    corners[0].set(a, colour, thick);
    corners[1].set(b, colour, thick);
    corners[2].set(c, colour, thick);
}

/// What is not a number of its own already is best made one first: then nothing is copied.
package void band()(ref Triangles to, auto ref const Vec3 a, auto ref const Vec3 b, auto ref const Vec3 c, auto ref const Vec3 d, auto ref const Vec3 colour)
{
    strip(to, a, b, c, d, colour, drawnSolid);
}

package void strip(ref Triangles to, const ref Vec3 a, const ref Vec3 b, const ref Vec3 c, const ref Vec3 d, const ref Vec3 colour, float thick)
{
    auto corners = to.more(6);
    corners[0].set(a, colour, thick);
    corners[1].set(b, colour, thick);
    corners[2].set(c, colour, thick);
    corners[3].set(c, colour, thick);
    corners[4].set(b, colour, thick);
    corners[5].set(d, colour, thick);
}

/// How much of its width something keeps. Nothing is thicker on the screen than it would be at 6 yards, and at the camera itself there is
/// nothing: what happens to oneself must not hide the fight.
package float apart(const ref Camera camera, const Vec3 at) pure nothrow @nogc
{
    float squared = 0;                      // one step after the other, as in dot
    static foreach (i; 0 .. 3)
        squared += (at.tupleof[i] - camera.position.tupleof[i]) * (at.tupleof[i] - camera.position.tupleof[i]);
    const far = sqrt(squared);
    return min(1f, far / 6) * clamp(far - 0.5f, 0f, 1f);
}

/// A stroke through these places, turned towards the camera, as wide at each as it says there, in yards, and less near the camera.
package void ribbon(ref Triangles to, const ref Camera camera, const(Vec3)[] at, const(float)[] wide, float wider, Vec3 colour)
{
    ribbon(to, at, wide, sidesOf(camera, at), wider, colour);
}

/// The same with its sides, for whoever draws one stroke over another.
package void ribbon(ref Triangles to, const(Vec3)[] at, const(float)[] wide, const(Side)[] sides, float wider, Vec3 colour)
in (at.length == wide.length && at.length == sides.length)
{
    Vec3[2][2] rims = void;             // of this place and of the one before, left and right
    foreach (j, ref place; at)
    {
        const half = wide[j] * wider * sides[j].near / 2;
        static foreach (i; 0 .. 3)
        {
            rims[j % 2][0].tupleof[i] = place.tupleof[i] + sides[j].way.tupleof[i] * half;
            rims[j % 2][1].tupleof[i] = place.tupleof[i] - sides[j].way.tupleof[i] * half;
        }
        if (j)
            strip(to, rims[1 - j % 2][0], rims[1 - j % 2][1], rims[j % 2][0], rims[j % 2][1], colour, drawnSolid);
    }
}

/// In the colour of the edge, and over it so much narrower in that of the core.
package void ribbon(ref Triangles to, const ref Camera camera, const(Vec3)[] at, const(float)[] wide, Vec3 edge, float inner, Vec3 core)
{
    const sides = sidesOf(camera, at);
    ribbon(to, at, wide, sides, 1, edge);
    ribbon(to, at, wide, sides, inner, core);
}

/// Where a stroke has its left side at one of its places, and how much it keeps of its width there.
package struct Side
{
    Vec3 way;
    float near = 0;
}

/// Until it is asked again.
package const(Side)[] sidesOf(const ref Camera camera, const(Vec3)[] at)
{
    static Side[] sides;
    if (sides.length < at.length)
        sides.length = at.length;
    const across = camera.right;
    foreach (j, ref place; at)
    {
        const along = at[min(j + 1, $ - 1)] - at[j ? j - 1 : j];
        const way = normalized(cross(along, camera.position - place), across);
        static foreach (i; 0 .. 3)
            sides[j].way.tupleof[i] = way.tupleof[i];
        sides[j].near = apart(camera, place);
    }
    return sides[0 .. at.length];
}

/// The star of a hit: long and short points round a hole that opens until only the points are left. A large one is open from the start, so
/// that whoever stands in it is seen. Its share of its time goes from 0 to 1.
package void star(ref Triangles to, const ref Camera camera, Vec3 at, float diameter, float share, uint seed, Vec3 core, Vec3 edge)
{
    const points = 7 + cast(uint)(chance(seed, 60) * 4.99f), corners = 2 * points;
    const r = diameter / 2 * apart(camera, at) * (0.75f + 0.45f * sqrt(clamp(share * 2, 0f, 1f)));
    if (r <= 0.01f || share >= 1)
        return;
    const x = camera.right, y = camera.up, turn = 6.28f * chance(seed, 61);
    const hole = max(clamp((diameter - 2.5f) / 5, 0f, 0.7f), 1.4f * share);
    foreach (inner; 0 .. 2)
    {
        Vec3 near, far;
        foreach (i; 0 .. corners + 1)
        {
            const n = i % corners, a = turn + 2 * float(PI) * (n + 0.5f * (chance(seed + n, 62) - 0.5f)) / corners;
            const way = x * cos(a) + y * sin(a), low = r * 0.5f;
            const tip = n % 2 ? low : r * (0.8f + 0.6f * chance(seed + n, 63));
            const open = low * min(hole, 1f), from = n % 2 ? open : lerp(open, tip, share * share), to_ = inner ? lerp(from, tip, 0.72f * (1 - share)) : tip;
            const p = at + way * from, q = at + way * to_;
            if (i)
                band(to, near, far, p, q, inner ? core : edge);
            near = p;
            far = q;
        }
    }
}

/// A tongue of fire that curls over to one side, its heart inside it, and a scrap that has torn off over its tip. The side is -1 or 1, or 0 for any.
package void flame(ref Matter m, Vec3 at, float width, float height, uint seed, float clock, int side = 0)
{
    enum slices = 7;
    if (height <= 0.01f)
        return;
    const beat = floor(clock * 14) / 14 * 11 + seed * 2.1f;        // a new drawing fourteen times a second
    const near = apart(m.camera, at);
    if (near <= 0)
        return;
    const high = height * (0.65f + 0.25f * sin(beat) + 0.3f * chance(seed, 27));
    const across = m.camera.right, curl = (side ? side : chance(seed, 28) < 0.5f ? -1 : 1) * (0.7f + 0.3f * sin(beat * 0.6f));
    const bends = bendsOf!slices(seed, beat);
    Vec3 spine(float t, real bent) => at + up * (high * t) + across * (width * curl * bent);
    foreach (inner; 0 .. 2)
    {
        const tall = inner ? 0.55f : 1, tint = inner ? m.core : m.edge;
        Vec3[2][2] rims = void;             // of this slice and of the one before, left and right
        foreach (i; 0 .. slices + 1)
        {
            const t = float(i) / slices;
            const wide = width * near * (inner ? 0.34f : 0.7f) * (1 - t) * sqrt(0.04f + 2.8f * t);
            const middle = spine(t * tall, (*bends)[inner][i]);
            static foreach (n; 0 .. 3)
            {
                rims[i % 2][0].tupleof[n] = middle.tupleof[n] - across.tupleof[n] * wide;
                rims[i % 2][1].tupleof[n] = middle.tupleof[n] + across.tupleof[n] * wide;
            }
            if (i)
                strip(m.loose, rims[1 - i % 2][0], rims[1 - i % 2][1], rims[i % 2][0], rims[i % 2][1], tint, drawnSolid);
        }
    }
    const rise = beat / 5 - floor(beat / 5), scrap = width * 0.3f * near * (1 - rise);
    const over = spine(1, (*bends)[0][slices]) + up * (height * 0.45f * rise), long_ = up * (scrap * 2) + across * (scrap * curl);
    const l = over - across * scrap, r = over + across * scrap, above = over + long_, below = over - long_ * 0.6f;
    triangle(m.loose, l, r, above, m.edge);
    triangle(m.loose, l, r, below, m.edge);
}

/// How far the spine of a flame bends at each slice, of the whole flame and of its heart. The same drawing lasts for several pictures, and all who
/// burn have the same numbers, so the last ones are remembered.
private const(real[slices + 1][2])* bendsOf(size_t slices)(uint seed, float beat)
{
    static struct Known
    {
        real[slices + 1][2] bends;
        float beat;                     // at first no number, which is like no other
    }
    enum many = 64;                     // ours, as in brushOf
    static Known[many] all;
    auto one = &all[seed % many];
    if (one.beat != beat)
    {
        foreach (inner, ref those; one.bends)
            foreach (i, ref bent; those)
            {
                const float t = float(i) / slices * (inner ? 0.55f : 1);
                const real still = 1.1f * t * t - 0.35f * sin(PI * t);
                bent = still + 0.12f * sin(beat + 6 * t);
            }
        one.beat = beat;
    }
    return &one.bends;
}

/// A small round cloud. Its strength, from 0 to 1, is how large it is.
package struct Cloud
{
    Vec3 at, colour;
    float size;                         /// yards from its middle to where its bumps sit
    uint seed;
}

package void cloud(ref Matter m, Vec3 at, float diameter, Vec3 colour, float strength, uint seed)
{
    const size = 0.36f * diameter * clamp(strength, 0f, 1f) * apart(m.camera, at);
    if (size > 0.01f)
        m.clouds ~= Cloud(at, colour, size, seed);
}

/// The farthest first, each of bumps round a middle, dark below and light above.
package void drift(ref Triangles to, const ref Camera camera, const Cloud[] clouds)
{
    enum bumps = 5, sides = 10;
    const right = camera.right, high = camera.up;
    Vec3[sides + 1] round;
    foreach (i, step; stepsRound!sides)
        round[i] = right * step.x + high * step.y;
    const eye = camera.position;
    static struct Far { float yards; uint which; }
    auto order = new Far[clouds.length];
    foreach (i, ref place; order)
        place = Far(length(clouds[i].at - eye), cast(uint) i);
    order.sort!((a, b) => a.yards > b.yards);
    foreach (place; order)
    {
        const one = clouds[place.which];
        Vec3[bumps + 1] middles = void;
        float[bumps + 1] sizes = void;
        foreach (n; 0 .. bumps + 1)
        {
            const a = 6.28f * chance(one.seed, 49) + 2 * float(PI) * n / bumps;
            sizes[n] = one.size * (n < bumps ? 0.42f + 0.28f * chance(one.seed * bumps + n, 50) : 0.8f);
            middles[n] = one.at;
            if (n < bumps)
                middles[n] += (right * cos(a) + high * (0.75f * sin(a))) * (0.72f * one.size);
        }
        foreach (light; 0 .. 2)
            foreach (n; 0 .. bumps + 1)
            {
                const own = sizes[n];
                Vec3 middle = middles[n];
                if (light)
                    middle += (high * 0.2f - right * 0.12f) * own;
                const size = own * (light ? 0.8f : 1), tint = light ? one.colour : one.colour * 0.68f;
                Vec3 last = middle + round[0] * size;
                auto corners = to.more(3 * sides);
                foreach (i; 0 .. sides)
                {
                    Vec3 next = void;
                    static foreach (n_; 0 .. 3)
                        next.tupleof[n_] = middle.tupleof[n_] + round[i + 1].tupleof[n_] * size;
                    corners[3 * i].set(middle, tint, drawnSolid);
                    corners[3 * i + 1].set(last, tint, drawnSolid);
                    corners[3 * i + 2].set(next, tint, drawnSolid);
                    static foreach (n_; 0 .. 3)
                        last.tupleof[n_] = next.tupleof[n_];
                }
            }
    }
}

/// A ring round `centre` in the plane of x and y, as with a brush: thick here, thin there, and open where the brush was lifted.
package void ring(ref Triangles to, const ref Camera camera, Vec3 centre, Vec3 x, Vec3 y, float radius, float width, uint seed, Vec3 core, Vec3 edge)
{
    enum sides = 64;
    if (radius <= 0 || width <= 0.004f)
        return;
    Vec3[2][2][sides + 1] rims = void;  // of the edge and of what is inside it, inwards and outwards
    const steps = stepsRound!sides[], brush = brushOf!sides(seed);
    foreach (i; 0 .. sides + 1)
    {
        const step = &steps[i % sides];
        Vec3 way = void, place = void;
        static foreach (n; 0 .. 3)
        {
            way.tupleof[n] = x.tupleof[n] * step.x + y.tupleof[n] * step.y;
            place.tupleof[n] = centre.tupleof[n] + way.tupleof[n] * radius;
        }
        const half = width * brush[i % sides] * apart(camera, place) / 2, line = 0.3f * min(2 * half, 0.25f);
        foreach (inner; 0 .. 2)
            foreach (outwards; 0 .. 2)
            {
                const far = max(0f, radius + (outwards ? 1 : -1) * (half + (inner ? 0 : line)));
                static foreach (n; 0 .. 3)
                    rims[i][inner][outwards].tupleof[n] = centre.tupleof[n] + way.tupleof[n] * far;
            }
    }
    foreach (inner; 0 .. 2)
        foreach (i; 0 .. sides)
            if (rims[i][inner][0] != rims[i][inner][1] || rims[i + 1][inner][0] != rims[i + 1][inner][1])
                strip(to, rims[i][inner][0], rims[i][inner][1], rims[i + 1][inner][0], rims[i + 1][inner][1], inner ? core : edge, drawnSolid);
}

/// How thick the brush is all round a ring with this number, never below 0. A ring lasts for many pictures, so the last ones are remembered.
private const(float)[] brushOf(size_t sides)(uint seed)
{
    static struct Known
    {
        float[sides] thick;
        uint seed;
        bool isKnown;
    }
    enum many = 64;                     // ours. Two numbers in the same place only take turns
    static Known[many] all;
    auto one = &all[seed % many];
    if (!one.isKnown || one.seed != seed)
    {
        const slow = 6.28f * chance(seed, 51), quick = 6.28f * chance(seed, 52);
        foreach (i, ref thick; one.thick)
        {
            const a = 2 * float(PI) * i / sides;
            const brush = 0.5f + 0.35f * sin(2 * a + slow) + 0.25f * sin(5 * a + quick);
            thick = max(0f, brush);
        }
        one.seed = seed;
        one.isKnown = true;
    }
    return one.thick[];
}

/// Teeth that lean outwards all along a ring on the ground, the more of them the wider it is.
package void crown(ref Matter m, Vec3 ground, float radius, float height, uint seed)
{
    const teeth = cast(uint) clamp(radius * 9, 18f, 90f);
    if (height <= 0.02f)
        return;
    foreach (i; 0 .. teeth)
    {
        const a = 2 * float(PI) * (i + 0.7f * chance(i + seed, 53)) / teeth, wide = (0.4f + 0.9f * chance(i + seed, 54)) * float(PI) / teeth;
        Vec3 out_(float angle) => Vec3(cos(angle), sin(angle), 0);
        const foot = ground + out_(a) * radius, near = apart(m.camera, foot);
        const lean = 0.8f * (chance(i + seed, 56) - 0.5f) * wide, tall = height * near * (0.2f + chance(i + seed, 55) * chance(i + seed, 57));
        const tip = ground + out_(a + lean) * (radius + tall * 0.8f) + up * tall;
        const l = ground + out_(a - wide) * radius, r = ground + out_(a + wide) * radius;
        if (near <= 0)
            continue;
        triangle(m, l, r, tip, m.edge);
        triangle(m, lerp(l, foot, 0.4f), lerp(r, foot, 0.4f), lerp(foot, tip, 0.6f), m.core);
    }
}

unittest // a cloud is as large as it is strong, and everything is in exactly its colour
{
    Matter m = {camera: Camera(Vec3(-20, 0, 0))};
    cloud(m, Vec3.init, 2, Vec3(1, 0.5f, 0), 0, 1);
    assert(!m.clouds.length);
    cloud(m, Vec3.init, 2, Vec3(1, 0.5f, 0), 1, 1);
    Triangles all;
    drift(all, m.camera, m.clouds);
    assert(all.length == 2 * 6 * 10 * 3);
    foreach (one; all)
        assert(one.colour.w == drawnSolid && length(one.position) < 1.2f);
}

unittest // the star of a hit opens in the middle and is gone in the end
{
    const camera = Camera(Vec3(-20, 0, 0));
    Triangles early, late, over;
    star(early, camera, Vec3.init, 2, 0, 3, Vec3.init, Vec3.init);
    star(late, camera, Vec3.init, 2, 0.8f, 3, Vec3.init, Vec3.init);
    star(over, camera, Vec3.init, 2, 1, 3, Vec3.init, Vec3.init);
    float middle(const EffectVertex[] those)
    {
        float least = 100;
        foreach (one; those)
            least = min(least, length(one.position));
        return least;
    }
    assert(middle(early) == 0 && middle(late) > 0.4f && !over.length);
}
