/// Vectors, rotations and transforms in a right-handed space.
module engine.core.math;

import std.math : cos, sin, sqrt;

alias Vec2 = Vector!2;
alias Vec3 = Vector!3;
alias Vec4 = Vector!4;

struct Vector(int size)
if (size >= 2 && size <= 4)
{
    float x = 0, y = 0;
    static if (size > 2)
        float z = 0;
    static if (size > 3)
        float w = 0;

pure nothrow @nogc @safe:

    Vector opUnary(string op : "-")() const
    {
        return this * -1;
    }

    Vector opBinary(string op)(Vector other) const
    if (op == "+" || op == "-")
    {
        static if (size == 2)
            return Vector(mixin("x" ~ op ~ "other.x"), mixin("y" ~ op ~ "other.y"));
        else static if (size == 3)
            return Vector(mixin("x" ~ op ~ "other.x"), mixin("y" ~ op ~ "other.y"), mixin("z" ~ op ~ "other.z"));
        else
            return Vector(mixin("x" ~ op ~ "other.x"), mixin("y" ~ op ~ "other.y"), mixin("z" ~ op ~ "other.z"), mixin("w" ~ op ~ "other.w"));
    }

    Vector opBinary(string op)(float factor) const
    if (op == "*" || op == "/")
    {
        static if (size == 2)
            return Vector(mixin("x" ~ op ~ "factor"), mixin("y" ~ op ~ "factor"));
        else static if (size == 3)
            return Vector(mixin("x" ~ op ~ "factor"), mixin("y" ~ op ~ "factor"), mixin("z" ~ op ~ "factor"));
        else
            return Vector(mixin("x" ~ op ~ "factor"), mixin("y" ~ op ~ "factor"), mixin("z" ~ op ~ "factor"), mixin("w" ~ op ~ "factor"));
    }

    Vector opBinaryRight(string op : "*")(float factor) const
    {
        return this * factor;
    }

    ref Vector opOpAssign(string op, T)(T other) return
    {
        this = mixin("this " ~ op ~ " other");
        return this;
    }
}

pure nothrow @nogc @safe:

float dot(int size)(Vector!size a, Vector!size b)
{
    float sum = 0;                          // one step after the other: a root of the whole expression would be of a sum that is not rounded
    static foreach (i; 0 .. size)
        sum += a.tupleof[i] * b.tupleof[i];
    return sum;
}

float lengthSquared(int size)(Vector!size v)
{
    return dot(v, v);
}

float length(int size)(Vector!size v)
{
    return sqrt(dot(v, v));
}

/// The fallback is returned for a vector too short to have a direction.
Vector!size normalized(int size)(Vector!size v, Vector!size fallback = Vector!size.init)
{
    // Number by number: a vector that is chosen or returned whole is written in small pieces and read in large ones, and the processor waits ten times as long.
    const l = length(v);
    const isLong = l > 1e-12f;
    Vector!size result = void;
    static foreach (i; 0 .. size)
        result.tupleof[i] = isLong ? v.tupleof[i] / l : fallback.tupleof[i];
    return result;
}

Vec3 cross(Vec3 a, Vec3 b)
{
    return Vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}

/// Also between vectors. The end is exact when t is 1.
T lerp(T)(T from, T to, float t)
{
    return from * (1 - t) + to * t;
}

/// A rotation. Must have length 1.
struct Quat
{
    float x = 0, y = 0, z = 0, w = 1;

pure nothrow @nogc @safe:

    /// The axis must have length 1. Counter-clockwise when looking against the axis.
    static Quat around(Vec3 axis, float radians)
    {
        const s = sin(radians / 2);
        return Quat(axis.x * s, axis.y * s, axis.z * s, cos(radians / 2));
    }

    /// First the right rotation, then this one, as with matrices.
    Quat opBinary(string op : "*")(Quat r) const
    {
        return Quat(
            w * r.x + x * r.w + y * r.z - z * r.y,
            w * r.y - x * r.z + y * r.w + z * r.x,
            w * r.z + x * r.y - y * r.x + z * r.w,
            w * r.w - x * r.x - y * r.y - z * r.z);
    }

    Quat inverse() const
    {
        return Quat(-x, -y, -z, w);
    }

    Vec3 rotate(Vec3 v) const
    {
        const axis = Vec3(x, y, z);
        const t = cross(axis, v) * 2;
        return v + t * w + cross(axis, t);
    }
}

/// Between two rotations, the short way round.
Quat nlerp(Quat a, Quat b, float t)
{
    Quat result = void;
    turnBetween(a, b, t, result);
    return result;
}

/// The same into its place, for whoever has hundreds of them: see normalized.
void turnBetween(const ref Quat a, const ref Quat b, float t, ref Quat result)
{
    float along = 0;
    static foreach (i; 0 .. 4)
        along += a.tupleof[i] * b.tupleof[i];
    const sign = along < 0 ? -1.0f : 1.0f, rest = 1 - t;
    float[4] mixed = void;
    float sum = 0;
    static foreach (i; 0 .. 4)
    {
        mixed[i] = a.tupleof[i] * rest + b.tupleof[i] * sign * t;
        sum += mixed[i] * mixed[i];
    }
    const l = sqrt(sum);
    const isLong = l > 1e-12f;
    static foreach (i; 0 .. 4)
        result.tupleof[i] = isLong ? mixed[i] / l : i == 3;
}

/// Column-major, for column vectors, as OpenGL expects. The default is the identity.
struct Mat4
{
    float[16] m = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];

pure nothrow @nogc @safe:

    float at(int row, int column) const
    {
        return m[column * 4 + row];
    }

    /// Scales, then rotates, then moves.
    static Mat4 transform(Vec3 position, Quat rotation = Quat.init, Vec3 scale = Vec3(1, 1, 1))
    {
        const a = rotation.rotate(Vec3(scale.x, 0, 0));
        const b = rotation.rotate(Vec3(0, scale.y, 0));
        const c = rotation.rotate(Vec3(0, 0, scale.z));
        Mat4 result = void;
        static foreach (i; 0 .. 3)
        {
            result.m[i] = a.tupleof[i];
            result.m[4 + i] = b.tupleof[i];
            result.m[8 + i] = c.tupleof[i];
            result.m[12 + i] = position.tupleof[i];
            result.m[4 * i + 3] = 0;
        }
        result.m[15] = 1;
        return result;
    }

    /// Written out: hundreds of bones ask for it in every picture.
    Mat4 opBinary(string op : "*")(const auto ref Mat4 right) const
    {
        Mat4 result = void;
        static foreach (column; 0 .. 4)
            static foreach (row; 0 .. 4)
                result.m[column * 4 + row] = m[row] * right.m[column * 4] + m[4 + row] * right.m[column * 4 + 1] + m[8 + row] * right.m[column * 4 + 2]
                    + m[12 + row] * right.m[column * 4 + 3];
        return result;
    }

    /// The same as this * transform(by): first a move, then this.
    Mat4 after(Vec3 by) const
    {
        Mat4 result = this;
        static foreach (row; 0 .. 4)
            result.m[12 + row] = m[row] * by.x + m[4 + row] * by.y + m[8 + row] * by.z + m[12 + row];
        return result;
    }

    Vec4 opBinary(string op : "*")(Vec4 v) const
    {
        Vec4 result;
        static foreach (row; 0 .. 4)
            result.tupleof[row] = at(row, 0) * v.x + at(row, 1) * v.y + at(row, 2) * v.z + at(row, 3) * v.w;
        return result;
    }

    /// For matrices without perspective.
    Vec3 transformPoint(Vec3 p) const
    {
        Vec3 result = void;
        static foreach (row; 0 .. 3)
            result.tupleof[row] = m[row] * p.x + m[4 + row] * p.y + m[8 + row] * p.z + m[12 + row];
        return result;
    }
}

version (unittest) private bool near(T)(T a, T b)
{
    static foreach (i; 0 .. T.tupleof.length)
        if (a.tupleof[i] - b.tupleof[i] > 1e-5f || b.tupleof[i] - a.tupleof[i] > 1e-5f)
            return false;
    return true;
}

unittest
{
    const a = Vec3(1, 2, 3);
    assert(a + a == 2 * a && a - a == Vec3.init && -a == a * -1 && a / 2 == Vec3(0.5, 1, 1.5));
    Vec3 b = a;
    b += a;
    b *= 2;
    assert(b == Vec3(4, 8, 12));
    assert(dot(a, b) == 56 && length(Vec2(3, 4)) == 5 && lengthSquared(Vec2(3, 4)) == 25);
    assert(normalized(Vec3(0, 0, 9)) == Vec3(0, 0, 1));
    assert(normalized(Vec3.init) == Vec3.init && normalized(Vec3.init, Vec3(1, 0, 0)) == Vec3(1, 0, 0));
    assert(lerp(a, b, 0) == a && lerp(a, b, 1) == b);
    static assert(!__traits(compiles, Vec2(1, 2) + Vec3(1, 2, 3)));
}

unittest // right-handed: x cross y is z, and a quarter turn around z takes x to y
{
    const x = Vec3(1, 0, 0), y = Vec3(0, 1, 0), z = Vec3(0, 0, 1);
    assert(cross(x, y) == z);

    import std.math : PI_2;

    const aroundZ = Quat.around(z, PI_2), aroundX = Quat.around(x, PI_2);
    assert(near(aroundZ.rotate(x), y));
    assert(near((aroundX * aroundZ).rotate(x), aroundX.rotate(aroundZ.rotate(x))));
    assert(near((aroundX * aroundZ).rotate(x), z));
    assert(near(aroundZ.inverse.rotate(y), x));
}

unittest
{
    import std.math : PI_2, PI_4;

    const z = Vec3(0, 0, 1);
    const turn = Quat.around(z, PI_2);
    assert(near(nlerp(Quat.init, turn, 0.5f), Quat.around(z, PI_4)));
    const same = Quat(-turn.x, -turn.y, -turn.z, -turn.w);
    assert(near(nlerp(turn, same, 0.5f), turn));
}

unittest
{
    import std.math : PI_2;

    const place = Mat4.transform(Vec3(10, 0, 0), Quat.around(Vec3(0, 0, 1), PI_2), Vec3(2, 2, 2));
    assert(near(place.transformPoint(Vec3(1, 0, 0)), Vec3(10, 2, 0)));
    const move = Mat4.transform(Vec3(0, 0, 5));
    assert(near((move * place).transformPoint(Vec3(1, 0, 0)), move.transformPoint(place.transformPoint(Vec3(1, 0, 0)))));
    assert(place.after(Vec3(3, 4, 5)) == place * Mat4.transform(Vec3(3, 4, 5)));
    assert(Mat4.init * Vec4(1, 2, 3, 4) == Vec4(1, 2, 3, 4));
}
