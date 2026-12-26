/// Finds corners of a shape that are at the same place, however many triangles meet there.
module engine.apps.studio.joining;

import engine.assets.model : Vertex;
import engine.core.math : Vec3;
import std.math : floor;

/// For each corner the sum of the normals of all that are at its place, to a five hundredth of a yard.
Vec3[] joined(const(Vertex)[] corners) pure nothrow @safe
{
    static struct Spot
    {
        int[3] at;
        uint number;        /// from 1. 0: nothing is here
    }

    size_t size = 16;
    while (size < corners.length * 2)
        size *= 2;
    auto spots = new Spot[size];
    auto which = new uint[corners.length];
    auto sums = new Vec3[corners.length];
    uint known;
    foreach (i, ref corner; corners)
    {
        static int whole(float x) { return cast(int) floor(x * 500 + 0.5f); }
        const int[3] at = [whole(corner.position.x), whole(corner.position.y), whole(corner.position.z)];
        uint key = at[0] * 0x9E3779B1u ^ at[1] * 0x85EBCA77u ^ at[2] * 0xC2B2AE3Du;
        size_t place = (key ^ key >> 15) & (size - 1);
        while (spots[place].number && spots[place].at != at)
            place = (place + 1) & (size - 1);
        if (!spots[place].number)
        {
            spots[place] = Spot(at, ++known);
            sums[known - 1] = corner.normal;
        }
        else
            sums[spots[place].number - 1] = sums[spots[place].number - 1] + corner.normal;
        which[i] = spots[place].number - 1;
    }
    auto all = new Vec3[corners.length];
    foreach (i, number; which)
        all[i] = sums[number];
    return all;
}

unittest // two corners a thousandth apart are one place, and a third one a yard away is another
{
    const up = Vec3(0, 0, 1), east = Vec3(1, 0, 0);
    assert(joined([Vertex(Vec3(1, 2, 3), up), Vertex(Vec3(1, 3, 3), up), Vertex(Vec3(1.0005f, 2, 3), east)]) == [Vec3(1, 0, 1), up, Vec3(1, 0, 1)]);
}
