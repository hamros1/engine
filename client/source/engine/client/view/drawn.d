/// Flames, smoke and rings as they are drawn by hand: flat colours, hard edges, uneven lines, and pieces that become small instead of pale.
/// Each is a pure function of its number and its age, like the rest of matter.d, and every shape and factor here is ours.
module engine.client.view.drawn;

import engine.client.view.matter : chance, Matter;
import engine.core.math : cross, length, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : drawnSolid, EffectVertex;
import std.algorithm : clamp, max, min;
import std.math : cos, floor, PI, sin, sqrt;

private enum up = Vec3(0, 0, 1);

/// In exactly this colour, and nothing shines through.
package EffectVertex solid(Vec3 at, Vec3 colour) pure nothrow @nogc @safe
{
    return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, drawnSolid));
}

package void triangle(ref Matter m, Vec3 a, Vec3 b, Vec3 c, Vec3 colour)
{
    m.loose ~= [solid(a, colour), solid(b, colour), solid(c, colour)];
}

package void band(ref Matter m, Vec3 a, Vec3 b, Vec3 c, Vec3 d, Vec3 colour)
{
    m.loose ~= [solid(a, colour), solid(b, colour), solid(c, colour), solid(c, colour), solid(b, colour), solid(d, colour)];
}

/// Nothing at 2 yards from the camera and whole at 6: what happens to oneself must not hide the fight.
package float apart(const ref Matter m, Vec3 at) pure nothrow @nogc
{
    return clamp((length(at - m.camera.position) - 2) / 4, 0f, 1f);
}

/// A tongue of fire that curls over to one side, its heart inside it, and a scrap that has torn off over its tip.
package void flame(ref Matter m, Vec3 at, float width, float height, uint seed, float clock)
{
    enum slices = 7;
    if (height <= 0.01f)
        return;
    const beat = floor(clock * 14) / 14 * 11 + seed * 2.1f;        // a new drawing fourteen times a second
    const near = apart(m, at), high = height * (0.65f + 0.25f * sin(beat) + 0.3f * chance(seed, 27));
    const side = m.camera.right, curl = (chance(seed, 28) < 0.5f ? -1 : 1) * (0.7f + 0.3f * sin(beat * 0.6f));
    Vec3 spine(float t) => at + up * (high * t) + side * (width * curl * (1.1f * t * t - 0.35f * sin(PI * t) + 0.12f * sin(beat + 6 * t)));
    foreach (inner; 0 .. 2)
    {
        const tall = inner ? 0.55f : 1, tint = inner ? m.core : m.edge;
        Vec3 left, right;
        foreach (i; 0 .. slices + 1)
        {
            const t = float(i) / slices;
            const wide = width * near * (inner ? 0.34f : 0.7f) * (1 - t) * sqrt(0.35f + 2.4f * t);
            const middle = spine(t * tall), l = middle - side * wide, r = middle + side * wide;
            if (i)
                band(m, left, right, l, r, tint);
            left = l;
            right = r;
        }
    }
    const rise = beat / 5 - floor(beat / 5), scrap = width * 0.3f * near * (1 - rise);
    const over = spine(1) + up * (height * 0.45f * rise), long_ = up * (scrap * 2) + side * (scrap * curl);
    triangle(m, over - side * scrap, over + side * scrap, over + long_, m.edge);
    triangle(m, over - side * scrap, over + side * scrap, over - long_ * 0.6f, m.edge);
}

/// A small cloud of round bumps, dark below and light above. How strong it is, from 0 to 1, is how large it is: it is gone quickly, so that
/// whoever stands in it is seen again.
package void cloud(ref Matter m, Vec3 at, float diameter, Vec3 colour, float strength, uint seed)
{
    enum bumps = 5, sides = 10;
    const r = 0.36f * diameter * clamp(strength, 0f, 1f) * apart(m, at);
    if (r <= 0.01f)
        return;
    const x = m.camera.right, y = m.camera.up, turn = 6.28f * chance(seed, 49);
    foreach (light; 0 .. 2)
        foreach (n; 0 .. bumps + 1)
        {
            const a = turn + 2 * float(PI) * n / bumps, own = n < bumps ? 0.42f + 0.28f * chance(seed * bumps + n, 50) : 0.8f;
            const middle = at + (n < bumps ? (x * cos(a) + y * (0.75f * sin(a))) * (0.72f * r) : Vec3.init) + (light ? (y * 0.2f - x * 0.12f) * (r * own) : Vec3.init);
            const size = r * own * (light ? 0.8f : 1), tint = light ? colour : colour * 0.68f;
            foreach (i; 0 .. sides)
            {
                const from = 2 * float(PI) * i / sides, to = 2 * float(PI) * (i + 1) / sides;
                triangle(m, middle, middle + (x * cos(from) + y * sin(from)) * size, middle + (x * cos(to) + y * sin(to)) * size, tint);
            }
        }
}

/// A ring round `centre` in the plane of x and y, as with a brush: thick here, thin there, and open where the brush was lifted.
package void ring(ref Matter m, Vec3 centre, Vec3 x, Vec3 y, float radius, float width, uint seed)
{
    enum sides = 64;
    if (radius <= 0 || width <= 0.004f)
        return;
    Vec3[2][2][sides + 1] rims;         // of the edge and of what is inside it, inwards and outwards
    foreach (i; 0 .. sides + 1)
    {
        const a = 2 * float(PI) * (i % sides) / sides, way = x * cos(a) + y * sin(a);
        const brush = 0.5f + 0.35f * sin(2 * a + 6.28f * chance(seed, 51)) + 0.25f * sin(5 * a + 6.28f * chance(seed, 52));
        const half = width * max(0f, brush) * apart(m, centre + way * radius) / 2, line = 0.3f * min(2 * half, 0.25f);
        foreach (inner; 0 .. 2)
            foreach (outwards; 0 .. 2)
                rims[i][inner][outwards] = centre + way * max(0f, radius + (outwards ? 1 : -1) * (half + (inner ? 0 : line)));
    }
    foreach (inner; 0 .. 2)
        foreach (i; 0 .. sides)
            if (rims[i][inner][0] != rims[i][inner][1] || rims[i + 1][inner][0] != rims[i + 1][inner][1])
                band(m, rims[i][inner][0], rims[i][inner][1], rims[i + 1][inner][0], rims[i + 1][inner][1], inner ? m.core : m.edge);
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
        const foot = ground + out_(a) * radius, near = apart(m, foot);
        const lean = 0.8f * (chance(i + seed, 56) - 0.5f) * wide, tall = height * near * (0.2f + chance(i + seed, 55) * chance(i + seed, 57));
        const tip = ground + out_(a + lean) * (radius + tall * 0.8f) + up * tall;
        const l = ground + out_(a - wide) * radius, r = ground + out_(a + wide) * radius;
        if (near <= 0)
            continue;
        triangle(m, l, r, tip, m.edge);
        triangle(m, lerp(l, foot, 0.4f), lerp(r, foot, 0.4f), lerp(foot, tip, 0.6f), m.core);
    }
}

version (unittest) import engine.scene.frame : Camera;

unittest // a cloud is as large as it is strong, and everything is in exactly its colour
{
    Matter m = {camera: Camera(Vec3(-20, 0, 0))};
    cloud(m, Vec3.init, 2, Vec3(1, 0.5f, 0), 0, 1);
    assert(!m.loose.length);
    cloud(m, Vec3.init, 2, Vec3(1, 0.5f, 0), 1, 1);
    assert(m.loose.length == 2 * 6 * 10 * 3);
    foreach (one; m.loose)
        assert(one.colour.w == drawnSolid && length(one.position) < 1.2f);
}
