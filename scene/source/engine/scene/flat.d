/// What is drawn flat on top of the world, in four layers: in each first triangles, and over them rectangles, in their final order.
module engine.scene.flat;

import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;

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
}
