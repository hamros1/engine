/// Cuts a body into the parts that clothes hide: its skin by joints, and what is worn over the skin, piece by piece as it was modelled.
module engine.client.view.bodycut;

import engine.assets.animation : Bone, BoneRole, find;
import engine.assets.model : Model, Part;
import engine.core.math : Vec3;
import std.algorithm : canFind;

/// What a piece of clothing can hide. The face and the neck stay: nothing covers them on all sides. Ours.
enum BodyPart : ubyte
{
    shown,          /// never hidden
    body,           /// the trunk and the arms, with what is worn on them and round the neck
    waist,          /// the skin of the hips, or the top of trousers that are the skin
    hands,
    legs,
    feet,
    hair,           /// everything on the head but the face
    longHair,       /// the hair that falls lower than the shoulders
    before,         /// what hangs from the hips in front and at the sides: skirts, belts, pouches
    behind,         /// what hangs from the back: tails, cables, wings of a coat
    mouth,          /// what is worn before the mouth: a veil, a mask
}

/// All of a body as one part, for whoever wears nothing. The parts in which it lies once more have the numbers after it.
enum ushort wholeBody = 1;

ushort shapeOf(BodyPart part) pure nothrow @nogc @safe
{
    return cast(ushort)(10 + part);
}

/// Which part each joint moves.
private BodyPart[] partsOf(const Bone[] bones, const int[2] hands, const int[2] knees, const int[2] ankles)
{
    const spine = bones.find(BoneRole.spine), hips = parentOf(bones, spine), neck = parentOf(bones, bones.find(BoneRole.head));
    auto all = new BodyPart[bones.length];
    foreach (i, ref bone; bones)
    {
        const joint = cast(int) i;
        if (joint == neck)
            all[i] = BodyPart.shown;
        else if (joint == hips)
            all[i] = BodyPart.waist;
        else if (joint == spine)
            all[i] = BodyPart.body;
        else if (hands[].canFind(joint))
            all[i] = BodyPart.hands;
        else if (knees[].canFind!(knee => knee >= 0 && bones[knee].parent == joint))
            all[i] = BodyPart.legs;
        else if (ankles[].canFind(joint))
            all[i] = BodyPart.feet;
        else if (bone.parent >= 0)
            all[i] = all[bone.parent];
    }
    return all;
}

private int parentOf(const Bone[] bones, int joint)
{
    return joint < 0 ? -1 : bones[joint].parent;
}

/// Triangles that hang together, wherever they have a corner in the same place.
private struct Piece
{
    size_t[] triangles;
    size_t[] on;                /// by joint: how many of them it moves
    Vec3 middle = Vec3(0, 0, 0);
    float top = -float.infinity, foot = float.infinity, front = -float.infinity;
    bool isSkin;                /// the body itself, or the face

    bool holds(const bool[] joints) const
    {
        size_t those, all;
        foreach (i, number; on)
        {
            all += number;
            those += joints[i] ? number : 0;
        }
        return those * 2 > all;
    }
}

private Piece[] piecesOf(const ref Model model, const int[] joints, size_t bones)
{
    uint[Vec3] places;
    auto place = new uint[model.vertices.length], up = new uint[model.vertices.length];
    foreach (i, ref vertex; model.vertices)
    {
        up[i] = cast(uint) i;
        place[i] = places.require(vertex.position + Vec3(0, 0, 0), cast(uint) i);
    }
    uint first(uint one)
    {
        while (up[one] != one)
            one = up[one] = up[up[one]];
        return one;
    }
    for (size_t i; i < model.indices.length; i += 3)
        foreach (k; 1 .. 3)
            up[first(place[model.indices[i + k]])] = first(place[model.indices[i]]);
    Piece[] all;
    size_t[uint] numbers;
    foreach (triangle, joint; joints)
    {
        const root = first(place[model.indices[triangle * 3]]);
        const number = numbers.require(root, all.length);
        if (number == all.length)
            all ~= Piece(null, new size_t[bones]);
        auto piece = &all[number];
        piece.triangles ~= triangle;
        piece.on[joint]++;
        foreach (corner; model.indices[triangle * 3 .. triangle * 3 + 3])
        {
            const at = model.vertices[corner].position;
            piece.middle = piece.middle + at * (1.0f / 3);
            piece.top = at.z > piece.top ? at.z : piece.top;
            piece.foot = at.z < piece.foot ? at.z : piece.foot;
            piece.front = at.x > piece.front ? at.x : piece.front;
        }
    }
    foreach (ref piece; all)
        piece.middle = piece.middle * (1.0f / piece.triangles.length);
    return all;
}

/// A triangle belongs to the joint that holds its first corner most. The largest piece on the back is the skin of the body, and the largest on the head the face.
/// Of the skin each triangle goes with its joint. So it is with what is worn on the limbs, but whatever hangs from the trunk or the head stays whole.
void cut(ref Model model, const Bone[] bones, const int[2] hands, const int[2] knees, const int[2] ankles)
    in (model.parts.length == 1)
{
    enum float behindBy = 0.05f;            // ours, yards: a belt goes round the middle and is not behind
    enum float toTheEyes = 0.09f;           // ours, yards above the joint of the head
    const parts = partsOf(bones, hands, knees, ankles);
    const head = bones.find(BoneRole.head), spine = bones.find(BoneRole.spine), neck = parentOf(bones, head), chest = parentOf(bones, neck);
    auto joints = new int[model.indices.length / 3];
    foreach (i, ref joint; joints)
    {
        const corner = &model.vertices[model.indices[i * 3]];
        size_t most;
        foreach (k, weight; corner.weights)
            if (weight > corner.weights[most])
                most = k;
        joint = corner.bones[most];
    }
    // the joints of the head, of the back with the neck, of that with the hips, and of all that with the thighs
    auto onHead = new bool[bones.length], onBack = new bool[bones.length], onTrunk = new bool[bones.length], onAll = new bool[bones.length];
    float hip = float.infinity;
    foreach (i, ref bone; bones)
    {
        onHead[i] = i == head || bone.parent >= 0 && onHead[bone.parent];
        const isThigh = knees[].canFind!(knee => knee >= 0 && bones[knee].parent == cast(int) i);
        if (isThigh && bone.pivot.z < hip)
            hip = bone.pivot.z;
        onTrunk[i] = spine >= 0 && bones[spine].parent == i;
        onAll[i] = isThigh;
    }
    for (int joint = neck; joint >= 0 && spine >= 0; joint = bones[joint].parent)
    {
        onBack[joint] = true;
        if (joint == spine)
            break;
    }
    foreach (i; 0 .. bones.length)
    {
        onTrunk[i] |= onBack[i];
        onAll[i] |= onTrunk[i];
    }
    auto pieces = piecesOf(model, joints, bones.length);
    Piece* skin, face;
    foreach (ref piece; pieces)
    {
        if (piece.holds(onHead))
            face = !face || piece.triangles.length > face.triangles.length ? &piece : face;
        else if (chest >= 0 && piece.on[chest])
            skin = !skin || piece.triangles.length > skin.triangles.length ? &piece : skin;
    }
    if (skin)
        skin.isSkin = true;
    if (face)
        face.isSkin = true;
    BodyPart wholeOf(const ref Piece piece)
    {
        if (piece.isSkin)
            return BodyPart.shown;
        if (piece.holds(onHead) && piece.top < bones[head].pivot.z + toTheEyes && piece.middle.x > bones[head].pivot.x)
            return BodyPart.mouth;
        if (piece.holds(onHead))
            return chest >= 0 && piece.foot < bones[chest].pivot.z && piece.middle.x < bones[chest].pivot.x ? BodyPart.longHair : BodyPart.hair;
        // a charm at the belt goes with a thigh and yet hangs behind; whatever else lies on a thigh alone, below the hips, is of the leg
        if (spine >= 0 && piece.holds(onAll) && piece.front < bones[spine].pivot.x - behindBy)
            return BodyPart.behind;
        if (spine < 0 || !piece.holds(onAll) || piece.top < hip && !piece.holds(onTrunk))
            return BodyPart.shown;
        return piece.middle.x < bones[spine].pivot.x - behindBy ? BodyPart.behind : piece.holds(onBack) ? BodyPart.body : BodyPart.before;
    }
    uint[][BodyPart.max + 1] sorted;
    foreach (ref piece; pieces)
    {
        const whole = wholeOf(piece);
        foreach (triangle; piece.triangles)
            sorted[whole ? whole : parts[joints[triangle]]] ~= model.indices[triangle * 3 .. triangle * 3 + 3];
    }
    const material = model.parts[0].material;
    Part all = {shape: wholeBody, indexCount: cast(uint) model.indices.length, material: material};
    model.parts = [all];
    auto indices = model.indices.dup;
    foreach (part, some; sorted)
        if (some.length)
        {
            Part one = {shape: shapeOf(cast(BodyPart) part), firstIndex: cast(uint) indices.length, indexCount: cast(uint) some.length, material: material};
            model.parts ~= one;
            indices ~= some;
        }
    model.indices = indices;
}

version (unittest)
{
    import engine.assets.model : Vertex;

    // the root, the hips, the back, the neck, the head, a hand on the back, a thigh, a shin and a foot
    private immutable Bone[9] joints = [Bone(-1, Vec3(0, 0, 0), BoneRole.root), Bone(0, Vec3(0, 0, 1), BoneRole.waist), Bone(1, Vec3(0, 0, 1.2f), BoneRole.spine), Bone(2, Vec3(0, 0, 1.5f)),
        Bone(3, Vec3(0, 0, 1.6f), BoneRole.head), Bone(2, Vec3(0, 1, 1.4f)), Bone(1, Vec3(0, 0.1f, 0.9f)), Bone(6, Vec3(0, 0.1f, 0.5f)), Bone(7, Vec3(0, 0.1f, 0.1f))];

    /// Triangles in a row, each with an edge of the one before it, by the joints that move them.
    private void add(ref Model model, Vec3 at, const size_t[] by)
    {
        foreach (i, joint; by)
        {
            foreach (k; 0 .. 3)
            {
                Vertex corner = {position: at + Vec3(0, 0.01f, 0) * (i + k)};
                corner.bones[1] = cast(ubyte) joint;
                corner.weights = [100, 155, 0, 0];
                model.indices ~= cast(uint) model.vertices.length;
                model.vertices ~= corner;
            }
        }
        Part part = {indexCount: cast(uint) model.indices.length};
        model.parts = [part];
    }

    private uint count(const Model model, ushort shape)
    {
        foreach (ref part; model.parts)
            if (part.shape == shape)
                return part.indexCount / 3;
        return 0;
    }
}

unittest // The skin: the back is of the body, the hand of the hands, thigh and shin of the legs, the foot of the feet, the hips of the waist; root and neck stay, and so does the face
{
    Model model;
    model.add(Vec3(0, 0, 1), [0, 1, 2, 3, 5, 6, 7, 8]);
    model.add(Vec3(0, 5, 1.7f), [4, 4]);
    model.cut(joints, [5, -1], [7, -1], [8, -1]);
    assert(count(model, wholeBody) == 10 && count(model, shapeOf(BodyPart.shown)) == 4 && count(model, shapeOf(BodyPart.waist)) == 1);
    assert(count(model, shapeOf(BodyPart.body)) == 1 && count(model, shapeOf(BodyPart.hands)) == 1 && count(model, shapeOf(BodyPart.legs)) == 2 && count(model, shapeOf(BodyPart.feet)) == 1);
    assert(model.indices.length == 60);
}

unittest // Over it: a lock and a braid on the head, a skirt whose lower half goes with the thigh, a tail, a knee guard that goes with its joint, armour on the chest, a charm
// that hangs from the hips below the thighs' beginning, beads round the neck, a doll at the belt that goes with the thigh behind it,
// and a veil before the mouth
{
    Model model;
    model.add(Vec3(0, 0, 1), [1, 2, 2, 2]);
    model.add(Vec3(0, 5, 1.7f), [4, 4, 4]);
    model.add(Vec3(0, 10, 1.8f), [4]);
    model.add(Vec3(-0.2f, 15, 1.1f), [4, 4]);
    model.add(Vec3(0.1f, 20, 0.95f), [1, 6]);
    model.add(Vec3(-0.2f, 25, 0.95f), [1, 1, 6]);
    model.add(Vec3(0.1f, 30, 0.5f), [6, 7]);
    model.add(Vec3(0.1f, 35, 1.3f), [2, 2]);
    model.add(Vec3(0.1f, 40, 0.5f), [1]);
    model.add(Vec3(0.1f, 45, 1.5f), [3, 3]);
    model.add(Vec3(-0.2f, 50, 0.5f), [6]);
    model.add(Vec3(0.1f, 55, 1.65f), [4]);
    model.cut(joints, [5, -1], [7, -1], [8, -1]);
    assert(count(model, shapeOf(BodyPart.hair)) == 1 && count(model, shapeOf(BodyPart.longHair)) == 2 && count(model, shapeOf(BodyPart.before)) == 2 + 1 && count(model, shapeOf(BodyPart.behind)) == 3 + 1);
    assert(count(model, shapeOf(BodyPart.legs)) == 2 && count(model, shapeOf(BodyPart.body)) == 3 + 2 + 2 && count(model, shapeOf(BodyPart.waist)) == 1 && count(model, shapeOf(BodyPart.shown)) == 3);
    assert(count(model, shapeOf(BodyPart.mouth)) == 1);
}
