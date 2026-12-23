/// Measure visible mesh surfaces in the bind pose. Store only the fitted planes and joints.
module engine.client.view.fitting;

import engine.assets.animation : Bone, BoneRole, find;
import engine.assets.model : Attachment, Model, Vertex;
import engine.core.math : cross, dot, length, Mat4, normalized, Vec3;
import std.algorithm : canFind, min, max;

struct Plate
{
    int bone;
    Vec3 centre, across, along, normal;
}

struct Fit
{
    Plate[] plates;
    int[2] knees = [-1, -1], ankles = [-1, -1];

    /// Find a wrist even if the attachment is on an extra child of the hand.
    private static int wrist(const Bone[] bones, int hand, BoneRole finger)
    {
        for (int i = hand; i >= 0; i = bones[i].parent)
            foreach (ref bone; bones)
                if (bone.role == finger && bone.parent == i)
                    return i;
        return hand;
    }

    /// The lower leg is the descending chain under each hip, beside the spine.
    private void legs(const Bone[] bones, int waist)
    {
        if (waist < 0)
            return;
        foreach (i, ref knee; bones)
        {
            const hip = knee.parent;
            if (hip < 0 || bones[hip].parent != waist || bones[hip].role == BoneRole.spine)
                continue;
            const side = bones[hip].pivot.y > bones[waist].pivot.y;
            const old = knees[side];
            if (knee.pivot.z < bones[hip].pivot.z && (old < 0 || knee.pivot.z < bones[old].pivot.z))
                knees[side] = cast(int)i;
        }
        foreach (side, knee; knees)
            foreach (i, ref ankle; bones)
                if (knee >= 0 && ankle.parent == knee && ankle.pivot.z < bones[knee].pivot.z &&
                    (ankles[side] < 0 || ankle.pivot.z < bones[ankles[side]].pivot.z))
                    ankles[side] = cast(int)i;
    }

    void measure(const Bone[] bones, const ref Model model, const ushort[] shapes, const uint[2] hands)
    {
        const spine = bones.find(BoneRole.spine), waist = bones.find(BoneRole.waist);
        const head = bones.find(BoneRole.head);
        legs(bones, waist);
        bool[] visible = new bool[model.vertices.length];
        foreach (ref part; model.parts)
            if (!part.shape || shapes.canFind(part.shape))
                foreach (index; model.indices[part.firstIndex .. part.firstIndex + part.indexCount])
                    visible[index] = true;
        Vec3[][] skin = new Vec3[][bones.length];
        foreach (i, ref vertex; model.vertices)
        {
            if (!visible[i])
                continue;
            size_t best;
            foreach (k, weight; vertex.weights)
                if (weight > vertex.weights[best])
                    best = k;
            const bone = vertex.bones[best];
            if (vertex.weights[best] && bone < bones.length)
                skin[bone] ~= vertex.position;
        }

        // Neck, spine and waist delimit the two panels on each side of the torso.
        if (spine >= 0 && waist >= 0 && head >= 0)
        {
            const neck = bones[head].parent;
            const chest = neck < 0 ? -1 : bones[neck].parent;
            if (chest >= 0)
            {
                Vec3[] torso;
                for (int i = chest; i >= 0; i = bones[i].parent)
                {
                    torso ~= skin[i];
                    if (i == spine)
                        break;
                }
                torso ~= skin[waist];
                const bottom = bones[waist].pivot.z, top = bones[neck].pivot.z;
                const middle = (top + bottom) / 2;
                foreach (side; [-1, 1])
                {
                    const normal = Vec3(side, 0, 0);
                    panel(chest, torso, Vec3(0, 0, middle), Vec3(0, 0, top), normal);
                    panel(spine, torso, Vec3(0, 0, bottom), Vec3(0, 0, middle), normal);
                }
            }
        }

        foreach (side, hand; hands)
            foreach (ref point; model.attachments)
                if (point.id == hand)
                {
                    const palm = wrist(bones, point.bone, side ? BoneRole.leftFinger : BoneRole.rightFinger);
                    const elbow = bones[palm].parent;
                    const shoulder = elbow < 0 ? -1 : bones[elbow].parent;
                    if (shoulder < 0)
                        continue;
                    const a = bones[shoulder].pivot, b = bones[elbow].pivot, c = bones[palm].pivot;
                    const front = Vec3(side ? 1 : -1, 0, 0);
                    const outward = normalized(cross(front, b - a));
                    const along = normalized(b - a);
                    float radius = 0;
                    foreach (p; skin[shoulder])
                        radius = max(radius, dot(p - a, outward));
                    const split = a + along * min(radius, length(b - a) / 2);
                    panel(shoulder, skin[shoulder], a - (split - a), split, outward);
                    panel(shoulder, skin[shoulder], split, b, outward);
                    panel(elbow, skin[elbow], b, c, normalized(cross(front, c - b)));
                }
    }

    private void panel(int bone, const Vec3[] skin, Vec3 start, Vec3 end, Vec3 normal)
    {
        const centre = (start + end) / 2;
        const axis = normalized(end - start), across = cross(axis, normal);
        float low = float.max, high = -float.max, depth = -float.max;
        foreach (p; skin)
        {
            if (dot(p - start, axis) < 0 || dot(p - end, axis) > 0)
                continue;
            low = min(low, dot(p - centre, across));
            high = max(high, dot(p - centre, across));
            depth = max(depth, dot(p - centre, normal));
        }
        if (high > low && start != end)
            plates ~= Plate(bone, centre + normal * depth + across * ((high + low) / 2),
                across * ((high - low) / 2), (end - start) / 2, normal);
    }

    /// A rigid shoulder piece shares the body's attachment transform.
    void shoulder(const Bone[] bones, const ref Attachment point, const Vertex[] mesh)
    {
        const joint = bones[point.bone].parent;
        foreach (ref plate; plates)
            if (plate.bone == joint || plate.bone == point.bone)
            {
                float depth = 0;
                foreach (ref v; mesh)
                    depth = max(depth, dot(point.position + v.position - plate.centre, plate.normal));
                plate.centre += plate.normal * depth;
                plate.bone = point.bone;
                return;
            }
    }

    void legsAt(const Bone[] bones, const(Mat4)[] matrices, const ref Mat4 place,
        out Vec3[2] tops, out Vec3[2] bases, out Vec3[2] feet) const
    {
        const ground = place.transformPoint(Vec3.init);
        foreach (side, knee; knees)
        {
            const ankle = ankles[side];
            tops[side] = knee < 0 ? ground : (place * matrices[knee]).transformPoint(bones[knee].pivot);
            bases[side] = ankle < 0 ? ground : (place * matrices[ankle]).transformPoint(bones[ankle].pivot);
            feet[side] = bases[side];           // the others stay on the ground when a foot is lifted
            bases[side].z = ground.z;
        }
    }
}
