/// The solid side of a world that somebody builds: its ground, and on it whatever stands there now. Server and client make it from the same rows with the same code.
module engine.game.builtmap;

import engine.core.math : cross, dot, length, lengthSquared, Vec3;
import engine.core.placing : matrixOf, NumberedPiece, Piece, positionOf, rotationOf, scaleOf;
import engine.game.blocks : Blocks;
import engine.game.collision : CollisionMap, Triangle;
import engine.game.defs : MovementDef;
import engine.game.mapdata : SolidKind, trianglesOf;
import engine.game.movement : capsuleAt, land;
import engine.game.travel : endTravel;
import engine.game.unit : Body, Medium;
import engine.game.worldrows : ThingId, WorldSolidDef, WorldTables;
import std.algorithm : canFind, max, min;
import std.math : abs, cos, PI, sin;

/// One step of building: how pieces are from now on, and which are gone.
struct BuildChange
{
    NumberedPiece[] pieces;
    uint[] gone;
}

final class BuiltMap
{
    /// For whoever walks here. It stays the same object, and changes with each commit.
    const CollisionMap map;

    private static struct Shape
    {
        const(Triangle)[] triangles;        /// in the thing's own space
        const(WorldSolidDef)[] solids;
    }

    private static struct Space { Vec3 low, high; }

    private Blocks blocks;
    private Shape[uint] shapes;             /// by thing. Only looked up
    private Piece[uint] solid;              /// what is solid now, by number. Only looked up
    private Space[] near;                   /// where something has changed since the last settling
    private uint[] fresh;                   /// what is new or different since then, and solid

@safe:

    /// The space is that of the rows.
    this(const CollisionMap ground, const WorldTables rows)
    {
        blocks = new Blocks(rows.rules[0].low, rows.rules[0].high);
        map = CollisionMap.with_(ground, blocks);
        foreach (ref thing; rows.things)
        {
            Shape shape;
            foreach (ref row; rows.solids)
                if (row.thing == thing.id)
                {
                    const c = cos(row.turn * PI / 180), s = sin(row.turn * PI / 180);
                    shape.triangles ~= trianglesOf(row.kind, row.size, !thing.letsSightThrough, (Vec3 p) => row.centre + Vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z));
                    shape.solids ~= row;
                }
            shapes[thing.id.value] = shape;
        }
    }

    /// Seen after the next commit.
    void put(const BuildChange change)
    {
        foreach (number; change.gone)
            put(number, Piece.init);
        foreach (ref one; change.pieces)
            put(one.number, one.piece);
    }

    private void put(uint number, const Piece piece)
    {
        const old = number in solid;
        if (old && *old == piece)
            return;
        if (old)
            near ~= spaceOf(trianglesNow(*old));
        const triangles = trianglesNow(piece);
        blocks.put(number, triangles);
        if (triangles.length)
        {
            solid[number] = piece;
            near ~= spaceOf(triangles);
            if (!fresh.canFind(number))
                fresh ~= number;
        }
        else
            solid.remove(number);
    }

    /// Gives how many blocks were made anew.
    size_t commit()
    {
        return blocks.commit();
    }

    /// The same solids in the same order, whatever was built and taken away before.
    bool isSameAs(const BuiltMap other) const
    {
        return blocks.isSameAs(other.blocks);
    }

    private const(Triangle)[] trianglesNow(const Piece piece) const
    {
        const shape = piece.solid ? piece.thing in shapes : null;
        if (!shape || !shape.triangles.length)
            return null;
        const place = matrixOf(piece.placing);
        auto all = new Triangle[shape.triangles.length];
        size_t count;
        foreach (ref t; shape.triangles)
        {
            const moved = Triangle(place.transformPoint(t.a), place.transformPoint(t.b), place.transformPoint(t.c), t.blocksSight);
            if (lengthSquared(cross(moved.b - moved.a, moved.c - moved.a)) > 1e-12f)     // a sliver of a tiny piece has no side
                all[count++] = moved;
        }
        return all[0 .. count];
    }

    private static Space spaceOf(const Triangle[] triangles)
    {
        if (!triangles.length)
            return Space(Vec3(1, 1, 1), Vec3(-1, -1, -1));
        Space all = Space(triangles[0].a, triangles[0].a);
        foreach (ref t; triangles)
            foreach (corner; [t.a, t.b, t.c])
            {
                all.low = Vec3(min(all.low.x, corner.x), min(all.low.y, corner.y), min(all.low.z, corner.z));
                all.high = Vec3(max(all.high.x, corner.x), max(all.high.y, corner.y), max(all.high.z, corner.z));
            }
        return all;
    }

    // ---- whoever stands where something has changed

    /// After a commit, for each body, and forgetSettled after the last. Whoever is inside something new is put on top of it or beside it, whichever is nearer, and
    /// never through anything that stood there before. Whose ground is gone begins to fall. False: there is no room anywhere near.
    bool settle(const ref MovementDef rules, ref Body body_) const
    {
        const reach = Vec3(rules.bodyRadius, rules.bodyRadius, 0), at = body_.position;
        const low = at - reach - Vec3(0, 0, rules.stepHeight), high = at + reach + Vec3(0, 0, rules.bodyHeight);
        if (!near.canFind!((ref const space) => space.low.x <= high.x && space.high.x >= low.x && space.low.y <= high.y && space.high.y >= low.y && space.low.z <= high.z
            && space.high.z >= low.z))
            return true;
        if (isFree(rules, at))
        {
            if (body_.medium == Medium.ground)
                land(map, rules, body_);
            return true;
        }
        Vec3 place;
        if (!roomBeside(rules, at, false, place))
            return false;
        endTravel(body_);
        body_.position = place;
        body_.velocity = Vec3.init;
        body_.medium = Medium.air;
        land(map, rules, body_);
        return true;
    }

    /// Where somebody comes who is to stand here: here, or as near as there is room, whatever is between.
    Vec3 placeNear(const ref MovementDef rules, Vec3 feet) const
    {
        Vec3 place;
        return !isFree(rules, feet) && roomBeside(rules, feet, true, place) ? place : feet;
    }

    void forgetSettled()
    {
        near = null;
        fresh = null;
    }

    /// Ours, yards: how far one is put aside, and in what steps.
    private enum float farthest = 12, stride = 0.25f;

    private bool roomBeside(const ref MovementDef rules, Vec3 feet, bool throughAll, out Vec3 place) const
    {
        enum ways = 12;
        const middle = Vec3(0, 0, rules.bodyHeight / 2);
        bool fits(Vec3 to)
        {
            place = to;
            return isFree(rules, to) && (throughAll || !crossesOld(feet + middle, to + middle));
        }
        for (float far = stride; far <= farthest; far += stride)
        {
            if (fits(feet + Vec3(0, 0, far)))
                return true;
            foreach (i; 0 .. ways)
            {
                const angle = 2 * PI * i / ways;
                const to = feet + Vec3(cos(angle), sin(angle), 0) * far;
                if (fits(to) && map.below(to + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, farthest).found)       // not over the edge
                    return true;
            }
        }
        return false;
    }

    /// Nothing touches the body, nothing goes through it, and it is not in the middle of anything.
    private bool isFree(const ref MovementDef rules, Vec3 feet) const
    {
        enum float touching = 0.01f;            // whoever stands on something touches it a little
        const body_ = capsuleAt(rules, feet);
        if (map.deepest(body_).depth > touching || !map.isClear(body_.bottom, body_.top, true))
            return false;
        return !blocks.around(body_.bottom, (uint number) => holds(solid[number], body_.bottom) ? 1 : 0);
    }

    /// Whether anything stands between the two that was there before.
    private bool crossesOld(Vec3 from, Vec3 to) const
    {
        const low = Vec3(min(from.x, to.x), min(from.y, to.y), min(from.z, to.z)), high = Vec3(max(from.x, to.x), max(from.y, to.y), max(from.z, to.z));
        import engine.game.collision : crosses, Near;

        foreach (ref t; Near(map, low, high, true))
            if (crosses(from, to, t))
                return true;
        const those = fresh;
        return blocks.each(low, high, (ref const Triangle t, uint number) => crosses(from, to, t) && !isIn(those, number) ? 1 : 0) != 0;
    }

    private static bool isIn(const uint[] all, uint number) pure nothrow @nogc
    {
        foreach (one; all)
            if (one == number)
                return true;
        return false;
    }

    /// Whether the point is inside one of its solids.
    private bool holds(const Piece piece, Vec3 point) const
    {
        const shape = piece.thing in shapes;
        const own = rotationOf(piece.placing).inverse.rotate(point - positionOf(piece.placing)) / scaleOf(piece.placing);
        foreach (ref solid; shape.solids)
        {
            const c = cos(solid.turn * PI / 180), s = sin(solid.turn * PI / 180);
            const from = own - solid.centre, x = from.x * c + from.y * s, y = from.y * c - from.x * s;
            const wide = solid.size.x / 2, deep = solid.size.y / 2, top = solid.size.z;
            if (from.z < 0 || from.z > top)
                continue;
            final switch (solid.kind)
            {
            case SolidKind.box:
                if (abs(x) < wide && abs(y) < deep)
                    return true;
                break;
            case SolidKind.ramp:
                if (abs(x) < wide && abs(y) < deep && from.z < top * (x + wide) / (2 * wide))
                    return true;
                break;
            case SolidKind.column:
                if (x * x / (wide * wide) + y * y / (deep * deep) < 1)
                    return true;
                break;
            }
        }
        return false;
    }
}
