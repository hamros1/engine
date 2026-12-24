/// What somebody wears at the belt or pulls behind them. Its shape is a thing of thing_pieces, as those of the places are.
module engine.client.view.carrying;

import engine.assets.animation : Bone, BoneRole, find;
import engine.client.view.attachments : Points;
import engine.core.math : Mat4, Quat, Vec3;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.looks : LookDef, LookId;
import engine.scene.frame : AssetId, Instance;

/// Belt: from the waist, and always upright. Behind: on the ground, in the way that the body looks.
enum Hang : ubyte { belt, behind }

@Table("look_shapes") struct LookShapeDef
{
    @Key @Numbered uint id;
    @Ref!LookDef LookId look;
    @MaxLength(24) string thing;
    Hang hang;
    Vec3 offset;            /// yards: ahead, to the left, up
}

/// Nothing on whoever is hidden, not even for their own friends: a lantern would say where they are.
Instance[] carriedBy(bool hidden, const LookShapeDef[] shapes, const uint[] looks, const Bone[] bones, const ref Points points, float facing, float size)
{
    Instance[] all;
    if (hidden)
        return all;
    const turn = Quat.around(Vec3(0, 0, 1), facing);
    foreach (look; looks)
        foreach (ref shape; shapes)
        {
            if (shape.look.value != look)
                continue;
            const away = Mat4.transform(Vec3.init, turn, Vec3(1, 1, 1)).transformPoint(shape.offset * size);
            const waist = shape.hang == Hang.belt ? bones.find(BoneRole.waist) : -1;
            if (shape.hang == Hang.belt && waist < 0)
                continue;
            Instance one = {model: AssetId.of("thing " ~ shape.thing), place: Mat4.transform((waist < 0 ? points.feet : points.waist) + away, turn, Vec3(1, 1, 1) * size)};
            all ~= one;
        }
    return all;
}

unittest // Somebody at 10, 5 who looks along y and is half as large again: the cart 3 yards behind them stands 4.5 further down along y. A look without a shape shows nothing
{
    import engine.core.math : length;
    import std.math : PI;

    Points points = {feet: Vec3(10, 5, 1)};
    const shapes = [LookShapeDef(1, LookId(2), "cart", Hang.behind, Vec3(-3, 0, 0))];
    const all = carriedBy(false, shapes, [7, 2], null, points, PI / 2, 1.5f);
    assert(all.length == 1 && length(all[0].place.transformPoint(Vec3.init) - Vec3(10, 0.5f, 1)) < 1e-4f);
    assert(length(all[0].place.transformPoint(Vec3(2, 0, 0)) - Vec3(10, 3.5f, 1)) < 1e-4f);
    assert(!carriedBy(true, shapes, [7, 2], null, points, PI / 2, 1.5f).length);
}
