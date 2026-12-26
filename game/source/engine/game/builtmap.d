/// The solid side of a world that somebody builds: its ground, and on it whatever stands there now. Server and client make it from the same rows with the same code.
module engine.game.builtmap;

import engine.core.math : length, normalized, Vec3;
import engine.core.placing : NumberedPiece, Piece;
import engine.core.time : ticksPerSecond;
import engine.game.blocks : Blocks;
import engine.game.collision : CollisionMap, Triangle;
import engine.game.defs : MovementDef;
import engine.game.movement : arrive, capsuleAt, land, MoveLimits, stepBody;
import engine.game.unit : Body, Medium;
import engine.game.worldrows : WorldTables;
import engine.game.worldshapes : WorldShapes;
import std.algorithm : canFind, max, min;
import std.math : abs, atan2, ceil, cos, PI, sin;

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

    private static struct Space { Vec3 low, high; }

    private Blocks blocks;
    private const WorldShapes shapes;
    private Piece[uint] solid;              /// what is solid now, by number. Only looked up
    private Space[] near;                   /// where something has changed since the last settling
    private bool[uint] fresh;               /// what is new or different since then, and solid. Only looked up
    private uint tried;                     /// places looked at since then

@safe:

    /// The space is that of the rows.
    this(const CollisionMap ground, const WorldTables rows)
    {
        blocks = new Blocks(rows.rules[0].low, rows.rules[0].high);
        map = CollisionMap.with_(ground, blocks);
        shapes = WorldShapes(rows);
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
            near ~= spaceOf(shapes.solidOf(*old));
        const triangles = shapes.solidOf(piece);
        blocks.put(number, triangles);
        if (triangles.length)
        {
            solid[number] = piece;
            near ~= spaceOf(triangles);
            fresh[number] = true;
        }
        else
        {
            solid.remove(number);
            fresh.remove(number);
        }
    }

    /// Gives how many blocks were made anew.
    size_t commit()
    {
        return blocks.commit();
    }

    /// What the last commit has cost, in triangles by cell.
    size_t made() const
    {
        return blocks.made;
    }

    /// The same solids in the same order, whatever was built and taken away before.
    bool isSameAs(const BuiltMap other) const
    {
        return blocks.isSameAs(other.blocks);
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
    /// never through anything that stood there before. Whose ground is gone begins to fall. False: no room was found near.
    bool settle(const ref MovementDef rules, ref Body body_)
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
        if (!roomBeside(rules, at, false, tried, place))
            return false;
        arrive(map, rules, body_, place);
        return true;
    }

    /// Where somebody comes who is to stand here: here, or as near as there is room, whatever is between, and on the ground there. Not up on anything that one could not step
    /// up on, such as a low roof. Only without any room near on top of everything that is there.
    Vec3 placeNear(const ref MovementDef rules, Vec3 feet) const
    {
        Vec3 place;
        uint own;
        if (isFree(rules, feet))
            return onGround(rules, feet);
        if (roomBeside(rules, feet, true, own, place))
            return onGround(rules, place);
        enum float above = 500;                 // ours. The largest thing with its middle at the upper edge ends far below that
        const top = map.below(feet + Vec3(0, 0, above), rules.bodyRadius, above);
        return top.found ? feet + Vec3(0, 0, above - rules.bodyRadius - top.drop) : feet;
    }

    /// The same place on what is below it, however far one is put aside. Unchanged with nothing there.
    Vec3 onGround(const ref MovementDef rules, Vec3 feet) const
    {
        const ground = map.below(feet + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, distances[$ - 1]);
        return ground.found ? feet - Vec3(0, 0, ground.drop) : feet;
    }

    /// Whether somebody could stand here, and on something.
    bool hasRoom(const ref MovementDef rules, Vec3 feet) const
    {
        return isFree(rules, feet) && map.below(feet + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, rules.stepHeight).found;
    }

    /// Whether somebody who walks straight from one place to the other, with the steps that everybody walks with, gets there: over what one steps up on, and not through a
    /// wall. It ends less than one step beside it, and on the same floor.
    bool leadsTo(const ref MovementDef rules, Vec3 from, Vec3 to) const
    {
        const way = Vec3(to.x - from.x, to.y - from.y, 0);
        const far = length(way), step = rules.runSpeed / ticksPerSecond;
        auto walker = Body(from);
        walker.direction = normalized(way);
        walker.facing = atan2(way.y, way.x);
        foreach (_; 0 .. cast(int) ceil(far / step))
            stepBody(map, rules, walker, MoveLimits.init);
        const left = to - walker.position;
        return length(Vec3(left.x, left.y, 0)) < step && abs(left.z) < rules.stepHeight;
    }

    void forgetSettled()
    {
        near = null;
        fresh = null;
        tried = 0;
    }

    /// Ours: how far in yards one is put aside, and how many places all those who stand in something new after one commit are tried at together. That is once
    /// through all of them for one. Whoever is in a heap in which nobody finds room costs no more than that, and the others are not looked for in vain.
    private static immutable float[12] distances = [0.25f, 0.5f, 0.75f, 1, 1.5f, 2, 3, 4, 6, 8, 10, 12];
    private enum ways = 8, mostTried = distances.length * (1 + ways);

    private bool roomBeside(const ref MovementDef rules, Vec3 feet, bool throughAll, ref uint tried, out Vec3 place) const
    {
        const middle = Vec3(0, 0, rules.bodyHeight / 2);
        bool fits(Vec3 to)
        {
            place = to;
            return tried++ < mostTried && isFree(rules, to) && (throughAll || !crossesOld(feet + middle, to + middle));
        }
        foreach (far; distances)
        {
            if (tried >= mostTried)
                return false;
            if ((!throughAll || far <= rules.stepHeight) && fits(feet + Vec3(0, 0, far)))
                return true;
            foreach (i; 0 .. ways)
            {
                const angle = 2 * PI * i / ways;
                const to = feet + Vec3(cos(angle), sin(angle), 0) * far;
                if (fits(to) && map.below(to + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, distances[$ - 1]).found)       // not over the edge
                    return true;
            }
        }
        return false;
    }

    /// Nothing touches the body, nothing goes through it, and it is not in the middle of anything. Asked in the order in which a heap says no soonest.
    private bool isFree(const ref MovementDef rules, Vec3 feet) const
    {
        enum float touching = 0.01f;            // whoever stands on something touches it a little
        const body_ = capsuleAt(rules, feet);
        return !blocks.around(body_.bottom, (uint number) => shapes.holds(solid[number], body_.bottom) ? 1 : 0)
            && map.isClear(body_.bottom, body_.top, true) && !map.isIn(body_, touching);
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
        return blocks.each(low, high, (ref const Triangle t, uint number) => crosses(from, to, t) && number !in those ? 1 : 0) != 0;
    }
}
