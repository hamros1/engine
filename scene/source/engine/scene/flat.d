/// What is drawn flat on top of the world: rectangles, in their final order.
module engine.scene.flat;

import engine.core.math : Vec4;
import engine.scene.frame : AssetId;

struct Quad
{
    Vec4 place;             /// left, top, right and bottom in pixels of the window, from its top left corner
    Vec4 part = Vec4(0, 0, 1, 1);   /// left, top, right and bottom of the piece of the picture
    Vec4 colour = Vec4(1, 1, 1, 1);
    AssetId picture;        /// none: the colour alone
    float sweep = 0;        /// above 0: only the share of a clock's round that is still ahead, up to twelve o'clock. Below 0: the share that is gone
    bool adds;              /// its light is added to what is behind it
}

struct DrawList
{
    const(Quad)[] quads;
}
