/// Painting things away. It takes only the group of the thing on which one began, so that a thinner wood does no harm to the house beside it. All ours.
module engine.client.builder.eraser;

import engine.client.builder.line : flat;
import engine.client.builder.picking : Room;
import engine.core.math : Vec3;
import engine.core.placing : NumberedPiece, Piece, positionOf, rotationOf, scaleOf;
import engine.game.worldrows : ThingGroup;
import std.algorithm : canFind, max;
import std.math : abs, sqrt;

struct Eraser
{
    private enum float above = 3, below = 0.5f;     // yards over and under the place: so a floor over one's head stays

    ThingGroup group;
    uint[] goes;                    /// numbers, in the order in which the brush met them
    private Vec3 last;

    void begin(ThingGroup group, uint first, Vec3 at)
    {
        this = Eraser(group, [first], at);
    }

    /// From where the brush was to here. Most: so many go at once.
    void go(Vec3 at, float brush, const NumberedPiece[] pieces, const Room room, scope ThingGroup delegate(uint thing) groupOf, size_t most)
    {
        const steps = 1 + cast(int)(flat(at - last) / max(brush / 2, 0.1f));
        foreach (step; 1 .. steps + 1)
        {
            const here = last + (at - last) * (step / float(steps));
            foreach (ref one; pieces)
                if (goes.length < most && groupOf(one.piece.thing) == group && touches(here, brush / 2, one.piece, room.sizeOf(one.piece.thing)) && !goes.canFind(one.number))
                    goes ~= one.number;
        }
        last = at;
    }

    private static bool touches(Vec3 at, float radius, const Piece piece, Vec3 size)
    {
        const scale = scaleOf(piece.placing), from = at - positionOf(piece.placing);
        const reach = (size.x + size.y + size.z) * scale + radius + above;
        if (abs(from.x) > reach || abs(from.y) > reach)
            return false;
        const own = rotationOf(piece.placing).inverse.rotate(from) * (1 / scale);
        const x = max(0, abs(own.x) - size.x / 2), y = max(0, abs(own.y) - size.y / 2);
        return sqrt(x * x + y * y) * scale <= radius && own.z * scale >= -above && (own.z - size.z) * scale <= below;
    }
}

unittest // Trees every 3 yards along x and a wall between them. A brush 4 wide from 0 to 5 takes those at 0, 3 and 6, for a tree is 5 wide, but no wall
{
    import engine.core.math : Quat;
    import engine.core.placing : placingOf;
    import engine.game.worldrows : ThingId, WorldTables, WorldThingDef;

    WorldTables rows = {things: [WorldThingDef(ThingId(1), ThingGroup.nature, Vec3(1, 1, 6)), WorldThingDef(ThingId(2), ThingGroup.frame, Vec3(4, 0.25f, 3))]};
    const room = new Room(rows);
    NumberedPiece[] all;
    foreach (i; 0 .. 5)
        all ~= NumberedPiece(i + 1, Piece(1, placingOf(Vec3(i * 3, 0, 0), Quat.init, 1)));
    all ~= NumberedPiece(6, Piece(2, placingOf(Vec3(2, 0, 0), Quat.init, 1)));
    all ~= NumberedPiece(7, Piece(1, placingOf(Vec3(3, 0, 5), Quat.init, 1)));          // on a roof
    scope groups = delegate ThingGroup(uint thing) => thing == 1 ? ThingGroup.nature : ThingGroup.frame;
    Eraser one;
    one.begin(ThingGroup.nature, 1, Vec3(0, 0, 0));
    one.go(Vec3(5, 0, 0), 4, all, room, groups, 200);           // 5 + 2 reaches 7: the edge of the third is at 5.5, that of the fourth at 8.5
    assert(one.goes == [1, 2, 3]);
    one.go(Vec3(12, 0, 0), 4, all, room, groups, 4);
    assert(one.goes == [1, 2, 3, 4]);
}
