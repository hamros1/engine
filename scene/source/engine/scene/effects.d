/// Untextured triangles in world space, drawn with depth testing and alpha blending.
module engine.scene.effects;

import engine.core.math : Vec3, Vec4;

struct EffectVertex
{
    Vec3 position;
    Vec4 colour;
}
