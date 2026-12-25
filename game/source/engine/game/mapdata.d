/// A map as people write it, and the collision it becomes. Maps made in a modelling program will get their triangles there.
module engine.game.mapdata;

import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.game.collision : CollisionMap, Triangle, Water;
import engine.game.defs : MapId;
import engine.game.unit : Body;
import std.algorithm : max, min;
import std.math : abs, cos, PI, sin;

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
    const across = lengthOf(map.solids);
    foreach (ref solid; map.solids)
        triangles ~= trianglesOf(solid, isSmall(solid, across));
    foreach (ref water; map.waters)
        waters ~= Water(water.low, water.high);
    return new CollisionMap(triangles, waters);
}

/// Standing on the marker, looking where it points.
Body standingAt(const MapTables map, string name) @safe
{
    foreach (ref marker; map.markers)
        if (marker.name == name)
            return Body(marker.position, marker.facing * PI / 180);
    throw new Exception("the map has no marker " ~ name);
}

/// A pillar, a post, a beam or a low wall: at most one of its sides is longer than 5 yards, ours. A ramp is ground, and what is half as long as
/// the map or longer encloses it.
private bool isSmall(const ref MapSolidDef solid, float mapLength) pure nothrow @nogc @safe
{
    enum float most = 5;
    const wide = max(solid.size.x, solid.size.y), narrow = min(solid.size.x, solid.size.y);
    return solid.kind != SolidKind.ramp && max(narrow, min(wide, solid.size.z)) <= most && (wide <= most || wide < mapLength / 2);
}

@safe unittest // the court's pillars and its walls, a wall of 4 yards within the old crossing, and a house
{
    static bool small(float x, float y, float z, float mapLength, SolidKind kind = SolidKind.box)
    {
        MapSolidDef solid = {kind: kind, size: Vec3(x, y, z)};
        return isSmall(solid, mapLength);
    }
    assert(small(3, 3, 8, 34, SolidKind.column) && !small(44, 1, 4, 34) && !small(1, 34, 4, 34));
    assert(small(12, 1.5f, 4, 74) && small(1.5f, 8, 4, 74) && !small(1, 74, 12, 74) && !small(120, 72, 1, 74));
    assert(!small(10.6f, 7.6f, 3.7f, 100) && !small(4, 4, 2, 100, SolidKind.ramp));
}

/// The shorter side of what all solids cover.
private float lengthOf(const MapSolidDef[] solids) pure nothrow @nogc @safe
{
    auto low = Vec3(float.infinity, float.infinity, 0), high = Vec3(-float.infinity, -float.infinity, 0);
    foreach (ref solid; solids)
    {
        // turned or not
        const c = abs(cos(solid.turn * PI / 180)), s = abs(sin(solid.turn * PI / 180));
        const x = (solid.size.x * c + solid.size.y * s) / 2, y = (solid.size.x * s + solid.size.y * c) / 2;
        low = Vec3(min(low.x, solid.centre.x - x), min(low.y, solid.centre.y - y), 0);
        high = Vec3(max(high.x, solid.centre.x + x), max(high.y, solid.centre.y + y), 0);
    }
    return min(high.x - low.x, high.y - low.y);
}

private Triangle[] trianglesOf(const ref MapSolidDef solid, bool small) @safe
{
    const x = solid.size.x / 2, y = solid.size.y / 2, top = solid.size.z;
    Vec3[] floor, roof;
    final switch (solid.kind)
    {
        case SolidKind.box:
        case SolidKind.ramp:
            floor = [Vec3(-x, -y, 0), Vec3(x, -y, 0), Vec3(x, y, 0), Vec3(-x, y, 0)];
            const start = solid.kind == SolidKind.ramp ? 0 : top;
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
    const c = cos(solid.turn * PI / 180), s = sin(solid.turn * PI / 180);
    Vec3 place(Vec3 p) => solid.centre + Vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z);

    Triangle[] triangles;
    void add(Vec3 a, Vec3 b, Vec3 c)
    {
        if (a != b && b != c && c != a)         // the low end of a ramp has no side
            triangles ~= Triangle(place(a), place(b), place(c), !solid.letsSightThrough, small);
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
