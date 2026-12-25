/// What is solid of the things that players place, in the world where they stand. Whoever weighs a world and whoever makes it solid ask the same.
module engine.game.worldshapes;

import engine.core.math : cross, lengthSquared, Vec3;
import engine.core.placing : matrixOf, Piece, positionOf, rotationOf, scaleOf;
import engine.game.collision : Triangle;
import engine.game.mapdata : SolidKind, trianglesOf;
import engine.game.worldrows : WorldSolidDef, WorldTables;
import std.math : abs, cos, PI, sin;

package struct WorldShapes
{
    private static struct Shape
    {
        const(Triangle)[] triangles;        /// in the thing's own space
        const(WorldSolidDef)[] solids;
    }

    private Shape[uint] shapes;             /// by thing. Only looked up

@safe:

    this(const WorldTables rows)
    {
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

    /// Nothing, if one walks through it.
    const(Triangle)[] solidOf(const Piece piece) const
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

    /// Whether the point is inside one of its solids.
    bool holds(const Piece piece, Vec3 point) const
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
