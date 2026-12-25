/// The player's own body alone, as the window of the character shows it: it stands upright at its ease whatever it does in the world, and the camera goes round it.
module engine.client.view.portrait;

import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.clothing : clothed, trying;
import engine.client.view.motions : Motion;
import engine.client.view.presentation : Presentation;
import engine.core.math : Mat4, Quat, Vec3, Vec4;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame;
import std.math : cos, PI, sin, sqrt;

/// Turn is in radians, 0 from the front. Behind: the colour of the windows, of which the wall is a lighter one. Seconds: how long it stands there.
/// Tried: a look that the body has on only here, or 0. All ours.
Frame portraitOf(Presentation presentation, UnitId own, float turn, Vec4 behind, float aspect, float seconds, uint tried)
{
    enum float tall = 0.4f, room = 1.1f;             // the angle from the foot of the picture to its top, and how much more than the body it shows
    enum float back = 0.10f, chin = 0.05f;           // radians: the chest is out, and the eyes look straight ahead
    const fighter = &presentation.bodyOf(own);
    const clip = &fighter.motions.entries[Motion.idle].variations[0];
    BodyPose pose;
    sample(*clip, seconds * 1000 % clip.length, pose);
    enum aside = Vec3(0, 1, 0);
    Mat4[] matrices;
    toMatrices(fighter.bones, pose, Quat.around(aside, -back), Quat.around(aside, back - chin), matrices);
    const armed = presentation.armed(own), changed = armed && !fighter.isArmed;
    const looks = presentation.looksOf(own), garments = presentation.looks.goods.garments;
    auto body_ = clothed(fighter.instances(Vec3(0, 0, 0), 0, matrices, changed), *fighter, garments, looks, armed);

    const high = fighter.nameAt(Vec3(0, 0, 0), 0, matrices);
    const yaw = float(PI) + turn, far = high.z * room / tall;
    Frame frame = {alone: true};
    frame.camera.fieldOfView = tall * sqrt(aspect * aspect + 1);
    frame.camera.yaw = yaw;
    frame.camera.position = Vec3(-cos(yaw) * far, -sin(yaw) * far, high.z * 0.48f);
    foreach (ref band; frame.sky.bands)
        band = Vec3(behind.x, behind.y, behind.z) * 3;
    frame.sky.towardsSun = Vec3(-cos(yaw + 0.6f) * 0.75f, -sin(yaw + 0.6f) * 0.75f, 0.65f);      // from beside the camera
    frame.sky.sun = Vec3(1.0f, 0.96f, 0.90f);
    frame.sky.ambient = Vec3(0.62f, 0.60f, 0.70f);
    frame.sky.ink = 1.4f;                               // as in the world
    frame.sky.fogStart = 1000;
    frame.sky.fogEnd = 2000;
    foreach (ref part; body_)
        part.person = true;
    frame.instances = trying(body_, *fighter, garments, looks, armed, tried);
    return frame;
}
