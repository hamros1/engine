/// Clothes on a body: meshes on the same joints that move with it, and the parts of the body under them that are then not drawn.
module engine.client.view.clothing;

import engine.assets.dyeing : lineOf;
import engine.assets.model : TextureSlot;
import engine.client.view.bodycut : BodyPart, shapeOf, wholeBody;
import engine.client.view.fighter : Fighter;
import engine.core.flags : Flags;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.colouring : Colouring;
import engine.game.forging : ForgeSignDef, SignId;
import engine.game.itemdefs : ItemPlace;
import engine.game.looks : LookDef, LookId;
import engine.core.math : Vec4;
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

/// A sign that is painted on what is worn in this place, in the colour of its edges. It lies over any clothes that have one.
@Table("clothes_signs") struct ClothesSignDef
{
    @Key @Numbered uint id;
    @Ref!ForgeSignDef SignId sign;
    ItemPlace place;
    @MaxLength(80) string mesh;
}

struct Garment
{
    uint look;                      /// or 0 for a sign
    ItemPlace place;
    AssetId model;
    const(Fill)[] fills;            /// with the colours that the mesh brings
    const(Fill)[] dyed;             /// with every other
    uint colours;                   /// that there are: so many are in that picture
    Flags!BodyPart hides;
    uint sign;
}

/// What somebody has on.
struct Worn
{
    const(Garment)[] garments;      /// everything that there is
    const(uint)[] looks;
    const(uint)[] colours;          /// of some of it, each with its place: engine.game.colouring
    bool armed;                     /// the hands are weapons
    ItemPlace rising;               /// what is worn here takes its colours at this moment, from the hem upwards. Or nothing
    float risen = 0;                /// so far, 0 to 1. Before that it is black

    Colouring colourOf(ItemPlace place) const @safe
    {
        foreach (number; colours)
            if (Colouring.of(number).place == place)
                return Colouring.of(number);
        return Colouring.init;
    }
}

/// What the picture with the colours of a mesh is called.
string coloursOf(string mesh) @safe
{
    return mesh ~ " own";
}

/// And the one with all the others, see dyedLines.
string dyesOf(string mesh) @safe
{
    return mesh ~ " dyed";
}

/// Colours: how many rows forge_colours has.
const(Garment)[] garmentsOf(const ClothesDef[] rows, const ClothesSignDef[] signs = null, size_t colours = 0)
{
    static const(Fill)[] fill(string picture) { return [Fill(TextureSlot.other, AssetId.of(picture))]; }
    Garment[] all;
    foreach (ref row; rows)
        all ~= Garment(row.look.value, row.place, AssetId.of(row.mesh), fill(coloursOf(row.mesh)), fill(dyesOf(row.mesh)), cast(uint) colours, row.hides);
    foreach (ref row; signs)
        all ~= Garment(0, row.place, AssetId.of(row.mesh), fill(coloursOf(row.mesh)), fill(dyesOf(row.mesh)), cast(uint) colours, sign: row.sign.value);
    return all;
}

/// From where to where what is worn there reaches up the body, in heights of the eyes from the feet. Ours.
float[2] reachOf(ItemPlace place) @safe
{
    return place == ItemPlace.face ? [0.80f, 1.08f] : place == ItemPlace.head ? [0.85f, 1.35f] : [0.05f, 1.05f];
}

/// How high up the colours have risen: over the piece that takes them, so that all of its second is seen.
private float heightOf(ItemPlace place, float risen)
{
    import engine.core.math : lerp;
    return lerp(reachOf(place)[0], reachOf(place)[1], risen);
}

/// The body first, then what it holds, and now what it wears. Who has become something else altogether wears nothing, and neither do hands that are weapons.
Instance[] clothed(Instance[] body_, const ref Fighter fighter, const Worn wears)
{
    if (!fighter.isCut || !body_.length || body_[0].model != fighter.model)
        return body_;
    Flags!BodyPart hidden;
    Instance[] worn;
    void put(const ref Garment garment, Colouring colour)
    {
        Instance one = {model: garment.model, place: body_[0].place, fills: garment.fills, bones: body_[0].bones};
        if ((colour.cloth || colour.edge) && colour.cloth <= garment.colours && colour.edge <= garment.colours)
        {
            one.fills = garment.dyed;
            one.dye = lineOf(garment.colours, colour.cloth, colour.edge);
            if (wears.rising == garment.place && wears.risen < 1)
                one.dyedTo = (body_[0].place * Vec4(0, 0, fighter.eyes * heightOf(garment.place, wears.risen), 1)).z;
        }
        worn ~= one;
        hidden.bits |= garment.hides.bits;
    }
    foreach (look; wears.looks)
        foreach (ref garment; wears.garments)
        {
            if (!look || garment.look != look || garment.place == ItemPlace.hands && wears.armed)
                continue;
            const colour = wears.colourOf(garment.place);
            put(garment, colour);
            foreach (ref sign; wears.garments)
                if (colour.sign && sign.sign == colour.sign && sign.place == garment.place)
                    put(sign, colour);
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

/// The same with one look more, in place of what is worn there now. Colour: engine.game.colouring, or 0 for those of its mesh. Without a garment for it nothing
/// changes.
Worn wearing(Worn wears, uint tried, uint colour = 0) @safe
{
    const all = wears.garments;
    const wanted = all.filter!(one => tried && one.look == tried).array;
    if (!wanted.length)
        return wears;
    const place = wanted[0].place;
    wears.looks = wears.looks.filter!(look => !all.canFind!(garment => garment.look == look && garment.place == place)).array ~ tried;
    wears.colours = wears.colours.filter!(one => Colouring.of(one).place != place).array ~ (colour ? [colour] : null);
    if (wears.rising == place)
        wears.rising = ItemPlace.init;
    return wears;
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
    assert(clothed(body_, fighter, Worn(all, [3], null, false)).length == 2 && clothed(body_, fighter, Worn(all, [3], null, false))[0].shapes == [wholeBody]);
    auto dressed = clothed(body_, fighter, Worn(all, [7, 8, 10], null, false));
    assert(dressed.length == 5 && dressed[0].shapes == [BodyPart.shown, BodyPart.legs, BodyPart.hair, BodyPart.longHair, BodyPart.mouth].map!shapeOf.array);
    const armed = clothed(body_, fighter, Worn(all, [7, 8, 10], null, true));
    assert(armed.length == 4 && armed[0].shapes == [BodyPart.shown, BodyPart.hands, BodyPart.legs, BodyPart.hair, BodyPart.longHair, BodyPart.mouth].map!shapeOf.array);
    const tried = clothed(body_, fighter, Worn(all, [7, 8, 10], null, false).wearing(9));
    assert(tried.length == 5 && tried.canFind!(one => one.model == AssetId.of("other")) && !tried.canFind!(one => one.model == AssetId.of("coat")));
    assert(Worn(all, [7, 8, 10], null, false).wearing(55) == Worn(all, [7, 8, 10], null, false));
    dressed[0].model = AssetId.of("something else");
    assert(clothed(dressed[0 .. 2], fighter, Worn(all, [7])).length == 2);
}

unittest // Blue cloth with red edges, the third and first of three colours, and the second sign: both take line 3 * 4 + 1 of 17, so 13.5 of 17. Boots without colours keep theirs.
{       // While the colours rise the coat has them up to 0.05 + half of 1.00 of 2 yards, and what is tried on in its place has none
    import std.math : isClose;

    Fighter fighter = {model: AssetId.of("doll"), shapes: [wholeBody], isCut: true, eyes: 2};
    const all = garmentsOf([ClothesDef(1, LookId(7), ItemPlace.body, "coat"), ClothesDef(2, LookId(10), ItemPlace.feet, "boots"), ClothesDef(3, LookId(9), ItemPlace.body, "other")],
        [ClothesSignDef(1, SignId(2), ItemPlace.body, "sign"), ClothesSignDef(2, SignId(2), ItemPlace.back, "wrong"), ClothesSignDef(3, SignId(1), ItemPlace.body, "wrong")], 3);
    Instance[] body_()
    {
        Instance one = {model: fighter.model, shapes: fighter.shapes};
        return [one];
    }
    const colour = Colouring(3, 1, 2, ItemPlace.body).number;
    auto dressed = clothed(body_, fighter, Worn(all, [7, 10], [colour]));
    assert(dressed.map!(one => one.model).array == [fighter.model, AssetId.of("coat"), AssetId.of("sign"), AssetId.of("boots")]);
    assert(dressed[1].fills == all[0].dyed && isClose(dressed[1].dye, 13.5f / 17 - 0.5f) && dressed[2].dye == dressed[1].dye && dressed[1].dyedTo == float.max);
    assert(dressed[3].fills == all[1].fills && dressed[3].dye == 0);
    const rising = clothed(body_, fighter, Worn(all, [7, 10], [colour], false, ItemPlace.body, 0.5f));
    assert(isClose(rising[1].dyedTo, 1.1f) && isClose(rising[2].dyedTo, 1.1f) && rising[3].dyedTo == float.max);
    const tried = clothed(body_, fighter, Worn(all, [7, 10], [colour]).wearing(9));
    assert(tried.map!(one => one.model).array == [fighter.model, AssetId.of("boots"), AssetId.of("other")] && tried[2].fills == all[2].fills);
    assert(Worn(all, [7, 10], [colour]).wearing(0) == Worn(all, [7, 10], [colour]));     // a sign has no look, and nobody tries it on
    assert(Worn(all, [10, 9]).wearing(7, colour) == Worn(all, [10, 7], [colour]));
}
