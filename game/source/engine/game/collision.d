/// The solid world: triangles and water. Asks and answers only; what moves is in movement.d.
module engine.game.collision;

import engine.core.math : cross, dot, length, lengthSquared, normalized, Vec3;
import engine.game.blocks : Blocks;
import std.algorithm : clamp, max, min;
import std.math : abs, floor, sqrt;

struct Triangle
{
    Vec3 a, b, c;
    bool blocksSight = true;
    bool small;             /// of something that a camera need not come nearer for. The rules do not ask
}

/// A box of still water.
struct Water
{
    Vec3 low, high;
}

/// An upright capsule: a line from one ball's centre to another's, and the radius of both.
struct Capsule
{
    Vec3 feet;
    float radius = 0, height = 0;

pure nothrow @nogc @safe:

    Vec3 bottom() const
    {
        return feet + Vec3(0, 0, radius);
    }

    Vec3 top() const
    {
        return feet + Vec3(0, 0, height - radius);
    }
}

/// Normal points from the world to the body.
struct Contact
{
    Vec3 normal;
    float depth = 0;
}

struct Ground
{
    bool found;
    Vec3 normal;
    float drop = 0;
}

/// One map. Never changes, so every match on it and the client can share it. Only one with blocks does: that belongs to a single place, and changes between its steps.
final class CollisionMap
{
    private enum float cellSize = 4;
    private const(Triangle)[] triangles;
    private const(Water)[] waters;
    private float ground;           /// the lowest floor. A camera does not go under it either where the floor has ended. The rules do not ask
    private const(uint[])[] cells;  /// triangles by where they are, seen from above
    private int firstX, firstY, countX, countY;
    package Blocks blocks;          /// what comes and goes on it, or null

@safe:

    /// Studio's development view draws the triangles tested here.
    const(Triangle)[] surface() const { return triangles; }

    /// The same map, with these blocks on it.
    static CollisionMap with_(const CollisionMap ground, Blocks blocks)
    {
        auto map = new CollisionMap(null, null);
        map.triangles = ground.triangles;
        map.ground = ground.ground;
        map.waters = ground.waters;
        map.cells = ground.cells;
        map.firstX = ground.firstX;
        map.firstY = ground.firstY;
        map.countX = ground.countX;
        map.countY = ground.countY;
        map.blocks = blocks;
        return map;
    }

    package const(Water)[] waterBoxes() const pure nothrow @nogc { return waters; }

    this(Triangle[] triangles, Water[] waters, float ground = -float.infinity)
    {
        this.ground = ground;
        this.triangles = triangles;
        this.waters = waters;
        int lastX = int.min, lastY = int.min;
        firstX = firstY = int.max;
        foreach (ref t; triangles)
        {
            const range = cellsOf(lowOf(t), highOf(t));
            firstX = min(firstX, range.x0);
            firstY = min(firstY, range.y0);
            lastX = max(lastX, range.x1);
            lastY = max(lastY, range.y1);
        }
        if (triangles.length == 0)
            return;
        countX = lastX - firstX + 1;
        countY = lastY - firstY + 1;
        auto made = new uint[][countX * countY];
        foreach (i, ref t; triangles)
        {
            const range = cellsOf(lowOf(t), highOf(t));
            foreach (y; range.y0 .. range.y1 + 1)
                foreach (x; range.x0 .. range.x1 + 1)
                    made[(y - firstY) * countX + x - firstX] ~= cast(uint) i;
        }
        cells = made;
    }

    /// Every triangle whose box touches this one.
    Triangle[] within(Vec3 low, Vec3 high) const pure nothrow
    {
        size_t count;
        foreach (ref t; Near(this, low, high))
            count++;
        auto found = new Triangle[count];
        count = 0;
        foreach (ref t; Near(this, low, high))
            found[count++] = t;
        return found;
    }

pure nothrow @nogc:

    /// Where the body is deepest in something solid. Depth 0: nowhere.
    Contact deepest(const Capsule body_) const
    {
        Contact found;
        const r = Vec3(body_.radius, body_.radius, 0);
        foreach (ref t; Near(this, body_.feet - r, body_.feet + r + Vec3(0, 0, body_.height)))
        {
            if (isFar(body_.bottom, body_.top, body_.radius - found.depth, t))
                continue;
            const away = fromTriangle(body_.bottom, body_.top, t);
            const gap = length(away);
            if (gap < 1e-6f || body_.radius - gap <= found.depth)
                continue;
            found = Contact(away * (1 / gap), body_.radius - gap);
        }
        return found;
    }

    /// Is the body anywhere deeper than this in something solid?
    bool isIn(const Capsule body_, float depth) const
    {
        const r = Vec3(body_.radius, body_.radius, 0);
        foreach (ref t; Near(this, body_.feet - r, body_.feet + r + Vec3(0, 0, body_.height)))
            if (!isFar(body_.bottom, body_.top, body_.radius - depth, t))
            {
                const gap = length(fromTriangle(body_.bottom, body_.top, t));
                if (gap >= 1e-6f && body_.radius - gap > depth)
                    return true;
            }
        return false;
    }

    /// What a ball comes to rest on when it goes straight down. Of equal answers the flattest.
    Ground below(Vec3 centre, float radius, float distance) const
    {
        Ground best;
        best.drop = distance;
        const r = Vec3(radius, radius, radius);
        foreach (ref t; Near(this, centre - r - Vec3(0, 0, distance), centre + r))
            if (!isFar(centre, centre - Vec3(0, 0, best.drop), radius, t))
                restOnTriangle(centre, radius, t, best);
        return best;
    }

    /// Can one point be seen from the other? With all, nothing solid may stand between them either, such as a fence.
    bool isClear(Vec3 from, Vec3 to, bool all = false) const
    {
        const low = Vec3(min(from.x, to.x), min(from.y, to.y), min(from.z, to.z));
        const high = Vec3(max(from.x, to.x), max(from.y, to.y), max(from.z, to.z));
        foreach (ref t; Near(this, low, high))
            if ((all || t.blocksSight) && crosses(from, to, t))
                return false;
        return true;
    }

    /// How much of the way from here to there is free before the first solid thing that is not small, also one that can be seen through. 1: all of it.
    /// With drawn it is before the first thing that hides what lies behind it, also a small one: whatever one sees through is not drawn everywhere where it is solid.
    float freeShare(Vec3 from, Vec3 to, bool drawn = false) const
    {
        // Piece by piece, for the box around a long way that is not straight along an axis holds half the map
        const pieces = 1 + cast(int) (length(to - from) / cellSize);
        foreach (i; 0 .. pieces)
        {
            const a = from + (to - from) * (float(i) / pieces), b = from + (to - from) * (float(i + 1) / pieces);
            float share = float.infinity;
            foreach (ref t; Near(this, Vec3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)), Vec3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z))))
                if (drawn ? t.blocksSight : !t.small)
                    share = min(share, crossing(from, to, t));
            if (share < float.infinity)
                return share;
        }
        // Behind the last wall the floor ends for the rules, but not in the picture
        return to.z < ground && from.z > ground ? (from.z - ground) / (from.z - to.z) : 1;
    }

    /// How far the surface is above this point. Negative or 0: not in water.
    float waterAbove(Vec3 point) const
    {
        float depth = 0;
        foreach (ref water; waters)
            if (point.x >= water.low.x && point.x <= water.high.x && point.y >= water.low.y
                && point.y <= water.high.y && point.z >= water.low.z)
                depth = max(depth, water.high.z - point.z);
        return depth;
    }
}

private struct CellRange
{
    int x0, y0, x1, y1;
}

private CellRange cellsOf(Vec3 low, Vec3 high) pure nothrow @nogc @safe
{
    static int cell(float v) => cast(int) floor(clamp(v, -1e6f, 1e6f) / CollisionMap.cellSize);
    return CellRange(cell(low.x), cell(low.y), cell(high.x), cell(high.y));
}

package Vec3 lowOf(const ref Triangle t) pure nothrow @nogc @safe
{
    return Vec3(min(t.a.x, t.b.x, t.c.x), min(t.a.y, t.b.y, t.c.y), min(t.a.z, t.b.z, t.c.z));
}

package Vec3 highOf(const ref Triangle t) pure nothrow @nogc @safe
{
    return Vec3(max(t.a.x, t.b.x, t.c.x), max(t.a.y, t.b.y, t.c.y), max(t.a.z, t.b.z, t.c.z));
}

/// Each triangle whose box touches this box, once.
package struct Near
{
    const CollisionMap map;
    Vec3 low, high;
    bool onlyGround;                /// not what is built on it

    int opApply(scope int delegate(ref const Triangle) pure nothrow @nogc @safe visit) const pure nothrow @nogc @safe
    {
        const range = cellsOf(low, high);
        const x0 = max(range.x0, map.firstX), y0 = max(range.y0, map.firstY);
        const x1 = min(range.x1, map.firstX + map.countX - 1), y1 = min(range.y1, map.firstY + map.countY - 1);
        foreach (y; y0 .. y1 + 1)
            foreach (x; x0 .. x1 + 1)
                foreach (i; map.cells[(y - map.firstY) * map.countX + x - map.firstX])
                {
                    const t = &map.triangles[i];
                    const tLow = lowOf(*t), tHigh = highOf(*t);
                    if (tLow.x > high.x || tHigh.x < low.x || tLow.y > high.y || tHigh.y < low.y
                        || tLow.z > high.z || tHigh.z < low.z)
                        continue;
                    const own = cellsOf(tLow, tHigh);       // it is in several cells: take it in the first
                    if (x != max(own.x0, x0) || y != max(own.y0, y0))
                        continue;
                    if (const stop = visit(*t))
                        return stop;
                }
        return map.blocks is null || onlyGround ? 0 : map.blocks.each(low, high, (ref const Triangle t, uint) => visit(t));
    }
}

@safe unittest // what lies within a box: the floor's two halves, each once, and not the one far away
{
    const a = Vec3(0, 0, 0), b = Vec3(10, 0, 0), c = Vec3(10, 10, 0), d = Vec3(0, 10, 0), far = Vec3(50, 0, 0);
    const map = new CollisionMap([Triangle(a, b, c), Triangle(a, c, d), Triangle(a + far, b + far, c + far)], []);
    assert(map.within(Vec3(4, 4, -1), Vec3(6, 6, 1)) == [Triangle(a, b, c), Triangle(a, c, d)]);
    assert(map.within(Vec3(4, 4, 1), Vec3(6, 6, 2)).length == 0);
}

@safe unittest // the ground at height 0 ends at 5 yards and holds a camera behind it too: from 2 yards up to 6 below, a quarter of the way is free. To one yard up, all of it
{
    const map = new CollisionMap([Triangle(Vec3(-5, -9, 0), Vec3(5, -9, 0), Vec3(0, 9, 0))], [], 0);
    assert(abs(map.freeShare(Vec3(0, 0, 2), Vec3(40, 0, -6)) - 0.25f) < 1e-6 && map.freeShare(Vec3(0, 0, 2), Vec3(40, 0, 1)) == 1);
}

@safe unittest // a small post at 2 yards, a fence at 4 and a wall at 8: 4 of 10 yards are free, all of 3, and none is in the way back from 3
{
    static Triangle wall(float x, bool blocksSight, bool small = false) { return Triangle(Vec3(x, -9, -9), Vec3(x, 9, -9), Vec3(x, 0, 9), blocksSight, small); }
    const map = new CollisionMap([wall(8, true), wall(4, false), wall(2, true, true)], []);
    assert(abs(map.freeShare(Vec3(0, 0, 0), Vec3(10, 0, 0)) - 0.4f) < 1e-6 && map.freeShare(Vec3(0, 0, 0), Vec3(3, 0, 0)) == 1);
    assert(map.freeShare(Vec3(3, 0, 0), Vec3(0, 0, 0)) == 1 && abs(map.freeShare(Vec3(10, 0, 0), Vec3(0, 0, 0)) - 0.2f) < 1e-6);
    // with drawn, the post at 2 counts and the fence does not: from 3 the wall comes after 5 of 7
    assert(abs(map.freeShare(Vec3(0, 0, 0), Vec3(10, 0, 0), true) - 0.2f) < 1e-6 && abs(map.freeShare(Vec3(3, 0, 0), Vec3(10, 0, 0), true) - 5 / 7f) < 1e-6);
}

pure nothrow @nogc @safe:

/// Is the line from p to q so far from the triangle's plane that the triangle is farther than this away? Costs little, and says it only when it is certain: near
/// the limit, and of slivers, it says no.
private bool isFar(Vec3 p, Vec3 q, float distance, const ref Triangle t)
{
    enum float certain = 0.02f, sliver = 1e-6f;
    const b = t.b - t.a, c = t.c - t.a, n = cross(b, c);
    const start = dot(p - t.a, n), end = dot(q - t.a, n);
    if ((start > 0) != (end > 0))
        return false;
    const nearest = min(abs(start), abs(end)), reach = distance + certain, nn = lengthSquared(n);
    return nearest * nearest > reach * reach * nn && nn > sliver * lengthSquared(b) * lengthSquared(c);
}

/// The shortest way from the triangle to the line from p to q. The line must not go through the triangle:
/// movement.d takes steps shorter than the radius, so a body never gets that deep.
package Vec3 fromTriangle(Vec3 p, Vec3 q, const ref Triangle t)
{
    Vec3 best = p - closestOnTriangle(p, t);
    void consider(Vec3 other)
    {
        if (lengthSquared(other) < lengthSquared(best))
            best = other;
    }

    consider(q - closestOnTriangle(q, t));
    consider(betweenLines(p, q, t.a, t.b));
    consider(betweenLines(p, q, t.b, t.c));
    consider(betweenLines(p, q, t.c, t.a));
    return best;
}

private Vec3 closestOnTriangle(Vec3 p, const ref Triangle t)
{
    const n = cross(t.b - t.a, t.c - t.a);
    if (isOver(p, t, n))
        return p - n * (dot(p - t.a, n) / lengthSquared(n));
    Vec3 best = closestOnLine(p, t.a, t.b);
    const Vec3[2] others = [closestOnLine(p, t.b, t.c), closestOnLine(p, t.c, t.a)];
    foreach (other; others)
        if (lengthSquared(p - other) < lengthSquared(p - best))
            best = other;
    return best;
}

/// Is the point inside the triangle when seen along its normal n?
private bool isOver(Vec3 p, const ref Triangle t, Vec3 n)
{
    return dot(cross(t.b - t.a, p - t.a), n) >= 0 && dot(cross(t.c - t.b, p - t.b), n) >= 0
        && dot(cross(t.a - t.c, p - t.c), n) >= 0;
}

private Vec3 closestOnLine(Vec3 p, Vec3 a, Vec3 b)
{
    const along = b - a;
    return a + along * clamp(dot(p - a, along) / lengthSquared(along), 0, 1);
}

/// The shortest way from the line a to b, to the line p to q.
private Vec3 betweenLines(Vec3 p, Vec3 q, Vec3 a, Vec3 b)
{
    const d = q - p, e = b - a, r = p - a;
    const dd = lengthSquared(d), ee = lengthSquared(e), de = dot(d, e), dr = dot(d, r), er = dot(e, r);
    const slant = dd * ee - de * de;
    float s = slant > 1e-6f * dd * ee ? clamp((de * er - dr * ee) / slant, 0, 1) : 0;
    const t = clamp((de * s + er) / ee, 0, 1);
    s = clamp((de * t - dr) / dd, 0, 1);
    return p + d * s - (a + e * t);
}

package bool crosses(Vec3 from, Vec3 to, const ref Triangle t)
{
    return crossing(from, to, t) < float.infinity;
}

/// Where on the way it is met, as a share of the way. Infinity: nowhere.
private float crossing(Vec3 from, Vec3 to, const ref Triangle t)
{
    const n = cross(t.b - t.a, t.c - t.a);
    const start = dot(from - t.a, n), end = dot(to - t.a, n);
    if ((start > 0) == (end > 0))
        return float.infinity;
    const share = start / (start - end);
    return isOver(from + (to - from) * share, t, n) ? share : float.infinity;
}

package void restOnTriangle(Vec3 centre, float radius, const ref Triangle t, ref Ground best)
{
    Vec3 n = normalized(cross(t.b - t.a, t.c - t.a));
    if (n.z < 0)
        n = n * -1;
    if (n.z > 1e-4f)
    {
        const drop = (dot(n, centre - t.a) - radius) / n.z;
        const touch = centre - Vec3(0, 0, drop) - n * radius;
        if (isOver(touch, t, cross(t.b - t.a, t.c - t.a)))
        {
            keepHigher(best, drop, n);
            return;
        }
    }
    restOnEdge(centre, radius, t.a, t.b, best);
    restOnEdge(centre, radius, t.b, t.c, best);
    restOnEdge(centre, radius, t.c, t.a, best);
    restOnCorner(centre, radius, t.a, best);
    restOnCorner(centre, radius, t.b, best);
    restOnCorner(centre, radius, t.c, best);
}

private void restOnEdge(Vec3 centre, float radius, Vec3 a, Vec3 b, ref Ground best)
{
    const edge = b - a, along = normalized(edge);
    const from = centre - a;
    const across = from - along * dot(from, along);
    const down = Vec3(0, 0, 1) - along * along.z;
    const dd = lengthSquared(down), half = dot(across, down);
    const inside = half * half - dd * (lengthSquared(across) - radius * radius);
    if (dd < 1e-6f || inside < 0)
        return;
    const drop = (half - sqrt(inside)) / dd;
    const place = dot(from - Vec3(0, 0, drop), along);
    if (place >= 0 && place <= length(edge))
        keepHigher(best, drop, (across - down * drop) * (1 / radius));
}

private void restOnCorner(Vec3 centre, float radius, Vec3 corner, ref Ground best)
{
    const x = centre.x - corner.x, y = centre.y - corner.y;
    const inside = radius * radius - x * x - y * y;
    if (inside < 0)
        return;
    const up = sqrt(inside);
    keepHigher(best, centre.z - corner.z - up, Vec3(x, y, up) * (1 / radius));
}

private void keepHigher(ref Ground best, float drop, Vec3 normal)
{
    enum float same = 1e-3f;
    if (drop < -same)
        return;         // above where the ball starts
    if (drop < best.drop - same || best.found && abs(drop - best.drop) <= same && normal.z > best.normal.z
        || !best.found && drop <= best.drop)
        best = Ground(true, normal, max(drop, 0));
}
