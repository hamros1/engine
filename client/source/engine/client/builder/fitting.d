/// Where a group of pieces comes to stand: on the grid, against what is there already, turned and made larger as one.
module engine.client.builder.fitting;

import engine.client.builder.picking : Box, Ray;
import engine.core.math;
import engine.core.placing : NumberedPiece, Piece, placingOf, positionOf, rotationOf, scaleOf;
import std.algorithm : clamp;
import std.math : abs, asin, atan2, floor, PI;

enum float grid = 0.25f;                /// yards
enum float turnStep = PI / 12;          /// 15 degrees
private enum float near = 0.3f;         /// yards: so close edges find each other. With the grid it is half a step of it, so that nothing sticks

/// What helps while one places.
struct Helps
{
    bool grid = true, edges = true;
}

/// How far the group goes so that its low sides lie on the grid, or its sides against those of a neighbour. Axes: 1 for x, 2 for y, 4 for z.
Vec3 snapped(const Box group, const Box[] others, const Helps helps, uint axes = 7)
{
    Vec3 move = Vec3(0, 0, 0);
    if (!helps.grid && !helps.edges)
        return move;
    static foreach (i; 0 .. 3)
        if (axes >> i & 1)
        {{
            const low = group.low.tupleof[i], high = group.high.tupleof[i];
            float best = helps.grid ? grid / 2 + 1e-4f : near;
            const none = best;
            if (helps.edges)
                foreach (ref other; others)
                {
                    if (!reaches(group, other))
                        continue;
                    foreach (way; [other.high.tupleof[i] - low, other.low.tupleof[i] - high, other.low.tupleof[i] - low, other.high.tupleof[i] - high])
                        if (abs(way) < abs(best))
                            best = way;
                }
            if (best != none)
                move.tupleof[i] = best;
            else if (helps.grid)
                move.tupleof[i] = rounded(low, grid) - low;
        }}
    return move;
}

/// Close enough to be a neighbour.
private bool reaches(const Box a, const Box b)
{
    enum around = Vec3(near, near, near);
    return a.meets(Box(b.low - around, b.high + around));
}

float rounded(float v, float step) { return floor(v / step + 0.5f) * step; }

Piece[] moved(const Piece[] group, Vec3 way)
{
    Piece[] all;
    foreach (ref piece; group)
        all ~= turned(piece, Vec3(0, 0, 0), Quat.init, 1, way);
    return all;
}

/// Around a point, and then moved.
Piece turned(const Piece piece, Vec3 middle, Quat turn, float larger, Vec3 way = Vec3(0, 0, 0))
{
    Piece one = piece;
    one.placing = placingOf(middle + turn.rotate(positionOf(piece.placing) - middle) * larger + way, turn * rotationOf(piece.placing), scaleOf(piece.placing) * larger);
    return one;
}

/// So much larger that no piece of the group leaves what the rows allow, in hundredths.
float allowed(const Piece[] group, float larger, ushort smallest, ushort largest)
{
    float low = 0, high = float.infinity;
    foreach (ref piece; group)
    {
        const now = float(piece.placing.size);
        low = low > smallest / now ? low : smallest / now;
        high = high < largest / now ? high : largest / now;
    }
    return clamp(larger, low, high);
}

/// In degrees: about z, then about its own y, then about its own x. The angles that one types.
Vec3 anglesOf(Quat q)
{
    const x = atan2(2 * (q.w * q.x + q.y * q.z), 1 - 2 * (q.x * q.x + q.y * q.y));
    const y = asin(clamp(2 * (q.w * q.y - q.z * q.x), -1.0f, 1.0f));
    const z = atan2(2 * (q.w * q.z + q.x * q.y), 1 - 2 * (q.y * q.y + q.z * q.z));
    return Vec3(x, y, z) * (180 / PI);
}

/// How far along the ray one builds where nothing is: at the height of the island, as far as one still sees well.
float emptiness(const Ray ray)
{
    enum float ahead = 14, farthest = 70;
    const level = ray.way.z < -0.02f && ray.from.z > 0 ? -ray.from.z / ray.way.z : ahead;
    return level < farthest ? level : ahead;
}

Quat turnOf(Vec3 degrees)
{
    const r = degrees * (PI / 180);
    return Quat.around(Vec3(0, 0, 1), r.z) * Quat.around(Vec3(0, 1, 0), r.y) * Quat.around(Vec3(1, 0, 0), r.x);
}

unittest // A wall 4 by a quarter with its middle at 1.1, 0.1: from -0.9 to -1 and from -0.025 to 0. Height 0.1 is nearer to 0
{
    const wall = Box(Vec3(-0.9f, -0.025f, 0.1f), Vec3(3.1f, 0.225f, 3.1f));
    const way = snapped(wall, null, Helps(true, true));
    assert(abs(way.x + 0.1f) < 1e-5f && abs(way.y - 0.025f) < 1e-5f && abs(way.z + 0.1f) < 1e-5f);
    assert(snapped(wall, null, Helps(true, true), 1).y == 0);
    assert(snapped(wall, null, Helps(false, false)) == Vec3(0, 0, 0));
}

unittest // Without the grid it goes against its neighbour, which ends at 0.13: 0.07 back. One far away draws nobody
{
    const one = Box(Vec3(0.2f, 0, 0), Vec3(1.2f, 1, 1)), beside = Box(Vec3(-2, 0, 0), Vec3(0.13f, 1, 1)), away = Box(Vec3(-2, 9, 0), Vec3(0.13f, 10, 1));
    assert(abs(snapped(one, [beside], Helps(false, true)).x + 0.07f) < 1e-5f);
    assert(snapped(one, [away], Helps(false, true)) == Vec3(0, 0, 0));
    assert(abs(snapped(one, [beside], Helps(true, true)).x + 0.07f) < 1e-5f);       // the grid would have been 0.05 the other way
    assert(abs(snapped(one, [beside], Helps(true, false)).x - 0.05f) < 1e-5f);
}

unittest // A quarter turn round 0 and twice the size: from 1, 0 to 0, 2. The angles come back as they were typed
{
    const one = turned(Piece(1, placingOf(Vec3(1, 0, 0), Quat.init, 1)), Vec3(0, 0, 0), Quat.around(Vec3(0, 0, 1), PI / 2), 2);
    assert(one.placing.at == [0, 200, 0] && one.placing.size == 200);
    const angles = anglesOf(turnOf(Vec3(10, -20, 75)));
    assert(length(angles - Vec3(10, -20, 75)) < 0.01f);
    assert(allowed([Piece(1, one.placing)], 100, 10, 1000) == 5);
}
