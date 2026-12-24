/// Untextured triangles in world space, drawn with depth testing and alpha blending.
module engine.scene.effects;

import engine.core.math : Vec3, Vec4;

/// As the fourth number of a colour: in exactly this colour, and nothing shines through. From 0 to 1 it is how thick the light is.
enum float drawnSolid = 2;

struct EffectVertex
{
    Vec3 position;
    Vec4 colour;
}
