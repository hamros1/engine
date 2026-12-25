/// What of a built world lies under the pointer, and how much room each piece takes.
module engine.client.builder.picking;

import engine.core.math;
import engine.core.placing : matrixOf, NumberedPiece, Piece, positionOf, rotationOf, scaleOf;
import engine.game.collision : CollisionMap, Triangle;
import engine.game.mapdata : SolidKind;
import engine.game.worldrows : WorldTables;
import std.algorithm : max, min;
import std.math : abs, cos, PI, sin;

struct Ray
{
    Vec3 from, way;                 /// way is one yard long

    Vec3 at(float far) const { return from + way * far; }
}

/// What a ray meets first. Number 0 is the ground.
struct Hit
{
    float far = float.infinity;
    Vec3 normal;                    /// towards whoever looks
    uint number;

    bool opCast(T : bool)() const { return far < float.infinity; }
}

/// Lists of it are made, so nothing odd stands at its end: ARCHITECTURE.md, P8.
struct Box
{
    align(8) Vec3 low = Vec3(float.infinity, float.infinity, float.infinity), high = Vec3(-float.infinity, -float.infinity, -float.infinity);

    void add(Vec3 p)
    {
        low = Vec3(min(low.x, p.x), min(low.y, p.y), min(low.z, p.z));
        high = Vec3(max(high.x, p.x), max(high.y, p.y), max(high.z, p.z));
    }

    void add(const Box other)
    {
        add(other.low);
        add(other.high);
    }

    Vec3 middle() const { return (low + high) * 0.5f; }
    Vec3 size() const { return high - low; }
    bool meets(const Box o) const { return low.x <= o.high.x && high.x >= o.low.x && low.y <= o.high.y && high.y >= o.low.y && low.z <= o.high.z && high.z >= o.low.z; }
}

/// The room of each thing: what is solid of it can be clicked, or, where nothing is, the box about it.
final class Room
{
    private static struct Thing
    {
        Vec3 size;
        const(Triangle)[] triangles;
    }

    private Thing[uint] things;

    this(const WorldTables rows)
    {
        foreach (ref row; rows.things)
        {
            Thing thing = {size: row.size};
            foreach (ref solid; rows.solids)
                if (solid.thing == row.id)
                {
                    const c = cos(solid.turn * PI / 180), s = sin(solid.turn * PI / 180);
                    thing.triangles ~= sidesOf(solid.kind, solid.size, (Vec3 p) => solid.centre + Vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z));
                }
            if (!thing.triangles.length)
                thing.triangles = sidesOf(SolidKind.box, row.size, (Vec3 p) => p);
            things[row.id.value] = thing;
        }
    }

    Vec3 sizeOf(uint thing) const { return things[thing].size; }

    /// Its eight corners in the world: first the floor, all around, then the same over it.
    Vec3[8] cornersOf(const Piece piece) const
    {
        const half = things[piece.thing].size * 0.5f, place = matrixOf(piece.placing);
        Vec3[8] all;
        foreach (i, ref corner; all)
            corner = place.transformPoint(Vec3((i + 1) % 4 < 2 ? -half.x : half.x, i % 4 < 2 ? -half.y : half.y, i < 4 ? 0 : half.z * 2));
        return all;
    }

    Box boxOf(const Piece piece) const
    {
        Box box;
        foreach (corner; cornersOf(piece))
            box.add(corner);
        return box;
    }

    Box boxOf(const Piece[] group) const
    {
        Box box;
        foreach (ref piece; group)
            box.add(boxOf(piece));
        return box;
    }

    /// The nearest that it meets, or what was found before when that is nearer.
    void look(const Ray ray, const NumberedPiece one, ref Hit best) const
    {
        const size = scaleOf(one.piece.placing), reach = length(things[one.piece.thing].size) * size, there = positionOf(one.piece.placing) - ray.from;
        const along = dot(there, ray.way);
        if (along + reach < 0 || along - reach > best.far || lengthSquared(there - ray.way * along) > reach * reach)
            return;
        const back = rotationOf(one.piece.placing).inverse;
        const own = Ray(back.rotate(there * -1) * (1 / size), back.rotate(ray.way));
        foreach (ref t; things[one.piece.thing].triangles)
        {
            const far = meets(own, t) * size;
            if (far < best.far)
                best = Hit(far, rotationOf(one.piece.placing).rotate(facing(t, own.way)), one.number);
        }
    }
}

/// So far along the ray, or infinity.
float meets(const Ray ray, const ref Triangle t)
{
    const ab = t.b - t.a, ac = t.c - t.a, p = cross(ray.way, ac);
    const flat = dot(ab, p);
    if (abs(flat) < 1e-9f)
        return float.infinity;
    const from = ray.from - t.a, u = dot(from, p) / flat;
    if (u < -1e-5f || u > 1 + 1e-5f)
        return float.infinity;
    const q = cross(from, ab), v = dot(ray.way, q) / flat;
    if (v < -1e-5f || u + v > 1 + 1e-5f)
        return float.infinity;
    const far = dot(ac, q) / flat;
    return far > 1e-3f ? far : float.infinity;
}

Vec3 facing(const ref Triangle t, Vec3 way)
{
    const n = normalized(cross(t.b - t.a, t.c - t.a));
    return dot(n, way) > 0 ? n * -1 : n;
}

/// The ground of the map itself.
void look(const CollisionMap ground, const Ray ray, ref Hit best)
{
    enum float farthest = 400;
    const end = ray.at(min(best.far, farthest));
    Box box;
    box.add(ray.from);
    box.add(end);
    foreach (ref t; ground.within(box.low, box.high))
    {
        const far = meets(ray, t);
        if (far < best.far)
            best = Hit(far, facing(t, ray.way), 0);
    }
}

private const(Triangle)[] sidesOf(SolidKind kind, Vec3 size, scope Vec3 delegate(Vec3) place)
{
    const x = size.x / 2, y = size.y / 2, top = size.z;
    Vec3[] floor, roof;
    if (kind == SolidKind.column)
        foreach (i; 0 .. 12)
        {
            const a = 2 * PI * i / 12;
            floor ~= Vec3(x * cos(a), y * sin(a), 0);
            roof ~= floor[$ - 1] + Vec3(0, 0, top);
        }
    else
    {
        const start = kind == SolidKind.ramp ? 0 : top;
        floor = [Vec3(-x, -y, 0), Vec3(x, -y, 0), Vec3(x, y, 0), Vec3(-x, y, 0)];
        roof = [Vec3(-x, -y, start), Vec3(x, -y, top), Vec3(x, y, top), Vec3(-x, y, start)];
    }
    Triangle[] all;
    foreach (i; 0 .. floor.length)
    {
        const next = (i + 1) % floor.length;
        all ~= [Triangle(place(floor[i]), place(floor[next]), place(roof[next])), Triangle(place(floor[i]), place(roof[next]), place(roof[i]))];
        if (i > 1)
            all ~= [Triangle(place(floor[0]), place(floor[i - 1]), place(floor[i])), Triangle(place(roof[0]), place(roof[i - 1]), place(roof[i]))];
    }
    return all;
}

unittest // a yard above the middle of a triangle two yards wide
{
    const t = Triangle(Vec3(-1, -1, 0), Vec3(1, -1, 0), Vec3(0, 1, 0));
    assert(abs(meets(Ray(Vec3(0, 0, 1), Vec3(0, 0, -1)), t) - 1) < 1e-6f);
    assert(meets(Ray(Vec3(2, 0, 1), Vec3(0, 0, -1)), t) == float.infinity && meets(Ray(Vec3(0, 0, 1), Vec3(0, 0, 1)), t) == float.infinity);
    assert(facing(t, Vec3(0, 0, -1)) == Vec3(0, 0, 1));
}

unittest // half a yard thick and 2 long, twice its size, 10 yards off: met at 9.5, and its corners are 2 yards from its middle
{
    import engine.core.placing : placingOf;
    import engine.game.worldrows : ThingId, WorldThingDef;

    WorldTables rows = {things: [WorldThingDef(ThingId(1), size: Vec3(2, 0.5f, 1))]};
    const room = new Room(rows);
    const one = NumberedPiece(7, Piece(1, placingOf(Vec3(0, 10, 0), Quat.init, 2)));
    Hit hit;
    room.look(Ray(Vec3(0, 0, 1), Vec3(0, 1, 0)), one, hit);
    assert(hit.number == 7 && abs(hit.far - 9.5f) < 1e-4f && abs(hit.normal.y + 1) < 1e-4f);
    const box = room.boxOf(one.piece);
    assert(abs(box.low.x + 2) < 1e-4f && abs(box.high.y - 10.5f) < 1e-4f && abs(box.high.z - 2) < 1e-4f);
    foreach (i, corner; room.cornersOf(one.piece))
        assert(length(corner - room.cornersOf(one.piece)[i / 4 * 4 + (i + 1) % 4]) > 0.9f);
}
