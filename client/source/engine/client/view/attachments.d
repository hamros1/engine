/// World-space landmarks, from the same skin matrices as the body and its held items.
module engine.client.view.attachments;

import engine.client.view.fitting : Plate;
import engine.assets.animation : Bone, BoneRole, find;
import engine.assets.model : Attachment;
import engine.core.math : Mat4, normalized, Vec3;
import engine.scene.frame : Instance;

struct Points
{
    Vec3 chest, shoulder, elbow, hand, tip, leftHand, feet, head;
    Vec3[2] knees, ankles;
    Vec3[2] lifted;             /// the ankles themselves, off the ground too
    Vec3 waist, leftShoulder, leftElbow;
    Vec3 ahead;                 /// which way a blade in the main hand points
    bool backFound, shouldersFound;
    const(Plate)[] plates;
    const(Mat4)[] pose;
    Mat4 place;
    const(Instance)[] drawn;    /// the body and what it holds, as last seen
    bool unseen;                /// by the player: nothing that hangs on this body may give it away
}

/// How a body stood at one moment, for whatever shows it later. The bones are copied: they lie in memory that the next picture fills again.
Points leftBehind(const Points now)
{
    Points then = {chest: now.chest, shoulder: now.shoulder, elbow: now.elbow, hand: now.hand, tip: now.tip, leftHand: now.leftHand, feet: now.feet, head: now.head,
        knees: now.knees, ankles: now.ankles, lifted: now.lifted, waist: now.waist, leftShoulder: now.leftShoulder, leftElbow: now.leftElbow, ahead: now.ahead,
        backFound: now.backFound, shouldersFound: now.shouldersFound, place: now.place, unseen: now.unseen};
    auto parts = now.drawn.dup;
    const(Mat4)[] from, to;
    foreach (ref part; parts)
        if (part.bones.length)
        {
            if (part.bones !is from)            // clothes stand as the body does
            {
                from = part.bones;
                to = from.idup;
            }
            part.bones = to;
        }
    then.drawn = parts;
    return then;
}

/// The two arms meet at the chest on rigs without WoW attachment 34.
private int common(const Bone[] bones, int a, int b)
{
    while (a != b)
    {
        if (a > b)
            a = bones[a].parent;
        else
            b = bones[b].parent;
    }
    return a;
}

/// A fist holds a blade as it would hold a sword: before it, and leaning a little out along the arm. Bodies look along x at rest. The lean is ours.
private Vec3 aheadOf(const Bone[] bones, int hand, const ref Mat4 place)
{
    enum float lean = 0.55f;
    const elbow = bones[hand].parent;
    const arm = elbow < 0 ? Vec3.init : normalized(bones[hand].pivot - bones[elbow].pivot);
    return normalized(place.transformPoint(Vec3(1, 0, 0) + arm * lean) - place.transformPoint(Vec3.init), Vec3(1, 0, 0));
}

Points pointsOf(const Bone[] bones, const Attachment[] points, uint main, uint off,
    int blade, Vec3 tip, const ref Mat4 place, const Mat4[] matrices)
{
    Points result;
    result.feet = place.transformPoint(Vec3.init);
    int right = -1, left = -1;
    bool chest;
    foreach (ref p; points)
    {
        if (p.id == 34)
        {
            result.chest = (place * matrices[p.bone]).transformPoint(p.position);
            chest = true;
        }
        if (p.id == off)
        {
            left = p.bone;
            result.leftHand = (place * matrices[left]).transformPoint(p.position);
        }
        if (p.id != main)
            continue;
        right = p.bone;
        const hand = place * matrices[right];
        result.hand = hand.transformPoint(p.position);
        result.tip = blade < 0 ? result.hand : (place * matrices[blade]).transformPoint(tip);
        const elbow = bones[right].parent;
        result.ahead = blade < 0 ? aheadOf(bones, right, hand) : normalized(result.tip - result.hand, Vec3(1, 0, 0));
        if (elbow >= 0)
        {
            result.elbow = (place * matrices[elbow]).transformPoint(bones[elbow].pivot);
            const shoulder = bones[elbow].parent;
            if (shoulder >= 0)
                result.shoulder = (place * matrices[shoulder]).transformPoint(bones[shoulder].pivot);
        }
    }
    const skull = bones.find(BoneRole.head);
    enum float crown = 0.17f;       // ours, yards from the neck's end to where a horn begins
    result.head = skull < 0 ? result.feet : (place * matrices[skull]).transformPoint(bones[skull].pivot + Vec3(0, 0, crown));
    const waist = bones.find(BoneRole.waist);
    if (waist >= 0)
    {
        result.waist = (place * matrices[waist]).transformPoint(bones[waist].pivot);
        result.backFound = true;
    }
    if (left >= 0 && right >= 0 && bones[left].parent >= 0 && bones[right].parent >= 0)
    {
        const lower = bones[left].parent, joint = bones[lower].parent;
        result.leftElbow = (place * matrices[lower]).transformPoint(bones[lower].pivot);
        if (joint >= 0 && bones[bones[right].parent].parent >= 0)
        {
            result.leftShoulder = (place * matrices[joint]).transformPoint(bones[joint].pivot);
            result.shouldersFound = true;
        }
    }
    if (!chest)
    {
        const joint = common(bones, right, left);
        result.chest = joint < 0 ? place.transformPoint(Vec3.init)
            : (place * matrices[joint]).transformPoint(bones[joint].pivot);
    }
    return result;
}
