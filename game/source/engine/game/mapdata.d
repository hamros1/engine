/// A map as people write it, and the collision it becomes. Maps made in a modelling program will get their triangles there.
module engine.game.mapdata;

import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.game.collision : CollisionMap, Triangle, Water;
import engine.game.defs : MapId;
import engine.game.unit : Body;
import std.algorithm : max, min;
import std.math : cos, PI, sin;

/// Every map there is. The name of its row is also that of its folder, and only the number goes over the wire.
@Table("maps") struct MapDef
{
    @Key MapId id;
}

/// A ramp rises along its own x axis, from its floor to its full height.
enum SolidKind : ubyte { box, ramp, column }

@Table("map_solids") struct MapSolidDef
{
    @Key @Numbered uint id;
    SolidKind kind;
    Vec3 centre;            /// of its floor
    Vec3 size;              /// of a column: the width twice, then the height
    float turn = 0;         /// degrees, counter-clockwise
    bool letsSightThrough;
}

@Table("map_waters") struct MapWaterDef
{
    @Key @Numbered uint id;
    Vec3 low, high;
}

/// A named place. Rules and scripts use the name, never the numbers.
@Table("map_markers") struct MapMarkerDef
{
    @Key @Numbered uint id;
    @MaxLength(32) string name;
    Vec3 position;
    float facing = 0;       /// degrees
}

struct MapTables
{
    MapSolidDef[] solids;
    MapWaterDef[] waters;
    MapMarkerDef[] markers;
}

CollisionMap buildCollision(const MapTables map) @safe
{
    Triangle[] triangles;
    Water[] waters;
    float ground = float.infinity;
    foreach (ref solid; map.solids)
    {
        const small = isSmall(solid);
        if (!small && solid.kind != SolidKind.ramp)
            ground = min(ground, solid.centre.z + solid.size.z);
        const first = triangles.length;
        triangles ~= trianglesOf(solid, small);
        foreach (ref one; triangles[first .. $])
            one.yields = !isGround(solid);
    }
    foreach (ref water; map.waters)
        waters ~= Water(water.low, water.high);
    return new CollisionMap(triangles, waters, ground < float.infinity ? ground : -float.infinity);
}

/// Standing on the marker, looking where it points.
Body standingAt(const MapTables map, string name) @safe
{
    foreach (ref marker; map.markers)
        if (marker.name == name)
            return Body(marker.position, marker.facing * PI / 180);
    throw new Exception("the map has no marker " ~ name);
}

/// A pillar, a post, a beam or a low wall, also around the whole map: at most one of its sides is longer than 5 yards, ours. A ramp is ground.
/// Behind a low wall around a map the ground has to go on in the picture, for the camera may stand there.
bool isSmall(const ref MapSolidDef solid) pure nothrow @nogc @safe
{
    enum float most = 5;
    const wide = max(solid.size.x, solid.size.y), narrow = min(solid.size.x, solid.size.y);
    return solid.kind != SolidKind.ramp && max(narrow, min(wide, solid.size.z)) <= most;
}

/// As wide as this both ways one stands on it, or before it as before a hill. As with what is drawn (client.view.thinning), and as ours.
private bool isGround(const ref MapSolidDef solid) pure nothrow @nogc @safe
{
    return solid.kind == SolidKind.ramp || min(solid.size.x, solid.size.y) >= 16;
}

@safe unittest // the court's pillars and its walls, walls of 4 and 12 yards of the old crossing, and a house
{
    static bool small(float x, float y, float z, SolidKind kind = SolidKind.box)
    {
        MapSolidDef solid = {kind: kind, size: Vec3(x, y, z)};
        return isSmall(solid);
    }
    assert(small(3, 3, 8, SolidKind.column) && small(44, 1, 4) && small(1, 34, 4) && !small(44, 32, 1));
    assert(small(12, 1.5f, 4) && small(1.5f, 8, 4) && !small(1, 74, 12) && !small(120, 72, 1));
    assert(!small(10.6f, 7.6f, 3.7f) && !small(4, 4, 2, SolidKind.ramp));
    // The house is no ground, and neither is a wall round a map. The terrace of the village is, the ledge of the old crossing, and any ramp
    static bool ground(float x, float y, float z, SolidKind kind = SolidKind.box)
    {
        MapSolidDef solid = {kind: kind, size: Vec3(x, y, z)};
        return isGround(solid);
    }
    assert(!ground(10.6f, 7.6f, 3.7f) && !ground(41, 1.9f, 18) && ground(40, 72, 6) && ground(16, 72, 5) && ground(4, 4, 2, SolidKind.ramp));
}

private Triangle[] trianglesOf(const ref MapSolidDef solid, bool small) @safe
{
    const c = cos(solid.turn * PI / 180), s = sin(solid.turn * PI / 180);
    return trianglesOf(solid.kind, solid.size, !solid.letsSightThrough, (Vec3 p) => solid.centre + Vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z), small);
}

/// Of a shape with the middle of its floor at 0, each corner put where place says.
package Triangle[] trianglesOf(SolidKind kind, Vec3 size, bool blocksSight, scope Vec3 delegate(Vec3) @safe place, bool small = false) @safe
{
    const x = size.x / 2, y = size.y / 2, top = size.z;
    Vec3[] floor, roof;
    final switch (kind)
    {
        case SolidKind.box:
        case SolidKind.ramp:
            floor = [Vec3(-x, -y, 0), Vec3(x, -y, 0), Vec3(x, y, 0), Vec3(-x, y, 0)];
            const start = kind == SolidKind.ramp ? 0 : top;
            roof = [Vec3(-x, -y, start), Vec3(x, -y, top), Vec3(x, y, top), Vec3(-x, y, start)];
            break;
        case SolidKind.column:
            enum sides = 16;
            foreach (i; 0 .. sides)
            {
                const angle = 2 * PI * i / sides;
                floor ~= Vec3(x * cos(angle), y * sin(angle), 0);
                roof ~= floor[$ - 1] + Vec3(0, 0, top);
            }
            break;
    }
    Triangle[] triangles;
    void add(Vec3 a, Vec3 b, Vec3 c)
    {
        if (a != b && b != c && c != a)         // the low end of a ramp has no side
            triangles ~= Triangle(place(a), place(b), place(c), blocksSight, small);
    }

    foreach (i; 1 .. floor.length - 1)
    {
        add(floor[0], floor[i], floor[i + 1]);
        add(roof[0], roof[i], roof[i + 1]);
    }
    foreach (i; 0 .. floor.length)
    {
        const next = (i + 1) % floor.length;
        add(floor[i], floor[next], roof[next]);
        add(floor[i], roof[next], roof[i]);
    }
    return triangles;
}
