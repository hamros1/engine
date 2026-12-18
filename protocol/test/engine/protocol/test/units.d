module engine.protocol.test.units;

import engine.core.bytes : WireException;
import engine.protocol.units;
import std.exception : assertThrown;
import std.math : PI, PI_2;

@safe pure unittest
{
    enum double pi = PI, straightUp = PI_2;
    assert(encodeFacing(0.0) == 0);
    assert(encodeFacing(straightUp) == 16_384);
    assert(encodeFacing(-straightUp) == 49_152);
    assert(encodeFacing(2 * pi) == 0);
    assert(decodeFacing(32_768) == pi);
    assert(decodeFacing(16_384) == straightUp);
    assertThrown!WireException(encodeFacing(double.infinity));

    assert(encodePitch(straightUp) == 127 && encodePitch(-straightUp) == -127);
    assert(decodePitch(0) == 0 && decodePitch(127) == straightUp);
    assert(encodePitch(straightUp / 2) == 64 && encodePitch(-straightUp / 2) == -64);
    assertThrown!WireException(encodePitch(pi));

    const float[3] origin = [-10.0f, 20.0f, 3.0f];
    assert(encodePosition([-9.5f, 20.015625f, 5.0f], origin) == [16, 1, 64]);
    assert(decodePosition([16, 1, 64], origin) == [-9.5f, 20.03125f, 5.0f]);
    assert(encodePosition([2037.9921875f, 20.0f, 3.0f], origin) == [65_535, 0, 0]);
    assertThrown!WireException(encodePosition([2038.0f, 20.0f, 3.0f], origin));
    assertThrown!WireException(encodePosition([-10.5f, 20.0f, 3.0f], origin));
}
