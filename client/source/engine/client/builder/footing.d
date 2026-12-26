/// What is under a place in a built world: the ground, or what is solid of what stands there. Whoever draws asks for hundreds of places in one picture.
module engine.client.builder.footing;

import engine.client.builder.picking : Hit, look, Ray, Room;
import engine.core.math : Vec3;
import engine.core.placing : NumberedPiece;
import engine.game.collision : CollisionMap;
import std.math : floor;

final class Footing
{
    private enum float wide = 4;            // yards of a column. Ours

    private const(Room) room;
    private const(CollisionMap) ground;
    private const(NumberedPiece)[] pieces;
    private uint[][int[2]] columns;         /// which of them reach into it

    this(const Room room, const CollisionMap ground, const NumberedPiece[] pieces)
    {
        this.room = room;
        this.ground = ground;
        this.pieces = pieces;
        foreach (i, ref one; pieces)
        {
            if (!one.piece.solid)
                continue;                   // one walks through it, so nothing stands on it
            const box = room.boxOf(one.piece), low = columnOf(box.low), high = columnOf(box.high);
            foreach (y; low[1] .. high[1] + 1)
                foreach (x; low[0] .. high[0] + 1)
                    columns[[x, y]] ~= cast(uint) i;
        }
    }

    /// The highest floor that is at most so much above the place, and at most so much below it. Not a number: there is none.
    float under(Vec3 at, float above, float below) const
    {
        const ray = Ray(at + Vec3(0, 0, above), Vec3(0, 0, -1));
        Hit hit = {far: above + below + 0.01f};
        const farthest = hit.far;
        look(ground, ray, hit);
        if (const own = columnOf(at) in columns)
            foreach (i; *own)
                room.look(ray, pieces[i], hit);
        return hit.far < farthest ? ray.from.z - hit.far : float.nan;
    }

    private static int[2] columnOf(Vec3 at) { return [cast(int) floor(at.x / wide), cast(int) floor(at.y / wide)]; }
}
