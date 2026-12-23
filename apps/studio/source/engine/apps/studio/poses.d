/// Bodies that stand still in one moment of a motion.
module engine.apps.studio.poses;

import engine.client.view.animator : closedFingers;
import engine.client.view.bodypose : BodyPose, sample, take, toMatrices;
import engine.client.view.fighter : Fighter;
import engine.client.view.motions : Motion;
import engine.core.math : Mat4, Vec3;
import engine.formats.armour : Point;
import engine.scene.frame : Instance;

Instance[] oneMotion(const ref Fighter fighter, Motion motion, Vec3 centre)
{
    Instance[] instances;
    foreach (i; 0 .. 6)
        instances ~= posed(fighter, motion, i / 6.0f, centre + Vec3(0, 2.5f - i, 0));
    return instances;
}

Instance[] posed(const ref Fighter fighter, Motion motion, float share, Vec3 feet, float facing = 2.4f)
{
    const clip = &fighter.motions.entries[motion].variations[0];
    BodyPose pose;
    sample(*clip, clip.length * share, pose);
    BodyPose grip;
    sample(fighter.motions.entries[Motion.grip].variations[0], 0, grip);
    take(pose, grip, closedFingers(fighter.bones, fighter.holds(Point.rightHand), fighter.holds(Point.leftHand)));
    Mat4[] matrices;
    toMatrices(fighter.bones, pose, 0, 0, matrices);
    return fighter.instances(feet, facing, matrices);
}

/// Each motion at its beginning, a quarter, half and three quarters, from left to right, five motions in a row.
Instance[] allMotions(const ref Fighter fighter, Vec3 centre)
{
    Instance[] instances;
    foreach (number; 0 .. (Motion.max + 1) * 4)
    {
        const row = number / 20, column = number % 20;
        instances ~= posed(fighter, cast(Motion)(number / 4), number % 4 / 4.0f, centre + Vec3(12 - row * 4.0f, 14 - column * 1.5f, 0));
    }
    return instances;
}
