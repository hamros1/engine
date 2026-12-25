/// Clothes on a body: meshes on the same joints that move with it, and the parts of the body under them that are then not drawn.
module engine.client.view.clothing;

import engine.assets.model : TextureSlot;
import engine.client.view.bodycut : BodyPart, shapeOf, wholeBody;
import engine.client.view.fighter : Fighter;
import engine.core.flags : Flags;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.itemdefs : ItemPlace;
import engine.game.looks : LookDef, LookId;
import engine.scene.frame : AssetId, Fill, Instance;
import std.algorithm : canFind, filter, map;
import std.array : array;
import std.traits : EnumMembers;

/// The mesh brings its own colours and has the joints of the bodies.
@Table("clothes") struct ClothesDef
{
    @Key @Numbered uint id;
    @Ref!LookDef LookId look;
    ItemPlace place;
    @MaxLength(80) string mesh;
    Flags!BodyPart hides;           /// those parts of the body are not drawn while it is worn
}

struct Garment
{
    uint look;
    ItemPlace place;
    AssetId model;
    const(Fill)[] fills;
    Flags!BodyPart hides;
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
        all ~= Garment(row.look.value, row.place, AssetId.of(row.mesh), [Fill(TextureSlot.other, AssetId.of(coloursOf(row.mesh)))], row.hides);
    return all;
}

/// The body first, then what it holds, and now what it wears. Who has become something else altogether wears nothing, and neither do hands that are weapons.
Instance[] clothed(Instance[] body_, const ref Fighter fighter, const Garment[] all, const uint[] looks, bool armed)
{
    if (!fighter.isCut || !body_.length || body_[0].model != fighter.model)
        return body_;
    Flags!BodyPart hidden;
    Instance[] worn;
    foreach (look; looks)
        foreach (ref garment; all)
        {
            if (garment.look != look || garment.place == ItemPlace.hands && armed)
                continue;
            Instance one = {model: garment.model, place: body_[0].place, fills: garment.fills, bones: body_[0].bones};
            worn ~= one;
            hidden.bits |= garment.hides.bits;
        }
    if (!worn.length)
        return body_;
    ushort[] shapes;
    foreach (part; EnumMembers!BodyPart)
        if (part == BodyPart.shown || !hidden.has(part))
            shapes ~= shapeOf(part);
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

unittest // A coat hides the body under it, and gloves only hands that are no weapon. Another coat is tried on in place of the first, and the boots stay on
{
    Fighter fighter = {model: AssetId.of("doll"), shapes: [wholeBody], isCut: true};
    const all = garmentsOf([ClothesDef(1, LookId(7), ItemPlace.body, "coat", Flags!BodyPart(BodyPart.body, BodyPart.waist, BodyPart.before, BodyPart.behind)), ClothesDef(2, LookId(8), ItemPlace.hands, "gloves", Flags!BodyPart(BodyPart.hands)),
        ClothesDef(3, LookId(9), ItemPlace.body, "other", Flags!BodyPart(BodyPart.body)), ClothesDef(4, LookId(10), ItemPlace.feet, "boots", Flags!BodyPart(BodyPart.feet))]);
    Instance[] body_()
    {
        Instance one = {model: fighter.model, shapes: fighter.shapes}, sword = {model: AssetId.of("sword")};
        return [one, sword];
    }
    assert(clothed(body_, fighter, all, [3], false).length == 2 && clothed(body_, fighter, all, [3], false)[0].shapes == [wholeBody]);
    auto dressed = clothed(body_, fighter, all, [7, 8, 10], false);
    assert(dressed.length == 5 && dressed[0].shapes == [BodyPart.shown, BodyPart.legs, BodyPart.hair, BodyPart.longHair, BodyPart.mouth].map!shapeOf.array);
    const armed = clothed(body_, fighter, all, [7, 8, 10], true);
    assert(armed.length == 4 && armed[0].shapes == [BodyPart.shown, BodyPart.hands, BodyPart.legs, BodyPart.hair, BodyPart.longHair, BodyPart.mouth].map!shapeOf.array);
    const tried = trying(dressed, fighter, all, [7, 8, 10], false, 9);
    assert(tried.length == 5 && tried.canFind!(one => one.model == AssetId.of("other")) && !tried.canFind!(one => one.model == AssetId.of("coat")));
    assert(trying(dressed, fighter, all, [7, 8, 10], false, 55) == dressed);
    dressed[0].model = AssetId.of("something else");
    assert(clothed(dressed[0 .. 2], fighter, all, [7], false).length == 2);
}
