/// Spreads the plates of those who stand close together far away, so that each can be read.
module engine.client.platespread;

import std.algorithm : clamp;
import std.math : abs;

private enum float wide = 120, tall = 32;       /// of the name and the bar with a little air, in the units of the plate's rows
private enum float most = 64;                   /// no plate goes further from its body than over two others. Ours

/// How much higher a plate goes to lie over those that have their places already, which are given from the lowest up. Two numbers each: across and up,
/// in the units of the plate's rows. WoW's plates that may not overlap look for the next free place, up first (SmartScreenRect.cpp); ours only go up,
/// and stay where they are if two others are not enough.
float overOthers(scope const float[2][] placed, float across, float up) pure nothrow @nogc @safe
{
    float now = up;
    foreach (again; 0 .. placed.length)
    {
        const last = now;
        foreach (ref one; placed)
            if (abs(across - one[0]) < wide && abs(now - one[1]) < tall - 0.01f)
                now = one[1] + tall;
        if (now == last)
            break;
    }
    return now - up <= most ? now - up : 0;
}

/// Near the camera they lie where they belong, as WoW's do: from 24 yards on they spread, from 32 on wholly. Ours.
float shareAt(float yards) pure nothrow @nogc @safe
{
    return clamp((yards - 24) / 8, 0.0f, 1.0f);
}

unittest // 10 units higher than another and 50 beside it, a plate goes up by 22. So does the third, by 54 over both, but the fourth would need 86
{
    assert(overOthers([[0, 100]], 50, 110) == 22);
    assert(overOthers([[0, 100], [50, 132]], 20, 110) == 54);
    assert(overOthers([[0, 100], [50, 132], [20, 164]], 20, 110) == 0);
    assert(overOthers([[0, 100]], 121, 110) == 0 && overOthers([[0, 100]], 0, 132) == 0 && overOthers(null, 0, 5) == 0);
    assert(shareAt(20) == 0 && shareAt(28) == 0.5f && shareAt(50) == 1);
}
