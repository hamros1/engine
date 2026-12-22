/// Bends a finished pose and sets both feet back on the ground.
module engine.client.view.bentpose;

import engine.assets.animation : Bone, BoneRole;
import engine.client.view.bodypose : BodyPose, toMatrices;
import engine.core.math : cross, dot, length, Mat4, normalized, Quat, Vec3;
import std.algorithm : clamp, max;
import std.math : acos, PI, sqrt;

/// How the body is bent in one picture, against the way that its hips point.
struct Bend
{
    float sink = 0, twist = 0, forward = 0, aside = 0;      /// aside: to the left
    Vec3 shift;

    bool any() const pure nothrow @nogc @safe
    {
        return sink != 0 || twist != 0 || forward != 0 || aside != 0 || shift != Vec3.init;
    }
}

/// The two legs of a body: hip, knee and ankle, or nothing where they cannot be found.
struct Legs
{
    int waist = -1;
    int[3][2] chains = [[-1, -1, -1], [-1, -1, -1]];

    this(const Bone[] bones)
    {
        foreach (i, ref bone; bones)
            if (bone.role == BoneRole.waist)
                waist = cast(int) i;
        size_t found;
        foreach (i, ref knee; bones)
        {
            const hip = knee.parent;
            if (found == 2 || waist < 0 || hip < 0 || bones[hip].parent != waist || bones[hip].role == BoneRole.spine || knee.pivot.z >= bones[hip].pivot.z)
                continue;
            foreach (j, ref ankle; bones)
                if (ankle.parent == i && ankle.pivot.z < knee.pivot.z)
                {
                    chains[found++] = [hip, cast(int) i, cast(int) j];
                    break;
                }
        }
    }
}

/// The bones of a bent body. The feet stand where the clip puts them, and the knees make up for the hips.
void bent(const Bone[] bones, const ref Legs legs, const ref BodyPose pose, float spine, float head, const Bend bend, ref Mat4[] matrices)
{
    enum up = Vec3(0, 0, 1);
    enum float degree = PI / 180;
    if (!bend.any)
        return toMatrices(bones, pose, spine, head, matrices);
    // Half of the twist comes from the hips and half from the back. The eyes stay on the enemy.
    const twist = bend.twist * degree;
    const over = Quat.around(Vec3(0, 1, 0), bend.forward * degree) * Quat.around(Vec3(1, 0, 0), -bend.aside * degree);
    const straight = Quat.around(Vec3(0, 1, 0), -bend.forward * degree / 2) * Quat.around(Vec3(1, 0, 0), bend.aside * degree / 2);
    toMatrices(bones, pose, over * Quat.around(up, spine + twist / 2), straight * Quat.around(up, head - twist), matrices);

    Vec3[3][2] was;
    foreach (l, chain; legs.chains)
        if (chain[0] >= 0)
            foreach (i, bone; chain)
                was[l][i] = matrices[bone].transformPoint(bones[bone].pivot);
    const middle = legs.waist < 0 ? Vec3.init : matrices[legs.waist].transformPoint(bones[legs.waist].pivot);
    const whole = Mat4.transform(middle + bend.shift - up * bend.sink, Quat.around(up, twist / 2)) * Mat4.transform(-middle);
    const old = matrices.dup;
    foreach (ref matrix; matrices)
        matrix = whole * matrix;
    const slid = Mat4.transform(bend.shift);
    foreach (l, chain; legs.chains)
    {
        if (chain[0] < 0)
            continue;
        const hip = whole.transformPoint(was[l][0]), foot = was[l][2] + bend.shift;
        const knee = kneeBetween(hip, foot, length(was[l][1] - was[l][0]), length(was[l][2] - was[l][1]), was[l][1] - (was[l][0] + was[l][2]) * 0.5f);
        const thigh = Mat4.transform(hip, turnBetween(was[l][1] - was[l][0], knee - hip)) * Mat4.transform(-was[l][0]);
        const shin = Mat4.transform(knee, turnBetween(was[l][2] - was[l][1], foot - knee)) * Mat4.transform(-was[l][1]);
        foreach (i, ref bone; bones)
        {
            int at = cast(int) i;
            while (at >= 0 && at != chain[0] && at != chain[1] && at != chain[2])
                at = bones[at].parent;
            if (at >= 0)
                matrices[i] = (at == chain[0] ? thigh : at == chain[1] ? shin : slid) * old[i];
        }
    }
}

/// Where the knee is when hip and foot are given. It bends the way that it already does, or forwards.
private Vec3 kneeBetween(Vec3 hip, Vec3 foot, float upper, float lower, Vec3 bends) @safe
{
    const line = foot - hip;
    const far = clamp(length(line), 0.001f, (upper + lower) * 0.9999f);
    const along = normalized(line, Vec3(0, 0, -1));
    const from = clamp((upper * upper - lower * lower + far * far) / (2 * far), -upper, upper);
    const ahead = Vec3(1, 0, 0);
    auto side = bends - along * dot(bends, along);
    if (length(side) < 0.02f)           // ours, yards: a straight leg does not say
        side = side + ahead - along * dot(ahead, along);
    return hip + along * from + normalized(side, ahead) * sqrt(max(0, upper * upper - from * from));
}

private Quat turnBetween(Vec3 a, Vec3 b) @safe
{
    const from = normalized(a), to = normalized(b);
    const axis = cross(from, to);
    return length(axis) < 1e-6f ? Quat.init : Quat.around(normalized(axis), acos(clamp(dot(from, to), -1, 1)));
}

version (unittest)
{
    import std.math : abs;

    /// Hips at 1, knees at 0.5, slightly in front, and feet on the ground. The spine beside the legs, and a head.
    private Bone[] figure()
    {
        return [Bone(-1, Vec3(0, 0, 1), BoneRole.waist), Bone(0, Vec3(0, 0, 1.1), BoneRole.spine), Bone(1, Vec3(0, 0, 1.6), BoneRole.head),
            Bone(0, Vec3(0, 0.1, 1)), Bone(3, Vec3(0.05, 0.1, 0.5)), Bone(4, Vec3(0, 0.1, 0)),
            Bone(0, Vec3(0, -0.1, 1)), Bone(6, Vec3(0.05, -0.1, 0.5)), Bone(7, Vec3(0, -0.1, 0))];
    }

    private Vec3[] standing(const Bend bend)
    {
        const bones = figure;
        const legs = Legs(bones);
        BodyPose pose;
        pose.joints.length = bones.length;
        Mat4[] matrices;
        bent(bones, legs, pose, 0, 0, bend, matrices);
        Vec3[] at;
        foreach (i, ref bone; bones)
            at ~= matrices[i].transformPoint(bone.pivot);
        return at;
    }
}

unittest // A quarter yard down: the hips sink, the feet stay, the bones keep their length and the knees go forward.
{
    const legs = Legs(figure);
    assert(legs.waist == 0 && legs.chains == [[3, 4, 5], [6, 7, 8]]);
    const at = standing(Bend(0.25));
    assert(abs(at[0].z - 0.75) < 1e-4 && abs(at[2].z - 1.35) < 1e-4);
    foreach (side; [3, 6])
    {
        assert(length(at[side + 2] - figure[side + 2].pivot) < 1e-3);
        assert(abs(length(at[side + 1] - at[side]) - length(figure[side + 1].pivot - figure[side].pivot)) < 1e-3);
        assert(at[side + 1].x > 0.3);
    }
}

unittest // Twisting turns the hips by half of it and moves no foot. A slide takes the feet along. Leaning forward puts the head in front.
{
    const turned = standing(Bend(0.1, 60));
    assert(length(turned[5] - figure[5].pivot) < 1e-3 && length(turned[8] - figure[8].pivot) < 1e-3);
    assert(abs(turned[3].x + 0.05) < 1e-4);        // the left hip goes back, by the sine of 30 degrees
    const slid = standing(Bend(0, 0, 0, 0, Vec3(-0.5, 0, 0)));
    assert(abs(slid[5].x + 0.5) < 1e-3 && abs(slid[0].x + 0.5) < 1e-3);
    assert(standing(Bend(0, 0, 30))[2].x > 0.2 && standing(Bend(0, 0, 0, 30))[2].y > 0.2);
}
