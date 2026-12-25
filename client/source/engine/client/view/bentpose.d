/// Bends a finished pose and sets both feet back on the ground.
module engine.client.view.bentpose;

import engine.assets.animation : Bone, BoneRole, find;
import engine.client.view.bodypose : BodyPose, toMatrices;
import engine.core.math : cross, dot, length, Mat4, normalized, Quat, Vec3;
import std.algorithm : clamp, max;
import std.math : abs, acos, PI, sqrt;

/// How the body is bent in one picture, against the way that its hips point.
struct Bend
{
    float sink = 0, twist = 0, forward = 0, aside = 0;      /// aside: to the left
    float nod = 0, tilt = 0;    /// of the head alone, forwards and to the left
    float[2] shoulders = 0;     /// how far the left and the right one are pushed back
    Vec3 sway;                  /// of the hips. The feet stay
    Vec3[2] steps;              /// of the left and the right foot

pure nothrow @nogc @safe:

    bool any() const { return this != Bend.init; }

    Bend times(float much) const { return Bend.init.plus(this, much); }

    Bend plus(const Bend b, float much = 1) const
    {
        Bend all = this;
        static foreach (i; 0 .. Bend.tupleof.length)
            static if (is(typeof(Bend.tupleof[i]) == float) || is(typeof(Bend.tupleof[i]) == Vec3))
                all.tupleof[i] = this.tupleof[i] + b.tupleof[i] * much;
            else
                foreach (k; 0 .. 2)
                    all.tupleof[i][k] = this.tupleof[i][k] + b.tupleof[i][k] * much;
        return all;
    }
}

/// The two legs of a body: hip, knee and ankle, or nothing where they cannot be found.
struct Legs
{
    int waist = -1;
    int[3][2] chains = [[-1, -1, -1], [-1, -1, -1]];
    int[2] shoulders = -1;      /// left and right: what hangs on the breast beside the neck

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
        int neck = find(bones, BoneRole.head);
        while (neck >= 0 && bones[neck].parent >= 0 && shoulders[0] < 0)
        {
            foreach (i, ref bone; bones)
                if (bone.parent == bones[neck].parent && i != neck && abs(bone.pivot.y) > 0.001f && bones[bone.parent].role != BoneRole.root)
                    shoulders[bone.pivot.y > 0 ? 0 : 1] = cast(int) i;
            neck = bones[neck].parent;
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
    const straight = Quat.around(Vec3(0, 1, 0), (bend.nod - bend.forward / 2) * degree) * Quat.around(Vec3(1, 0, 0), (bend.aside / 2 - bend.tilt) * degree);
    toMatrices(bones, pose, over * Quat.around(up, spine + twist / 2), straight * Quat.around(up, head - twist), matrices);
    foreach (s, bone; legs.shoulders)
        if (bone >= 0 && bend.shoulders[s])
        {
            const joint = matrices[bone].transformPoint(bones[bone].pivot);
            const pushed = Mat4.transform(joint, Quat.around(up, bend.shoulders[s] * degree * (s ? -1 : 1))) * Mat4.transform(-joint);
            foreach (i; 0 .. bones.length)
                if (hangsOn(bones, i, bone))
                    matrices[i] = pushed * matrices[i];
        }

    Vec3[3][2] was;
    foreach (l, chain; legs.chains)
        if (chain[0] >= 0)
            foreach (i, bone; chain)
                was[l][i] = matrices[bone].transformPoint(bones[bone].pivot);
    const middle = legs.waist < 0 ? Vec3.init : matrices[legs.waist].transformPoint(bones[legs.waist].pivot);
    Mat4 whole;
    void sink(float yards) { whole = Mat4.transform(middle + bend.sway - up * yards, Quat.around(up, twist / 2)) * Mat4.transform(-middle); }
    sink(bend.sink);
    if (bend.sway != Vec3.init || bend.steps[0] != Vec3.init || bend.steps[1] != Vec3.init)
        sink(bend.sink + tooFar(was, legs, bones, bend, whole));
    static Mat4[] old;                      // always in the same memory
    if (old.length < matrices.length)
        old.length = matrices.length;
    old[0 .. matrices.length] = matrices[];
    foreach (ref matrix; matrices)
        matrix = whole * matrix;
    foreach (l, chain; legs.chains)
    {
        if (chain[0] < 0)
            continue;
        const hip = whole.transformPoint(was[l][0]), step = bend.steps[bones[chain[0]].pivot.y > 0 ? 0 : 1], foot = was[l][2] + step;
        const slid = Mat4.transform(step);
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

private bool hangsOn(const Bone[] bones, size_t one, int other) @safe
{
    int at = cast(int) one;
    while (at > other)
        at = bones[at].parent;
    return at == other;
}

/// How much lower the hips must be, so that both feet can be where they are.
private float tooFar(const Vec3[3][2] was, const ref Legs legs, const Bone[] bones, const Bend bend, const Mat4 whole)
{
    float more = 0;
    foreach (l, chain; legs.chains)
    {
        if (chain[0] < 0)
            continue;
        const line = whole.transformPoint(was[l][0]) - was[l][2] - bend.steps[bones[chain[0]].pivot.y > 0 ? 0 : 1];
        const leg = (length(was[l][1] - was[l][0]) + length(was[l][2] - was[l][1])) * 0.9995f;
        const beside = line.x * line.x + line.y * line.y;
        if (beside < leg * leg)
            more = max(more, line.z - sqrt(leg * leg - beside));
    }
    return more;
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

unittest // Twisting turns the hips by half of it and moves no foot. Leaning forward puts the head in front.
{
    const turned = standing(Bend(0.1, 60));
    assert(length(turned[5] - figure[5].pivot) < 1e-3 && length(turned[8] - figure[8].pivot) < 1e-3);
    assert(abs(turned[3].x + 0.05) < 1e-4);        // the left hip goes back, by the sine of 30 degrees
    assert(standing(Bend(0, 0, 30))[2].x > 0.2 && standing(Bend(0, 0, 0, 30))[2].y > 0.2);
}

unittest // Hips that sway leave both feet. Legs of a yard that end 0.3 beside them let the hips down to the root of 1 - 0.09. A foot that steps takes only itself along
{
    Bend sways = {sway: Vec3(-0.3, 0, 0)};
    const at = standing(sways);
    foreach (side; [3, 6])
        assert(length(at[side + 2] - figure[side + 2].pivot) < 1e-3 && abs(at[side].x + 0.3) < 1e-4);
    assert(abs(at[0].z - sqrt(1 - 0.09)) < 0.01);
    Bend catches;
    catches.steps[1] = Vec3(-0.2, -0.1, 0.05);
    const steps = standing(catches);
    assert(length(steps[8] - figure[8].pivot - catches.steps[1]) < 1e-3 && length(steps[5] - figure[5].pivot) < 1e-3);
    assert(abs(sways.plus(sways.times(0.5)).sway.x + 0.45) < 1e-6 && !Bend.init.any && catches.any);
}
