/// Finds corners of a shape that are at the same place, however many triangles meet there.
module engine.apps.studio.joining;

import engine.apps.studio.pile : Pile;
import engine.assets.model : Vertex;
import engine.core.math : Vec3;
import std.math : floor;

private struct Spot
{
    int[3] at;
    uint number;        /// from 1. 0: nothing is here
}

/// For each corner the sum of the normals of all that are at its place, to a five hundredth of a yard.
struct Joints
{
    private Pile!Spot spots;
    private Pile!uint which;
    private Pile!Vec3 sums;

pure nothrow @safe:

    void find(const(Vertex)[] corners)
    {
        size_t size = 16;
        while (size < corners.length * 2)
            size *= 2;
        spots.shrink(0);
        which.shrink(0);
        sums.shrink(0);
        auto spots = this.spots.extend(size);
        spots[] = Spot.init;
        foreach (ref corner; corners)
        {
            static int whole(float x) { return cast(int) floor(x * 500 + 0.5f); }
            const int[3] at = [whole(corner.position.x), whole(corner.position.y), whole(corner.position.z)];
            uint key = at[0] * 0x9E3779B1u ^ at[1] * 0x85EBCA77u ^ at[2] * 0xC2B2AE3Du;
            size_t place = (key ^ key >> 15) & (size - 1);
            while (spots[place].number && spots[place].at != at)
                place = (place + 1) & (size - 1);
            if (!spots[place].number)
            {
                sums ~= corner.normal;
                spots[place] = Spot(at, cast(uint) sums.length);
            }
            else
                sums[][spots[place].number - 1] += corner.normal;
            which ~= spots[place].number - 1;
        }
    }

    Vec3 opIndex(size_t corner) const @nogc { return sums[][which[][corner]]; }
}

unittest // two corners a thousandth apart are one place, and a third one a yard away is another. A second shape knows nothing of the first
{
    const up = Vec3(0, 0, 1), east = Vec3(1, 0, 0);
    Joints joints;
    joints.find([Vertex(Vec3(1, 2, 3), up), Vertex(Vec3(1, 3, 3), up), Vertex(Vec3(1.0005f, 2, 3), east)]);
    assert(joints[0] == Vec3(1, 0, 1) && joints[1] == up && joints[2] == Vec3(1, 0, 1));
    joints.find([Vertex(Vec3(1, 2, 3), east)]);
    assert(joints[0] == east);
}
