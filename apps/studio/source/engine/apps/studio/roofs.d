/// The roofs of the things of a place, and the ribs that lie on them as tiles do.
module engine.apps.studio.roofs;

import engine.apps.studio.shapes : Builder, PieceDef, standing;
import engine.core.math : Vec3;

/// It hangs through between eaves and ridge, and its corners rise.
package void addRoof(ref Builder all, const ref PieceDef piece, Vec3 half, float tall, scope Vec3 delegate(Vec3) turned)
{
    enum along = 8, up = 5, thick = 0.28f;
    // side 0 and 2 are the long ones, along x. u runs from -1 to 1 along the eaves, v from 0 to 1 up to the ridge
    Vec3 on(int side, float u, float v, float lift)
    {
        const wide = half.x * (1 + (piece.top - 1) * v), deep = half.y * (1 - v);
        const z = tall * (0.45f * v + 0.55f * v * v) + piece.bend * u * u * u * u * (1 - v) * (1 - v) + lift;
        final switch (side)
        {
        case 0: return turned(Vec3(u * wide, -deep, z));
        case 1: return turned(Vec3(wide, u * deep, z));
        case 2: return turned(Vec3(-u * wide, deep, z));
        case 3: return turned(Vec3(-wide, -u * deep, z));
        }
    }
    foreach (side; 0 .. 4)
        foreach (i; 0 .. along)
        {
            const u = -1 + 2.0f * i / along, next = -1 + 2.0f * (i + 1) / along;
            foreach (j; 0 .. up)
            {
                const v = j / float(up), higher = (j + 1) / float(up);
                all.quad(on(side, u, v, 0), on(side, next, v, 0), on(side, next, higher, 0), on(side, u, higher, 0));
            }
            all.quad(on(side, u, 0, -thick), on(side, next, 0, -thick), on(side, next, 0, 0), on(side, u, 0, 0));
            all.quad(on(side, next, 0, -thick), on(side, u, 0, -thick), on(side, u, 0.4f, -thick), on(side, next, 0.4f, -thick));
        }
}

/// Raised ribs that run down a roof, as its tiles lie. They have an ink of their own, so they are a piece of their own.
package void addRibs(ref Builder all, const ref PieceDef piece, Vec3 centre)
{
    const half = piece.size * 0.5f;
    enum up = 5;
    Vec3 turned(Vec3 p) { return standing(piece, centre, p); }
    foreach (side; [-1, 1])
        foreach (i; 0 .. piece.sides)
        {
            const u = -1 + 2.0f * (i + 0.5f) / piece.sides;
            const first = all.model.vertices.length;
            foreach (j; 0 .. up)
            {
                Vec3 on(float v, float aside, float lift)
                {
                    const wide = half.x * (1 + (piece.top - 1) * v);
                    const z = piece.size.z * (0.45f * v + 0.55f * v * v) + piece.bend * u * u * u * u * (1 - v) * (1 - v) + lift;
                    return turned(Vec3(u * wide + aside, side * half.y * (1 - v) * 1.01f, z));
                }
                const v = j / float(up), higher = (j + 1) / float(up);
                enum wide = 0.07f, tall = 0.12f;
                const w = wide * side;
                all.quad(on(v, -w, tall), on(higher, -w, tall), on(higher, w, tall), on(v, w, tall));
                all.quad(on(v, w, tall), on(higher, w, tall), on(higher, w, -0.1f), on(v, w, -0.1f));
                all.quad(on(higher, -w, tall), on(v, -w, tall), on(v, -w, -0.1f), on(higher, -w, -0.1f));
                if (j == 0)
                    all.quad(on(v, -w, tall), on(v, w, tall), on(v, w, -0.1f), on(v, -w, -0.1f));
            }
            all.close(first);
        }
}
