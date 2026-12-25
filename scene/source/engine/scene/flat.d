/// What is drawn flat on top of the world, in five layers: in each first triangles, and over them rectangles, in their final order.
module engine.scene.flat;

import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import std.algorithm : min;

struct Quad
{
    Vec4 place;             /// left, top, right and bottom in pixels of the window, from its top left corner
    Vec4 part = Vec4(0, 0, 1, 1);   /// left, top, right and bottom of the piece of the picture
    Vec4 colour = Vec4(1, 1, 1, 1);
    Vec4 far;               /// with fades: the colour at the right edge, the other one is at the left
    bool fades;
    AssetId picture;        /// none: the colour alone
    float sweep = 0;        /// above 0: only the share of a clock's round that is still ahead, up to twelve o'clock. Below 0: the share that is gone
    bool adds;              /// its light is added to what is behind it
}

/// A corner of a free shape in one colour.
struct FlatVertex
{
    Vec2 place;             /// in pixels of the window
    Vec4 colour;

    /// Number by number, where it lies: see EffectVertex.
    void set(const ref Vec2 at, const ref Vec4 colour) pure nothrow @nogc @safe
    {
        place.x = at.x;
        place.y = at.y;
        static foreach (i; 0 .. 4)
            this.colour.tupleof[i] = colour.tupleof[i];
    }
}

struct DrawList
{
    const(Quad)[] quads;
    const(FlatVertex)[] triangles;      /// they lie under the rectangles of their layer, three corners each
    size_t lowQuads, lowTriangles;      /// so many of the first are the lowest layer
    size_t topQuads = size_t.max, topTriangles = size_t.max;    /// from here on they are windows. Without any there is no such layer
    size_t menuQuads = size_t.max, menuTriangles = size_t.max;  /// and from here on the menu, which lies over windows
    size_t askQuads = size_t.max, askTriangles = size_t.max;    /// and from here on what somebody asks, which lies over the menu

    /// Where each layer ends, from the lowest: of the triangles and of the rectangles. A layer that is not there is empty, and takes nothing of those above it.
    size_t[2][5] ends() const @safe
    {
        size_t[2][5] all = [[lowTriangles, lowQuads], [topTriangles, topQuads], [menuTriangles, menuQuads], [askTriangles, askQuads], [triangles.length, quads.length]];
        foreach_reverse (i; 0 .. all.length - 1)
            foreach (k; 0 .. 2)
                all[i][k] = min(all[i][k], all[i + 1][k]);
        return all;
    }
}

@safe unittest // A picture without windows or a menu, 6 corners and 2 rectangles, and a question of 3 and 4 over it: the question stays a layer of its own
{
    const DrawList list = {quads: new Quad[6], triangles: new FlatVertex[9], askQuads: 2, askTriangles: 6};
    assert(list.ends == [[0, 0], [6, 2], [6, 2], [6, 2], [9, 6]]);
    assert(DrawList(new Quad[6], null, 1).ends == [[0, 1], [0, 6], [0, 6], [0, 6], [0, 6]]);
}
