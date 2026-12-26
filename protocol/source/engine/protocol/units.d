/// The movement quantities shared by both ends of the wire.
module engine.protocol.units;

import engine.core.bytes : WireException;
import std.math : floor, isFinite, PI, PI_2;

private enum double fullTurn = 2 * PI;
private enum double halfPi = PI_2;
private enum angleSteps = 65_536;
private enum positionSteps = 32;

/// Radians, wrapped to a full turn and rounded to the nearest wire step.
ushort encodeFacing(double radians) pure @safe
{
    if (!isFinite(radians))
        throw new WireException("facing is not finite");
    const steps = radians % fullTurn * angleSteps / fullTurn;
    return cast(ushort) cast(int) floor(steps + 0.5);
}

double decodeFacing(ushort facing) pure nothrow @nogc @safe
{
    return facing * (fullTurn / angleSteps);
}

/// Pitch in radians. A quarter turn up is 127 and a quarter turn down is -127.
byte encodePitch(double radians) pure @safe
{
    if (!isFinite(radians) || radians < -halfPi || radians > halfPi)
        throw new WireException("pitch out of range");
    // To the nearest step, a half away from level. Phobos' round is not pure on Windows
    const steps = radians * byte.max / halfPi;
    return cast(byte) cast(int)(steps < 0 ? -floor(0.5 - steps) : floor(steps + 0.5));
}

double decodePitch(byte pitch) pure nothrow @nogc @safe
{
    return pitch * (halfPi / byte.max);
}

/// Relative to the area's origin, rounded to the nearest 1/32 yard within the represented span.
ushort[3] encodePosition(const float[3] position, const float[3] origin) pure @safe
{
    ushort[3] packed;
    foreach (i; 0 .. packed.length)
    {
        const steps = (cast(double) position[i] - origin[i]) * positionSteps;
        if (!isFinite(steps) || steps < 0 || steps >= ushort.max + 1)
            throw new WireException("mover position outside the area's quantized span");
        const nearest = cast(uint) floor(steps + 0.5);
        packed[i] = nearest > ushort.max ? ushort.max : cast(ushort) nearest;
    }
    return packed;
}

float[3] decodePosition(const ushort[3] position, const float[3] origin) pure nothrow @nogc @safe
{
    float[3] result;
    foreach (i; 0 .. result.length)
        result[i] = origin[i] + position[i] / cast(float) positionSteps;
    return result;
}
