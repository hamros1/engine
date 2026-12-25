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

package void triangle(ref Matter m, Vec3 a, Vec3 b, Vec3 c, Vec3 colour)
{
    m.loose ~= [solid(a, colour), solid(b, colour), solid(c, colour)];
}

package void band(ref Triangles to, Vec3 a, Vec3 b, Vec3 c, Vec3 d, Vec3 colour)
{
    auto corners = to.more(6);
    corners[0] = solid(a, colour);
    corners[1] = corners[4] = solid(b, colour);
    corners[2] = corners[3] = solid(c, colour);
    corners[5] = solid(d, colour);
}

/// How much of its width something keeps. Nothing is thicker on the screen than it would be at 6 yards, and at the camera itself there is
/// nothing: what happens to oneself must not hide the fight.
package float apart(const ref Camera camera, Vec3 at) pure nothrow @nogc
{
    const far = length(at - camera.position);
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
    Vec3 left, right;
    foreach (j, place; at)
    {
        const out_ = sides[j].way * (wide[j] * wider * sides[j].near / 2);
        const l = place + out_, r = place - out_;
        if (j)
            band(to, left, right, l, r, colour);
        left = l;
        right = r;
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
    foreach (j, place; at)
    {
        const along = at[min(j + 1, $ - 1)] - at[j ? j - 1 : j];
        sides[j] = Side(normalized(cross(along, camera.position - place), camera.right), apart(camera, place));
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
    Vec3 spine(float t) => at + up * (high * t) + across * (width * curl * (1.1f * t * t - 0.35f * sin(PI * t) + 0.12f * sin(beat + 6 * t)));
    foreach (inner; 0 .. 2)
    {
        const tall = inner ? 0.55f : 1, tint = inner ? m.core : m.edge;
        Vec3 left, right;
        foreach (i; 0 .. slices + 1)
        {
            const t = float(i) / slices;
            const wide = width * near * (inner ? 0.34f : 0.7f) * (1 - t) * sqrt(0.04f + 2.8f * t);
            const middle = spine(t * tall), l = middle - across * wide, r = middle + across * wide;
            if (i)
                band(m.loose, left, right, l, r, tint);
            left = l;
            right = r;
        }
    }
    const rise = beat / 5 - floor(beat / 5), scrap = width * 0.3f * near * (1 - rise);
    const over = spine(1) + up * (height * 0.45f * rise), long_ = up * (scrap * 2) + across * (scrap * curl);
    triangle(m, over - across * scrap, over + across * scrap, over + long_, m.edge);
    triangle(m, over - across * scrap, over + across * scrap, over - long_ * 0.6f, m.edge);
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
    Vec3[sides + 1] round;
    foreach (i, step; stepsRound!sides)
        round[i] = camera.right * step.x + camera.up * step.y;
    const eye = camera.position;
    static struct Far { float yards; uint which; }
    auto order = new Far[clouds.length];
    foreach (i, ref place; order)
        place = Far(length(clouds[i].at - eye), cast(uint) i);
    order.sort!((a, b) => a.yards > b.yards);
    foreach (place; order)
    {
        const one = clouds[place.which];
        foreach (light; 0 .. 2)
            foreach (n; 0 .. bumps + 1)
            {
                const a = 6.28f * chance(one.seed, 49) + 2 * float(PI) * n / bumps, own = one.size * (n < bumps ? 0.42f + 0.28f * chance(one.seed * bumps + n, 50) : 0.8f);
                Vec3 middle = one.at;
                if (n < bumps)
                    middle += (camera.right * cos(a) + camera.up * (0.75f * sin(a))) * (0.72f * one.size);
                if (light)
                    middle += (camera.up * 0.2f - camera.right * 0.12f) * own;
                const size = own * (light ? 0.8f : 1), tint = light ? one.colour : one.colour * 0.68f;
                Vec3 last = middle + round[0] * size;
                auto corners = to.more(3 * sides);
                foreach (i; 0 .. sides)
                {
                    const next = middle + round[i + 1] * size;
                    corners[3 * i] = solid(middle, tint);
                    corners[3 * i + 1] = solid(last, tint);
                    corners[3 * i + 2] = solid(next, tint);
                    last = next;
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
    Vec3[2][2][sides + 1] rims;         // of the edge and of what is inside it, inwards and outwards
    const slow = 6.28f * chance(seed, 51), quick = 6.28f * chance(seed, 52);
    foreach (i; 0 .. sides + 1)
    {
        const a = 2 * float(PI) * (i % sides) / sides, way = x * stepsRound!sides[i % sides].x + y * stepsRound!sides[i % sides].y;
        const brush = 0.5f + 0.35f * sin(2 * a + slow) + 0.25f * sin(5 * a + quick);
        const half = width * max(0f, brush) * apart(camera, centre + way * radius) / 2, line = 0.3f * min(2 * half, 0.25f);
        foreach (inner; 0 .. 2)
            foreach (outwards; 0 .. 2)
                rims[i][inner][outwards] = centre + way * max(0f, radius + (outwards ? 1 : -1) * (half + (inner ? 0 : line)));
    }
    foreach (inner; 0 .. 2)
        foreach (i; 0 .. sides)
            if (rims[i][inner][0] != rims[i][inner][1] || rims[i + 1][inner][0] != rims[i + 1][inner][1])
                band(to, rims[i][inner][0], rims[i][inner][1], rims[i + 1][inner][0], rims[i + 1][inner][1], inner ? core : edge);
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
