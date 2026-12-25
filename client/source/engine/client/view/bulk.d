/// What a model fills, whether a line goes through it, and how far the lens clears the way. For whatever stands between the camera and somebody.
module engine.client.view.bulk;

import engine.assets.model : Model;
import engine.core.math : cross, dot, length, Mat4, Vec3, Vec4;
import std.algorithm : clamp, max, min;

/// What a model fills, before it is placed.
struct Bulk
{
    const(Vec3)[] corners;      /// of its triangles, three each
    Vec3 middle;
    float radius = 0;           /// of a ball around the middle that holds it all
    float narrow = 0;           /// the shorter of its two sides along the ground
    const(Vec4)[] balls;        /// around every `together` corners, middle and radius: most of them need no closer look
    const(Vec4)[] groups;       /// around every `many` of those
}

package enum size_t together = 24, many = 16;

private void boundsOf(const Vec3[] corners, out Vec3 low, out Vec3 high) pure nothrow @nogc @safe
{
    low = high = corners[0];
    foreach (at; corners)
    {
        low = Vec3(min(low.x, at.x), min(low.y, at.y), min(low.z, at.z));
        high = Vec3(max(high.x, at.x), max(high.y, at.y), max(high.z, at.z));
    }
}

Bulk bulkOf(const Model model) pure @safe
{
    Bulk bulk;
    if (!model.indices.length)
        return bulk;
    Vec3[] corners;
    corners.reserve(model.indices.length);
    foreach (index; model.indices)
        corners ~= model.vertices[index].position;
    Vec3 low, high;
    for (size_t i = 0; i < corners.length; i += together)
    {
        boundsOf(corners[i .. min(i + together, $)], low, high);
        const middle = (low + high) / 2;
        bulk.balls ~= Vec4(middle.x, middle.y, middle.z, length(high - low) / 2);
    }
    for (size_t i = 0; i < corners.length; i += many * together)
    {
        boundsOf(corners[i .. min(i + many * together, $)], low, high);
        const middle = (low + high) / 2;
        bulk.groups ~= Vec4(middle.x, middle.y, middle.z, length(high - low) / 2);
    }
    boundsOf(corners, low, high);
    bulk.corners = corners;
    bulk.middle = (low + high) / 2;
    bulk.radius = length(high - low) / 2;
    bulk.narrow = min(high.x - low.x, high.y - low.y);
    return bulk;
}

/// What nothing of a place is drawn before, so many yards ahead of the camera, for one who is so far away. Ours. At 20 yards the wall behind a start of the
/// court is 7.5 before the camera and would fill half of the picture.
float clearUntil(float follows) pure nothrow @nogc @safe
{
    return min(follows * 0.42f, 9.0f);
}

/// Whether this belongs to the ground or is a hill: wider than 16 yards both ways, ours. Of it only what is behind one's own body gives way.
bool isGround(const ref Bulk bulk, const Mat4 place) pure nothrow @nogc @safe
{
    return bulk.narrow * sizeOf(place) > 16;
}

/// Into the measures of a model from its origin: its axes stay at right angles.
package Vec3 within(Vec3 away, Vec3 x, Vec3 y, Vec3 z) pure nothrow @nogc @safe
{
    return Vec3(dot(away, x) / dot(x, x), dot(away, y) / dot(y, y), dot(away, z) / dot(z, z));
}

package float sizeOf(const Mat4 place) pure nothrow @nogc @safe
{
    return max(length(column(place, 0)), length(column(place, 1)), length(column(place, 2)));
}

/// How much of the way from here to there is free before this. Infinity: all of it. For whoever measures a picture.
float freeBefore(Vec3 from, Vec3 to, const ref Bulk bulk, const Mat4 place) pure nothrow @nogc @safe
{
    float free = float.infinity;
    const middle = place.transformPoint(bulk.middle);
    if (!Line(from, to).passes(middle, bulk.radius * sizeOf(place)))
        return free;
    const x = column(place, 0), y = column(place, 1), z = column(place, 2), origin = place.transformPoint(Vec3(0, 0, 0));
    const a = within(from - origin, x, y, z), b = within(to - origin, x, y, z);
    const line = Line(a, b);
    foreach (number, ref ball; bulk.balls)
        if (line.passes(ball))
            for (size_t i = number * together; i < min((number + 1) * together, bulk.corners.length); i += 3)
                free = min(free, crossing(a, b, bulk.corners[i], bulk.corners[i + 1], bulk.corners[i + 2]));
    return free;
}

package Vec3 column(const ref Mat4 place, size_t axis) pure nothrow @nogc @safe
{
    return Vec3(place.m[axis * 4], place.m[axis * 4 + 1], place.m[axis * 4 + 2]);
}

package struct Line
{
    Vec3 from, way;
    float share = 0;            /// of the way for each yard along it, over its length

pure nothrow @nogc @safe:

    this(Vec3 from, Vec3 to)
    {
        this.from = from;
        way = to - from;
        share = 1 / max(dot(way, way), 1e-6f);
    }

    /// Does it come within so many yards of a point?
    bool passes(Vec3 point, float yards) const
    {
        const away = point - from;
        const left = away - way * clamp(dot(away, way) * share, 0.0f, 1.0f);
        return dot(left, left) <= yards * yards;
    }

    bool passes(const ref Vec4 ball) const { return passes(Vec3(ball.x, ball.y, ball.z), ball.w); }
}

/// Does the way from here to there go through the triangle, from either side?
package bool crosses(Vec3 from, Vec3 to, Vec3 a, Vec3 b, Vec3 c) pure nothrow @nogc @safe
{
    return crossing(from, to, a, b, c) <= 1;
}

/// After which share of the way it goes through the triangle, or infinity.
private float crossing(Vec3 from, Vec3 to, Vec3 a, Vec3 b, Vec3 c) pure nothrow @nogc @safe
{
    const way = to - from, first = b - a, second = c - a;
    const across = cross(way, second);
    const size = dot(first, across);
    if (size > -1e-9f && size < 1e-9f)
        return float.infinity;
    const away = from - a;
    const u = dot(away, across) / size;
    if (u < 0 || u > 1)
        return float.infinity;
    const turned = cross(away, first);
    const v = dot(way, turned) / size;
    const share = dot(second, turned) / size;
    return v >= 0 && u + v <= 1 && share >= 0 && share <= 1 ? share : float.infinity;
}
