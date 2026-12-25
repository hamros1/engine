/// Spreads the plates of those who stand close together far away, so that each can be read.
module engine.client.platespread;

import std.algorithm : clamp;
import std.math : abs;

private enum float wide = 120, tall = 32;       /// of the name and the bar with a little air, in the units of the plate's rows
private enum float most = 64;                   /// no plate goes further from its body than over two others as large. Ours

/// How much higher a plate goes to lie over those that have their places already, which are given from the lowest up. Three numbers each: across, up and
/// how large it is, the first two in the units of the plate's rows. WoW's plates that may not overlap look for the next free place, up first (SmartScreenRect.cpp); ours only go up,
/// and stay where they are if two others are not enough.
float overOthers(scope const float[3][] placed, float across, float up, float size) pure nothrow @nogc @safe
{
    float now = up;
    foreach (again; 0 .. placed.length)
    {
        const last = now;
        foreach (ref one; placed)
            if (abs(across - one[0]) < wide * (size + one[2]) / 2 && now < one[1] + tall * one[2] - 0.01f && one[1] < now + tall * size - 0.01f)
                now = one[1] + tall * one[2];
        if (now == last)
            break;
    }
    return now - up <= most * size ? now - up : 0;
}

/// Near the camera they lie where they belong, as WoW's do: from 24 yards on they spread, from 32 on wholly. Ours.
float shareAt(float yards) pure nothrow @nogc @safe
{
    return clamp((yards - 24) / 8, 0.0f, 1.0f);
}

unittest // 10 units higher than another and 50 beside it, a plate goes up by 22. So does the third, by 54 over both, but the fourth would need 86
{
    assert(overOthers([[0, 100, 1]], 50, 110, 1) == 22);
    assert(overOthers([[0, 100, 1], [50, 132, 1]], 20, 110, 1) == 54);
    assert(overOthers([[0, 100, 1], [50, 132, 1], [20, 164, 1]], 20, 110, 1) == 0);
    assert(overOthers([[0, 100, 1]], 121, 110, 1) == 0 && overOthers([[0, 100, 1]], 0, 132, 1) == 0 && overOthers(null, 0, 5, 1) == 0);
    assert(shareAt(20) == 0 && shareAt(28) == 0.5f && shareAt(50) == 1);
}

unittest // At 7 tenths of the size a plate is 84 wide and 22.4 high, and goes up by 44.8 at most. Beside a whole one 102 are enough
{
    static bool near(float a, float b) => abs(a - b) < 0.001f;
    assert(near(overOthers([[0, 100, 0.7f]], 50, 110, 0.7f), 12.4f) && overOthers([[0, 100, 0.7f]], 85, 110, 0.7f) == 0);
    assert(near(overOthers([[0, 100, 0.7f], [0, 122.4f, 0.7f]], 0, 100.5f, 0.7f), 44.3f) && overOthers([[0, 100, 0.7f], [0, 122.4f, 0.7f]], 0, 99.9f, 0.7f) == 0);
    assert(overOthers([[0, 100, 1]], 101, 110, 0.7f) == 22 && overOthers([[0, 100, 1]], 103, 110, 0.7f) == 0);
}
