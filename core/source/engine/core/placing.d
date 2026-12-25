/// How something stands that somebody has built, in whole numbers. The rules, the saving and both ends of the wire reckon with these, so that all of them come to the same place.
module engine.core.placing;

import engine.core.math : dot, Mat4, normalized, Quat, Vec3, Vec4;
import std.algorithm : clamp;
import std.math : floor;

/// Where, how turned and how large. All parts of the turning are 0 for what stands upright.
struct Placing
{
    int[3] at;                  /// in hundredths of a yard
    /// The axis of the turning times the tangent of a quarter of its angle, in 32767ths: a quaternion's x, y and z, each through 1 + w. Unlike x, y and z alone
    /// they are equally fine for every angle, and any three numbers are a turning.
    short[3] turn;
    ushort size = 100;          /// in hundredths of its own size
}

/// One thing that somebody has placed. Whole eights of bytes: ARCHITECTURE.md, section 4.
align(8) struct Piece
{
    uint thing;                 /// its number in `world_things`
    Placing placing;
    ubyte colour;               /// which of those of the mood, from 0
    bool solid = true;          /// nobody walks through it
}

/// Numbers count from 1 in each world, and none is given twice.
struct NumberedPiece
{
    uint number;
    Piece piece;
}

private enum float hundred = 100, turnUnit = short.max;

/// Limits of the wire. What a world allows is a row.
private enum float farthest = 1e7f;

pure nothrow @nogc @safe:

Vec3 positionOf(const Placing placing)
{
    return Vec3(placing.at[0] / hundred, placing.at[1] / hundred, placing.at[2] / hundred);
}

float scaleOf(const Placing placing)
{
    return placing.size / hundred;
}

/// Only sums, products and one quotient, which come out the same on every machine.
Quat rotationOf(const Placing placing)
{
    const p = Vec3(placing.turn[0] / turnUnit, placing.turn[1] / turnUnit, placing.turn[2] / turnUnit);
    const square = dot(p, p), share = 1 / (1 + square);
    return Quat(2 * p.x * share, 2 * p.y * share, 2 * p.z * share, (1 - square) * share);
}

/// From the piece's own space into the world: made larger, then turned, then moved.
Mat4 matrixOf(const Placing placing)
{
    const s = scaleOf(placing);
    return Mat4.transform(positionOf(placing), rotationOf(placing), Vec3(s, s, s));
}

/// The nearest that can be written. What is too far away or not a number ends at a limit, which no world allows.
Placing placingOf(Vec3 position, Quat rotation, float scale)
{
    Placing placing;
    placing.at = [whole(position.x), whole(position.y), whole(position.z)];
    auto q = normalized(Vec4(rotation.tupleof), Vec4(0, 0, 0, 1));
    if (q.w < -5e-5f)               // beside half a turn rounding may lead to either side of 0, and what was read must be written as it was
        q = q * -1;                 // the same turning the other way round
    const share = turnUnit / (1 + q.w);
    static short part(float v) { return cast(short) rounded(clamp(v, -turnUnit, turnUnit)); }
    placing.turn = [part(q.x * share), part(q.y * share), part(q.z * share)];
    placing.size = cast(ushort) rounded(scale == scale ? clamp(scale * hundred, 0, ushort.max) : 0);
    return placing;
}

private int rounded(double v)
{
    return cast(int) floor(v + 0.5);
}

private int whole(float yards)
{
    return rounded(yards == yards ? clamp(yards * hundred, -farthest, farthest) : farthest);
}

version (unittest) private bool near(Vec3 a, Vec3 b, float most)
{
    return dot(a - b, a - b) <= most * most;
}

unittest // worked out by hand: a quarter turn about z is tan 22.5° = 0.414214, times 32767 = 13572.5; half a turn is 1
{
    import std.math : abs, PI, PI_2;

    const z = Vec3(0, 0, 1), x = Vec3(1, 0, 0);
    const quarter = placingOf(Vec3(1.25f, -2, 0.004f), Quat.around(z, PI_2), 1.5f);
    assert(quarter.at == [125, -200, 0] && quarter.turn[0 .. 2] == [0, 0] && abs(quarter.turn[2] - 13_572) <= 1 && quarter.size == 150);
    assert(placingOf(Vec3.init, Quat.around(z, PI), 1).turn == [0, 0, short.max]);
    assert(near(matrixOf(quarter).transformPoint(x * 2), Vec3(1.25f, 1, 0), 2e-4f));
    assert(matrixOf(Placing.init) == Mat4.init);
    const half = Placing([0, 0, 0], [0, 0, short.max]);
    assert(rotationOf(half).tupleof == Quat(0, 0, 1, 0).tupleof);
}

unittest // written and read again it is the same number, and a turning is right to a hundredth of a degree, also just beside half a turn
{
    import std.math : PI;

    foreach (i; 0 .. 360)
        foreach (axis; [Vec3(0, 0, 1), Vec3(0, 1, 0), Vec3(1, 0, 0), Vec3(0.6f, 0, 0.8f), Vec3(0.48f, -0.6f, 0.64f)])
        {
            const turning = Quat.around(axis, i * (PI / 180));
            const placing = placingOf(Vec3(i, 0, 0), turning, 1);
            assert(placingOf(positionOf(placing), rotationOf(placing), scaleOf(placing)) == placing);
            foreach (v; [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(0, 0, 1)])
                assert(near(rotationOf(placing).rotate(v), turning.rotate(v), 0.01f * PI / 180));
        }
}

unittest // what a wrong number becomes is a place and a size that no world allows
{
    const wrong = placingOf(Vec3(float.nan, float.infinity, -float.infinity), Quat(float.nan, 0, 0, 1), float.nan);
    assert(wrong.at == [10_000_000, 10_000_000, -10_000_000] && wrong.size == 0);
}
