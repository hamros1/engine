/// Painting things away. The thing under the hand goes, and with a stroke also what is beside it under the brush, if one sees it at that moment and it stands on the same
/// storey. It takes only the group of the thing on which one began, so that a thinner wood does no harm to the house beside it. All ours.
module engine.client.builder.eraser;

import engine.client.builder.picking : Hit, Ray, Room;
import engine.core.math : length, Vec3;
import engine.core.placing : NumberedPiece, Piece, positionOf, rotationOf, scaleOf;
import engine.game.worldrows : ThingGroup;
import std.algorithm : canFind, clamp, max, min;
import std.math : abs, sqrt;

struct Eraser
{
    private enum float above = 2, below = 1;        // yards from the foot of the storey to that of a thing on it. A wall is 3 high, so the next floor is not of it
    private enum float thin = 0.5f, broad = 1;      // what is lower than the one and nowhere narrower than the other is a floor

    ThingGroup group;
    uint[] goes;                    /// numbers, in the order in which the hand met them
    float storey = 0;               /// how high its floor is

    /// All that it has to ask.
    static struct Asks
    {
        const(NumberedPiece)[] pieces;
        const Room room;
        ThingGroup delegate(uint thing) groupOf;
        Hit delegate(const Ray) meets;
        size_t most;                /// so many go at once
    }

    void begin(ThingGroup group, uint first, float storey)
    {
        this = Eraser(group, [first], storey);
    }

    /// The hand is there. Ray: the look through it, and pointed: what that meets first.
    void go(const Ray ray, Vec3 hand, uint pointed, float brush, scope const ref Asks asks)
    {
        foreach (ref one; asks.pieces)
        {
            if (goes.length >= asks.most)
                return;
            if (asks.groupOf(one.piece.thing) != group || !isOfStorey(one.piece) || goes.canFind(one.number))
                continue;
            if (one.number == pointed || !isFloor(asks.room.sizeOf(one.piece.thing), scaleOf(one.piece.placing)) && sees(ray.from, hand, brush / 2, one, asks))
                goes ~= one.number;
        }
    }

    private bool isOfStorey(const Piece piece) const
    {
        const up = positionOf(piece.placing).z - storey;
        return up >= -below && up <= above;
    }

    private static bool isFloor(Vec3 size, float scale)
    {
        return size.z * scale < thin && min(size.x, size.y) * scale >= broad;
    }

    /// Whether some of it under the brush is what the eye meets first.
    private static bool sees(Vec3 eye, Vec3 hand, float radius, const NumberedPiece one, scope const ref Asks asks)
    {
        const size = asks.room.sizeOf(one.piece.thing), scale = scaleOf(one.piece.placing), foot = positionOf(one.piece.placing), from = hand - foot;
        const reach = (size.x + size.y + size.z) * scale + radius;
        if (abs(from.x) > reach || abs(from.y) > reach)
            return false;
        const turned = rotationOf(one.piece.placing), own = turned.inverse.rotate(from) * (1 / scale);
        const x = max(0, abs(own.x) - size.x / 2), y = max(0, abs(own.y) - size.y / 2);
        if (sqrt(x * x + y * y) * scale > radius)
            return false;
        enum float inside = 0.45f;              // of its size, so that the look does not pass by its edge
        const near = Vec3(clamp(own.x, -size.x * inside, size.x * inside), clamp(own.y, -size.y * inside, size.y * inside), 0);
        foreach (high; [0.5f, 0.9f, 0.1f])
            foreach (at; [near, Vec3(0, 0, 0)])
            {
                const way = foot + turned.rotate(Vec3(at.x, at.y, size.z * high)) * scale - eye, far = length(way);
                if (far > 0.01f && asks.meets(Ray(eye, way * (1 / far))).number == one.number)
                    return true;
            }
        return false;
    }
}

version (unittest)
{
    import engine.core.math : Quat;
    import engine.core.placing : placingOf;
    import engine.game.worldrows : ThingId, WorldTables, WorldThingDef;

    private Eraser.Asks asksOf(const NumberedPiece[] all, const Room room, size_t most = 200)
    {
        return Eraser.Asks(all, room, (thing) => thing == 1 ? ThingGroup.nature : ThingGroup.frame, (const Ray ray) {
            Hit hit;
            foreach (ref one; all)
                room.look(ray, one, hit);
            return hit;
        }, most);
    }

    private const(Room) treesAndWalls()
    {
        WorldTables rows = {things: [WorldThingDef(ThingId(1), ThingGroup.nature, Vec3(1, 1, 6)), WorldThingDef(ThingId(2), ThingGroup.frame, Vec3(4, 0.25f, 3)),
            WorldThingDef(ThingId(3), ThingGroup.frame, Vec3(4, 4, 0.25f))]};
        return new Room(rows);
    }
}

unittest // Trees every 3 yards along x and a wall between them, seen from above. A brush 4 wide at 2 takes those at 0 and 3, at 5 that at 6, and no wall and nothing on a roof
{
    NumberedPiece[] all;
    foreach (i; 0 .. 5)
        all ~= NumberedPiece(i + 1, Piece(1, placingOf(Vec3(i * 3, 0, 0), Quat.init, 1)));
    all ~= [NumberedPiece(6, Piece(2, placingOf(Vec3(2, 3, 0), Quat.init, 1))), NumberedPiece(7, Piece(1, placingOf(Vec3(3, 1.5f, 5), Quat.init, 1)))];
    auto asks = asksOf(all, treesAndWalls), few = asksOf(all, treesAndWalls, 4);
    Eraser one;
    one.begin(ThingGroup.nature, 1, 0);
    const eye = Vec3(6, 0, 40);
    one.go(Ray(eye), Vec3(2, 0, 0), 0, 4, asks);                 // from 0 to 4: the edge of the second is at 2.5, that of the third at 5.5
    assert(one.goes == [1, 2]);
    one.go(Ray(eye), Vec3(5, 0, 0), 0, 4, asks);                 // from 3 to 7, and the fourth begins at 8.5
    assert(one.goes == [1, 2, 3]);
    one.go(Ray(eye), Vec3(12, 0, 0), 0, 8, few);
    assert(one.goes == [1, 2, 3, 4]);
}

unittest // Two walls half a yard behind one another, looked at from the front, a yard high: the second is not seen and stays. From 10 yards above both are seen
{
    const all = [NumberedPiece(1, Piece(2, placingOf(Vec3(-4, 0, 0), Quat.init, 1))), NumberedPiece(2, Piece(2, placingOf(Vec3(0, 0, 0), Quat.init, 1))),
        NumberedPiece(3, Piece(2, placingOf(Vec3(0, 0.75f, 0), Quat.init, 1)))];
    auto asks = asksOf(all, treesAndWalls);
    Eraser one;
    one.begin(ThingGroup.frame, 1, 0);
    one.go(Ray(Vec3(0, -10, 1)), Vec3(0, -0.125f, 1), 2, 4, asks);
    assert(one.goes == [1, 2]);
    one.go(Ray(Vec3(0, 0.4f, 13)), Vec3(0, 0.3f, 0), 0, 4, asks);
    assert(one.goes == [1, 2, 3]);
}

unittest // A house of two storeys: plates at 0, walls on them, plates at 3 and walls at 3.25. Begun on the wall below, the floor and all that is above stay. The floor goes when one points at it
{
    const all = [NumberedPiece(1, Piece(3, placingOf(Vec3(0, 0, 0), Quat.init, 1))), NumberedPiece(2, Piece(2, placingOf(Vec3(0, 0, 0.25f), Quat.init, 1))),
        NumberedPiece(3, Piece(3, placingOf(Vec3(0, 2, 3), Quat.init, 1))), NumberedPiece(4, Piece(2, placingOf(Vec3(0, 0, 3.25f), Quat.init, 1)))];
    auto asks = asksOf(all, treesAndWalls);
    Eraser one;
    one.begin(ThingGroup.frame, 2, 0.25f);
    foreach (pointed; [2, 3, 4, 0])             // also when the hand slips on to what is above
        one.go(Ray(Vec3(0, -12, 6)), Vec3(0, -0.1f, 1), pointed, 4, asks);
    assert(one.goes == [2]);
    one.go(Ray(Vec3(0, -12, 6)), Vec3(0, -1.5f, 0.25f), 1, 4, asks);
    assert(one.goes == [2, 1]);
    // Begun above, nothing below goes
    one.begin(ThingGroup.frame, 4, 3.25f);
    one.go(Ray(Vec3(0, -12, 6)), Vec3(0, -0.1f, 4), 4, 4, asks);
    assert(one.goes == [4]);
}
