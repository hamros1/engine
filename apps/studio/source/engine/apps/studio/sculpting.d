/// Shapes that a simple box or column cannot give: stone that was cut with flat planes, boxes without sharp edges, and rods along a line.
/// Each gives its triangles, counter-clockwise from outside.
module engine.apps.studio.sculpting;

import engine.core.math : cross, dot, length, normalized, Vec3;
import std.algorithm : max, min, sort;
import std.math : atan2, cos, PI, sin, sqrt;

alias Take = void delegate(Vec3 a, Vec3 b, Vec3 c);

/// A body without hollows: its faces, each a ring of corners.
private struct Solid
{
    Vec3[][] faces;

    /// Takes away what lies beyond the plane.
    void cut(Vec3 normal, float far)
    {
        Vec3[][] left;
        Vec3[] edge;
        foreach (face; faces)
        {
            Vec3[] kept;
            foreach (i, a; face)
            {
                const b = face[(i + 1) % face.length];
                const over = dot(a, normal) - far, next = dot(b, normal) - far;
                if (over <= 0)
                    kept ~= a;
                if ((over < 0) != (next < 0) && over != 0 && next != 0)
                {
                    const at = a + (b - a) * (over / (over - next));
                    kept ~= at;
                    edge ~= at;
                }
                else if (over == 0)
                    edge ~= a;
            }
            if (kept.length > 2)
                left ~= kept;
        }
        faces = left;
        if (edge.length < 3)
            return;
        // the new face: all corners on the plane, in their order around its middle
        Vec3 middle;
        foreach (at; edge)
            middle += at / edge.length;
        const side = normalized(cross(normal, normal.z * normal.z < 0.8f ? Vec3(0, 0, 1) : Vec3(1, 0, 0))), up = cross(normal, side);
        edge.sort!((a, b) => atan2(dot(a - middle, up), dot(a - middle, side)) < atan2(dot(b - middle, up), dot(b - middle, side)));
        Vec3[] face;
        foreach (at; edge)
            if (!face.length || length(at - face[$ - 1]) > 1e-4f && length(at - face[0]) > 1e-4f)
                face ~= at;
        if (face.length > 2)
            faces ~= face;
    }

    void give(scope Take take, scope Vec3 delegate(Vec3) place)
    {
        foreach (face; faces)
            foreach (i; 1 .. face.length - 1)
                take(place(face[0]), place(face[i]), place(face[i + 1]));
    }
}

/// From -half to half along each axis.
private Solid block(Vec3 half)
{
    Vec3 at(int x, int y, int z) { return Vec3(x * half.x, y * half.y, z * half.z); }
    return Solid([
        [at(-1, -1, 1), at(1, -1, 1), at(1, 1, 1), at(-1, 1, 1)], [at(-1, 1, -1), at(1, 1, -1), at(1, -1, -1), at(-1, -1, -1)],
        [at(-1, -1, -1), at(1, -1, -1), at(1, -1, 1), at(-1, -1, 1)], [at(1, 1, -1), at(-1, 1, -1), at(-1, 1, 1), at(1, 1, 1)],
        [at(1, -1, -1), at(1, 1, -1), at(1, 1, 1), at(1, -1, 1)], [at(-1, 1, -1), at(-1, -1, -1), at(-1, -1, 1), at(-1, 1, 1)]]);
}

/// A box of that size round the middle, whose edges are taken off so many yards deep. Place says where each corner goes.
void chamfered(Vec3 size, float off, scope Take take, scope Vec3 delegate(Vec3) place)
{
    const half = size * 0.5f, away = min(off, min(half.x, min(half.y, half.z)) * 0.9f);
    auto solid = block(half);
    static immutable float[2] both = [-1, 1];
    foreach (a; both)
        foreach (b; both)
        {
            solid.cut(normalized(Vec3(a, b, 0)), (half.x + half.y - away) / sqrt(2.0f));
            solid.cut(normalized(Vec3(a, 0, b)), (half.x + half.z - away) / sqrt(2.0f));
            solid.cut(normalized(Vec3(0, a, b)), (half.y + half.z - away) / sqrt(2.0f));
        }
    solid.give(take, place);
}

/// A stone of that size round the middle, cut so many times. Rough says how much deeper some cuts go than others. The same seed gives the same stone.
void hewn(Vec3 size, uint cuts, float rough, uint seed, scope Take take, scope Vec3 delegate(Vec3) place)
{
    const half = size * 0.5f;
    auto solid = block(half);
    foreach (i; 0 .. cuts)
    {
        // spread evenly over a ball, and then a little out of order
        const z = 1 - 2 * (i + 0.5f) / cuts, turn = i * 2.39996f + 6.283f * chance(seed, i * 3);
        const wide = sqrt(1 - z * z);
        const way = normalized(Vec3(cos(turn) * wide, sin(turn) * wide, z + 0.5f * (chance(seed, i * 3 + 1) - 0.5f)));
        const reach = length(Vec3(way.x * half.x, way.y * half.y, way.z * half.z));
        solid.cut(way, reach * (1.12f - rough * chance(seed, i * 3 + 2)));
    }
    solid.give(take, place);
}

/// From 0 to 1.
private float chance(uint seed, uint which) pure nothrow @nogc @safe
{
    uint x = (seed * 977 + which + 1) * 0x9E3779B1u;
    x = (x ^ x >> 15) * 0x85EBCA77u;
    x ^= x >> 13;
    return (x & 0xFFFF) / 65_536.0f;
}

/// A rod with so many sides along a line that Way gives from 0 to 1. Thick is its width there, and across a direction that is never along it.
void rod(uint parts, uint sides, bool closed, scope Vec3 delegate(float) way, scope float delegate(float) thick, Vec3 across, scope Take take,
    scope Vec3 delegate(Vec3) place)
{
    Vec3[] ring(uint i)
    {
        const share = i / float(parts), step = 0.5f / parts;
        const from = closed || share > step ? way(share - step) : way(0), to = closed || share < 1 - step ? way(share + step) : way(1);
        const along = normalized(to - from), up = normalized(cross(along, across)), side = cross(up, along);
        Vec3[] corners;
        foreach (j; 0 .. sides)
        {
            const a = 2 * PI * (j + 0.5f) / sides, wide = thick(share) / 2 / (sides == 4 ? cos(PI / 4) : 1);
            corners ~= way(share) + side * (cos(a) * wide) + up * (sin(a) * wide);
        }
        return corners;
    }
    auto before = ring(0);
    void end(Vec3[] corners, bool first)
    {
        foreach (j; 1 .. corners.length - 1)
            if (first)
                take(place(corners[0]), place(corners[j + 1]), place(corners[j]));
            else
                take(place(corners[0]), place(corners[j]), place(corners[j + 1]));
    }
    if (!closed)
        end(before, true);
    foreach (i; 1 .. parts + 1)
    {
        auto next = ring(i);
        foreach (j; 0 .. sides)
        {
            const k = (j + 1) % sides;
            take(place(before[j]), place(before[k]), place(next[k]));
            take(place(before[j]), place(next[k]), place(next[j]));
        }
        before = next;
    }
    if (!closed)
        end(before, false);
}

version (unittest)
{
    private struct Measure
    {
        float volume = 0;
        Vec3 low = Vec3(9, 9, 9), high = Vec3(-9, -9, -9);

        void take(Vec3 a, Vec3 b, Vec3 c)
        {
            volume += dot(a, cross(b, c)) / 6;
            foreach (p; [a, b, c])
            {
                low = Vec3(min(low.x, p.x), min(low.y, p.y), min(low.z, p.z));
                high = Vec3(max(high.x, p.x), max(high.y, p.y), max(high.z, p.z));
            }
        }
    }
}

unittest // A box of 2 by 4 by 6 holds 48. Off its 12 edges go prisms of half a square of 0.1 on the edge, which overlap a little at the corners
{
    Measure all;
    chamfered(Vec3(2, 4, 6), 0.1f, &all.take, p => p);
    assert(all.volume > 48 - 0.005f * 48 - 0.001f && all.volume < 48 - 0.005f * 48 + 0.02f);
    assert(all.high == Vec3(1, 2, 3) && all.low == Vec3(-1, -2, -3));
}

unittest // A stone stays inside its box, is always the same for a seed, and holds less than the box and more than a third of it
{
    Measure one, same, other;
    hewn(Vec3(2, 2, 2), 14, 0.2f, 5, &one.take, p => p);
    hewn(Vec3(2, 2, 2), 14, 0.2f, 5, &same.take, p => p);
    hewn(Vec3(2, 2, 2), 14, 0.2f, 6, &other.take, p => p);
    assert(one.volume == same.volume && one.volume != other.volume);
    assert(one.volume > 8 / 3.0f && one.volume < 7 && one.high.x <= 1 && one.low.z >= -1);
}

unittest // A straight rod of 3 yards with four sides, 1 wide, holds 3. Bent into a ring of radius 2 it holds nearly its middle line times its face: 4 pi
{
    Measure straight, ring;
    rod(3, 4, false, t => Vec3(3 * t, 0, 0), t => 1.0f, Vec3(0, 1, 0), &straight.take, p => p);
    assert(straight.volume > 2.999f && straight.volume < 3.001f);
    rod(48, 4, true, t => Vec3(2 * cos(2 * PI * t), 0, 2 * sin(2 * PI * t)), t => 1.0f, Vec3(0, 1, 0), &ring.take, p => p);
    assert(ring.volume > 4 * PI * 0.98f && ring.volume < 4 * PI * 1.01f);
}
