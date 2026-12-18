/// What lies on the ground under a unit.
module engine.client.view.marks;

import engine.core.math : Vec3, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.game.collision : CollisionMap;
import engine.scene.frame : AssetId, GroundMark;
import std.math : sqrt;

enum MarkUse : ubyte { target }

@Table("marks") struct MarkDef
{
    @Key @Numbered uint id;
    MarkUse use;
    @MaxLength(80) string picture;
}

/// WoW's size of the circle under a unit, from the width and depth of its box. Unit_C.cpp:8403
float circleRadius(float wide, float deep, float scale) pure nothrow @nogc @safe
{
    if (wide == 0 && deep == 0)
        return 1.2f;
    const half = sqrt(wide * wide + deep * deep) / 2 * scale;
    const radius = sqrt(half) + (half > 5 ? (half - 5) * (half - 5) * 0.06f : 0);
    return radius > 10 ? 10 : radius;
}

GroundMark markUnder(const CollisionMap map, Vec3 feet, float radius, Vec4 colour, AssetId picture) pure nothrow @safe
{
    GroundMark mark = {centre: feet, radius: radius, colour: colour, picture: picture};
    const reach = Vec3(radius, radius, radius);
    Vec3[] corners;
    foreach (ref triangle; map.within(feet - reach, feet + reach))
        corners ~= [triangle.a, triangle.b, triangle.c];
    mark.corners = corners;
    return mark;
}

@safe unittest // a human man's box is 0.945 by 1.080 yards; a huge one stops at 10, and without a box it is 1.2
{
    import std.math : abs;

    assert(abs(circleRadius(0.945, 1.080, 1) - 0.8471) < 1e-3);
    assert(abs(circleRadius(12, 16, 1) - (sqrt(10f) + 1.5)) < 1e-5 && circleRadius(60, 80, 1) == 10 && circleRadius(0, 0, 1) == 1.2f);
}
