/// Clothes on a body: meshes on the same joints that move with it, and the parts of the body under them that are then not drawn.
module engine.client.view.clothing;

import engine.assets.animation : Bone, BoneRole, find;
import engine.assets.model : Model, Part, TextureSlot;
import engine.client.view.fighter : Fighter;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.itemdefs : ItemPlace;
import engine.game.looks : LookDef, LookId;
import engine.scene.frame : AssetId, Fill, Instance;
import std.algorithm : canFind, filter;
import std.array : array;

/// The mesh brings its own colours and has the joints of the bodies.
@Table("clothes") struct ClothesDef
{
    @Key @Numbered uint id;
    @Ref!LookDef LookId look;
    ItemPlace place;                /// that part of the body is not drawn under it
    @MaxLength(80) string mesh;
}

struct Garment
{
    uint look;
    ItemPlace place;
    AssetId model;
    const(Fill)[] fills;
}

/// What the picture with the colours of a mesh is called.
string coloursOf(string mesh) @safe
{
    return mesh ~ " own";
}

const(Garment)[] garmentsOf(const ClothesDef[] rows)
{
    Garment[] all;
    foreach (ref row; rows)
        all ~= Garment(row.look.value, row.place, AssetId.of(row.mesh), [Fill(TextureSlot.other, AssetId.of(coloursOf(row.mesh)))]);
    return all;
}

// A body that is cut has all of itself as one part, for whoever wears nothing, and once more in pieces.
enum ushort wholeBody = 1;
private enum ushort alwaysShown = 2;
private immutable ItemPlace[4] cutPlaces = [ItemPlace.body, ItemPlace.hands, ItemPlace.legs, ItemPlace.feet];

private ushort shapeOf(ItemPlace place) pure nothrow @nogc @safe
{
    return place ? cast(ushort)(10 + place) : alwaysShown;
}

/// Which place covers what hangs on each joint. The head, the neck and the hips stay.
private ItemPlace[] coveredBy(const Bone[] bones, const int[2] hands, const int[2] knees, const int[2] ankles)
{
    const spine = bones.find(BoneRole.spine), head = bones.find(BoneRole.head), neck = head < 0 ? -1 : bones[head].parent;
    auto all = new ItemPlace[bones.length];
    foreach (i, ref bone; bones)
    {
        const joint = cast(int) i;
        if (joint == neck)
            all[i] = ItemPlace.none;
        else if (joint == spine)
            all[i] = ItemPlace.body;
        else if (hands[].canFind(joint))
            all[i] = ItemPlace.hands;
        else if (knees[].canFind!(knee => knee >= 0 && bones[knee].parent == joint))
            all[i] = ItemPlace.legs;
        else if (ankles[].canFind(joint))
            all[i] = ItemPlace.feet;
        else if (bone.parent >= 0)
            all[i] = all[bone.parent];
    }
    return all;
}

/// A triangle belongs to the joint that holds its first corner most.
void cut(ref Model model, const Bone[] bones, const int[2] hands, const int[2] knees, const int[2] ankles)
    in (model.parts.length == 1)
{
    const places = coveredBy(bones, hands, knees, ankles);
    const material = model.parts[0].material;
    uint[][ItemPlace.max + 1] pieces;
    for (size_t i; i < model.indices.length; i += 3)
    {
        const corner = &model.vertices[model.indices[i]];
        size_t most;
        foreach (k, weight; corner.weights)
            if (weight > corner.weights[most])
                most = k;
        pieces[places[corner.bones[most]]] ~= model.indices[i .. i + 3];
    }
    Part part = {shape: wholeBody, indexCount: cast(uint) model.indices.length, material: material};
    model.parts = [part];
    auto indices = model.indices.dup;
    foreach (place, piece; pieces)
        if (piece.length)
        {
            Part one = {shape: shapeOf(cast(ItemPlace) place), firstIndex: cast(uint) indices.length, indexCount: cast(uint) piece.length, material: material};
            model.parts ~= one;
            indices ~= piece;
        }
    model.indices = indices;
}

/// The body first, then what it holds, and now what it wears. Who has become something else altogether wears nothing, and neither do hands that are weapons.
Instance[] clothed(Instance[] body_, const ref Fighter fighter, const Garment[] all, const uint[] looks, bool armed)
{
    if (!fighter.isCut || !body_.length || body_[0].model != fighter.model)
        return body_;
    bool[ItemPlace.max + 1] covered;
    Instance[] worn;
    foreach (look; looks)
        foreach (ref garment; all)
        {
            if (garment.look != look || garment.place == ItemPlace.hands && armed)
                continue;
            Instance one = {model: garment.model, place: body_[0].place, fills: garment.fills, bones: body_[0].bones};
            worn ~= one;
            covered[garment.place] = true;
        }
    if (!worn.length)
        return body_;
    ushort[] shapes = [alwaysShown];
    foreach (place; cutPlaces)
        if (!covered[place])
            shapes ~= shapeOf(place);
    body_[0].shapes = shapes;
    return body_ ~ worn;
}

/// The same body with one look more, in place of what is worn there now. Without a garment for it nothing changes.
Instance[] trying(Instance[] body_, const ref Fighter fighter, const Garment[] all, const uint[] looks, bool armed, uint tried)
{
    const wanted = all.filter!(one => one.look == tried).array;
    if (!wanted.length || !body_.length)
        return body_;
    auto bare = body_.filter!(one => !all.canFind!(garment => garment.model == one.model)).array;
    bare[0].shapes = fighter.shapes;
    const others = looks.filter!(look => !all.canFind!(garment => garment.look == look && garment.place == wanted[0].place)).array;
    return clothed(bare, fighter, all, others ~ tried, armed);
}

version (unittest)
{
    import engine.assets.model : Vertex;
    import engine.core.math : Vec3;

    // the root, the hips, the back, the neck, the head, a hand on the back, a thigh, a shin and a foot, each with one triangle
    private immutable Bone[9] joints = [Bone(-1, Vec3(0, 0, 0), BoneRole.root), Bone(0, Vec3(0, 0, 1), BoneRole.waist), Bone(1, Vec3(0, 0, 1.2f), BoneRole.spine), Bone(2, Vec3(0, 0, 1.5f)),
        Bone(3, Vec3(0, 0, 1.6f), BoneRole.head), Bone(2, Vec3(0, 1, 1.4f)), Bone(1, Vec3(0, 0.1f, 0.9f)), Bone(6, Vec3(0, 0.1f, 0.5f)), Bone(7, Vec3(0, 0.1f, 0.1f))];

    private Model doll()
    {
        Model model;
        foreach (i; 0 .. joints.length)
        {
            Vertex corner;
            corner.bones[1] = cast(ubyte) i;
            corner.weights = [100, 155, 0, 0];
            model.vertices ~= [corner, corner, corner];
            model.indices ~= [cast(uint)(i * 3), cast(uint)(i * 3 + 1), cast(uint)(i * 3 + 2)];
        }
        Part part = {indexCount: cast(uint) model.indices.length};
        model.parts = [part];
        return model;
    }
}

unittest // Nine triangles: the back is of the body, the hand of the hands, thigh and shin of the legs, the foot of the feet; root, hips, neck and head stay
{
    auto model = doll();
    model.cut(joints, [5, -1], [7, -1], [8, -1]);
    uint count(ushort shape)
    {
        foreach (ref part; model.parts)
            if (part.shape == shape)
                return part.indexCount / 3;
        return 0;
    }
    assert(count(wholeBody) == 9 && count(alwaysShown) == 4);
    assert(count(shapeOf(ItemPlace.body)) == 1 && count(shapeOf(ItemPlace.hands)) == 1 && count(shapeOf(ItemPlace.legs)) == 2 && count(shapeOf(ItemPlace.feet)) == 1);
    assert(model.indices.length == 54);
}

unittest // A coat hides the body under it, and gloves only hands that are no weapon. Another coat is tried on in place of the first, and the boots stay on
{
    Fighter fighter = {model: AssetId.of("doll"), shapes: [wholeBody], isCut: true};
    const all = garmentsOf([ClothesDef(1, LookId(7), ItemPlace.body, "coat"), ClothesDef(2, LookId(8), ItemPlace.hands, "gloves"),
        ClothesDef(3, LookId(9), ItemPlace.body, "other"), ClothesDef(4, LookId(10), ItemPlace.feet, "boots")]);
    Instance[] body_()
    {
        Instance one = {model: fighter.model, shapes: fighter.shapes}, sword = {model: AssetId.of("sword")};
        return [one, sword];
    }
    assert(clothed(body_, fighter, all, [3], false).length == 2 && clothed(body_, fighter, all, [3], false)[0].shapes == [wholeBody]);
    auto dressed = clothed(body_, fighter, all, [7, 8, 10], false);
    assert(dressed.length == 5 && dressed[0].shapes == [alwaysShown, shapeOf(ItemPlace.legs)]);
    const armed = clothed(body_, fighter, all, [7, 8, 10], true);
    assert(armed.length == 4 && armed[0].shapes == [alwaysShown, shapeOf(ItemPlace.hands), shapeOf(ItemPlace.legs)]);
    const tried = trying(dressed, fighter, all, [7, 8, 10], false, 9);
    assert(tried.length == 5 && tried.canFind!(one => one.model == AssetId.of("other")) && !tried.canFind!(one => one.model == AssetId.of("coat")));
    assert(trying(dressed, fighter, all, [7, 8, 10], false, 55) == dressed);
    dressed[0].model = AssetId.of("something else");
    assert(clothed(dressed[0 .. 2], fighter, all, [7], false).length == 2);
}
