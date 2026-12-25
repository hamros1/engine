/// Where every bone is at one moment, and how two such moments mix.
module engine.client.view.bodypose;

import engine.assets.animation : Bone, BoneMotion, BoneRole, Clip, Track;
import engine.core.math : Mat4, Quat, turnBetween, Vec3;

/// Each bone against its parent.
struct BodyPose
{
    struct Joint
    {
        Vec3 move;
        Quat turn;
        Vec3 size = Vec3(1, 1, 1);
    }

    Joint[] joints;

    void copy(const BodyPose other)
    {
        joints.length = other.joints.length;
        joints[] = other.joints[];
    }
}

/// The clip at that time in milliseconds. Before its first key a bone is as in the first, after the last as in the last.
void sample(const ref Clip clip, float time, ref BodyPose pose)
{
    pose.joints.length = clip.bones.length;
    foreach (i, ref motion; clip.bones)
    {
        auto joint = &pose.joints[i];
        put(joint.move, motion.move, time, Vec3.init);
        put(joint.turn, motion.turn, time, Quat.init);
        put(joint.size, motion.size, time, Vec3(1, 1, 1));
    }
}

/// The value at that time, into its place: a thousand bones ask for it in every picture.
private void put(T)(ref T value, const ref Track!T track, float time, T rest)
{
    if (track.times.length == 0)
    {
        value = rest;
        return;
    }
    size_t low = 0, high = track.times.length;      // the first key after the time
    while (low < high)
    {
        const middle = (low + high) / 2;
        if (track.times[middle] <= time)
            low = middle + 1;
        else
            high = middle;
    }
    if (low == 0 || low == track.times.length)
    {
        value = track.values[low ? low - 1 : 0];
        return;
    }
    const from = track.times[low - 1], to = track.times[low];
    const share = (time - from) / (to - from);
    static if (is(T == Quat))
        turnBetween(track.values[low - 1], track.values[low], share, value);
    else
        put(value, track.values[low - 1], track.values[low], share);
}

private void put(ref Vec3 value, const ref Vec3 from, const ref Vec3 to, float share)
{
    static foreach (i; 0 .. 3)
        value.tupleof[i] = from.tupleof[i] * (1 - share) + to.tupleof[i] * share;
}

/// Goes from the pose towards the other by that share.
void mix(ref BodyPose.Joint joint, const ref BodyPose.Joint other, float share)
{
    put(joint.move, joint.move, other.move, share);
    turnBetween(joint.turn, other.turn, share, joint.turn);
    put(joint.size, joint.size, other.size, share);
}

/// Takes these bones from the other pose, such as the fingers of a hand that holds something.
void take(ref BodyPose pose, const BodyPose other, const bool[] which)
{
    foreach (i, ref joint; pose.joints)
        if (which[i])
            joint = other.joints[i];
}

/// The matrix of each bone, from the model at rest to the model as it stands. The spine and the head turn to the left by
/// those angles, in radians, with all that hangs on them.
void toMatrices(const Bone[] bones, const ref BodyPose pose, float spine, float head, ref Mat4[] matrices)
{
    enum up = Vec3(0, 0, 1);
    toMatrices(bones, pose, Quat.around(up, spine), Quat.around(up, head), matrices);
}

/// The same with any turn.
void toMatrices(const Bone[] bones, const ref BodyPose pose, Quat spine, Quat head, ref Mat4[] matrices)
in (pose.joints.length == bones.length)
{
    matrices.length = bones.length;
    foreach (i, ref bone; bones)
    {
        const joint = &pose.joints[i];
        const own = Mat4.transform(bone.pivot + joint.move, joint.turn, joint.size).after(-bone.pivot);
        matrices[i] = bone.parent < 0 ? own : matrices[bone.parent] * own;
        const twist = bone.role == BoneRole.spine ? spine : bone.role == BoneRole.head ? head : Quat.init;
        if (twist != Quat.init)
        {
            const centre = matrices[i].transformPoint(bone.pivot);
            matrices[i] = Mat4.transform(centre, twist).after(-centre) * matrices[i];
        }
    }
}

/// Which bones hang on one with that role, itself included.
bool[] below(const Bone[] bones, BoneRole role)
{
    auto result = new bool[bones.length];
    foreach (i, ref bone; bones)
        result[i] = bone.role == role || bone.parent >= 0 && result[bone.parent];
    return result;
}

version (unittest)
{
    import engine.core.math : length;
    import std.math : PI_2;

    private bool near(Vec3 a, Vec3 b)
    {
        return length(a - b) < 1e-4;
    }

    private enum up = Vec3(0, 0, 1);
}

unittest // an arm of two bones: the lower turns by a quarter in a second, then the spine turns too
{
    const bones = [Bone(-1, Vec3(0, 0, 1), BoneRole.spine), Bone(0, Vec3(1, 0, 1))];
    Clip clip = {length: 1000};
    clip.bones = [BoneMotion.init, BoneMotion(Track!Vec3([0, 1000], [Vec3.init, Vec3(0, 0, 2)]),
        Track!Quat([0, 1000], [Quat.init, Quat.around(up, PI_2)]))];
    BodyPose pose;
    Mat4[] matrices;
    const hand = Vec3(2, 0, 1);

    sample(clip, 1000, pose);
    toMatrices(bones, pose, 0, 0, matrices);
    assert(near(matrices[1].transformPoint(hand), Vec3(1, 1, 3)));      // round the elbow at (1, 0), and two up
    sample(clip, 500, pose);
    toMatrices(bones, pose, 0, 0, matrices);
    assert(near(matrices[1].transformPoint(Vec3(1, 0, 1)), Vec3(1, 0, 2)));
    sample(clip, 9000, pose);
    toMatrices(bones, pose, PI_2, 0, matrices);
    assert(near(matrices[1].transformPoint(hand), Vec3(-1, 1, 3)));     // the whole arm a quarter further

    assert(below([Bone(-1), Bone(0, Vec3.init, BoneRole.spine), Bone(1), Bone(0)], BoneRole.spine) == [false, true, true, false]);
}
