/// The player's own body alone, as the window of the character shows it: the camera goes round it, and the body does what it does in the world.
module engine.client.view.portrait;

import engine.client.view.clothing : trying;
import engine.client.view.presentation : Presentation;
import engine.core.math : Vec3, Vec4;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame;
import std.math : cos, PI, sin, sqrt;

/// After the picture of the world, which has posed the body. Turn is in radians, 0 from the front. All ours.
/// Tried: a look that the body has on only here, or 0.
Frame portraitOf(Presentation presentation, UnitId own, float facing, float turn, Vec4 behind, float aspect, uint tried)
{
    enum float tall = 0.5f, room = 1.12f;            // the angle from the foot of the picture to its top, and how much of it the body leaves
    const points = &presentation.visuals.points[own.value - 1];
    const high = presentation.headOf(own).z - points.feet.z;
    const yaw = facing + PI + turn, far = high * room / tall;
    Frame frame = {alone: true};
    frame.camera.fieldOfView = tall * sqrt(aspect * aspect + 1);
    frame.camera.yaw = yaw;
    frame.camera.position = points.feet + Vec3(-cos(yaw) * far, -sin(yaw) * far, high * 0.36f);
    frame.sky.bands[] = Vec3(behind.x, behind.y, behind.z);
    frame.sky.towardsSun = Vec3(-cos(yaw + 0.7f) * 0.7f, -sin(yaw + 0.7f) * 0.7f, 0.7f);      // from beside the camera
    frame.sky.sun = Vec3(0.75f, 0.72f, 0.70f);
    frame.sky.ambient = Vec3(0.50f, 0.48f, 0.56f);
    frame.sky.fogStart = 1000;
    frame.sky.fogEnd = 2000;
    auto body_ = trying(points.drawn.dup, presentation.bodyOf(own), presentation.looks.goods.garments, presentation.looksOf(own), presentation.armed(own), tried);
    foreach (ref part; body_)
        part.white = part.veiled = false;
    frame.instances = body_;
    return frame;
}
