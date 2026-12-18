/// What WoW's items look like on a body: which shapes show, which pictures lie on the skin, and which models hang on it.
/// The rules are the client's (audit 9, section 4).
module engine.formats.armour;

import engine.assets.files : FileSource;
import engine.assets.model : Model;
import engine.assets.texture : TextureData;
import engine.core.bytes : WireException;
import engine.formats.blp : readBlp;
import engine.formats.dbc : Dbc;
import engine.formats.foreign : modelPathOf, pathOf;

enum Slot : ubyte
{
    head, shoulders, shirt, chest, waist, legs, feet, wrists, hands, tabard, back, mainHand, offHand,
}

/// The parts of the skin picture that armour can cover. The names of the folders follow the same order.
enum Region : ubyte
{
    armUpper, armLower, hand, torsoUpper, torsoLower, legUpper, legLower, foot,
}

private immutable string[Region.max + 1] folders = ["armuppertexture", "armlowertexture", "handtexture", "torsouppertexture",
    "torsolowertexture", "leguppertexture", "leglowertexture", "foottexture"];

/// Not a weapon. Our number.
enum uint noWeapon = 255;

/// How one item looks.
struct Display
{
    bool worn;
    uint kind;                          /// WoW's number for where it can be worn
    uint weapon = noWeapon;             /// WoW's number for the kind of weapon
    uint material;                      /// WoW's number
    string[2] models, pictures;
    uint[3] shapes;
    uint flags;
    uint[2] helmRule;                   /// by sex
    string[Region.max + 1] pieces;
}

alias Outfit = Display[Slot.max + 1];

/// Something that hangs on a point of the body. Its picture is for TextureSlot.item.
struct Attached
{
    Model model;
    TextureData picture;
    uint point;                         /// WoW's number for it, an Attachment.id
}

/// WoW's numbers for points.
enum Point : uint
{
    shield = 0, rightHand = 1, leftHand = 2, rightShoulder = 5, leftShoulder = 6, head = 11,
}

/// Finds the looks of items by their numbers.
struct Wardrobe
{
    private Dbc items, displays;

    this(FileSource files)
    {
        items = Dbc(files.read("dbfilesclient/item.dbc"));
        displays = Dbc(files.read("dbfilesclient/itemdisplayinfo.dbc"));
    }

    Display opIndex(uint item) const
    {
        const at = rowOf(items, item);
        const row = rowOf(displays, items.get!uint(at, 5));
        Display display = {worn: true, kind: items.get!uint(at, 6), flags: displays.get!uint(row, 10),
            material: items.get!uint(at, 4)};
        enum uint weapons = 2;          // WoW's class of items
        if (items.get!uint(at, 1) == weapons)
            display.weapon = items.get!uint(at, 2);
        foreach (i; 0 .. 2)
        {
            display.models[i] = displays.text(row, 1 + i);
            display.pictures[i] = displays.text(row, 3 + i);
            display.helmRule[i] = displays.get!uint(row, 13 + i);
        }
        foreach (i, ref shape; display.shapes)
            shape = displays.get!uint(row, 7 + cast(uint) i);
        foreach (i, ref piece; display.pieces)
            piece = pathOf(displays.text(row, 15 + cast(uint) i));
        return display;
    }
}

package uint rowOf(const Dbc table, uint id)
{
    foreach (row; 0 .. table.rows)
        if (table.get!uint(row, 0) == id)
            return row;
    throw new WireException("no such row");
}

// ---- pictures on the skin

private enum uint hidesTrousers = 4;
private enum layers = 7;

/// Where a piece lies in the pile of its region: 0 is next to the skin, -1 is nowhere.
private int layerOf(Slot slot, Region region, const ref Outfit outfit) pure nothrow @nogc @safe
{
    static immutable byte[Region.max + 1][Slot.max + 1] usual = [
        Slot.shirt: [0, 0, -1, 0, 0, -1, -1, -1],
        Slot.chest: [1, 1, -1, 1, 1, 1, 1, -1],
        Slot.waist: [-1, -1, -1, -1, 5, 2, -1, -1],
        Slot.legs: [-1, -1, -1, -1, -1, 0, 0, -1],
        Slot.feet: [-1, -1, -1, -1, -1, -1, 2, 0],
        Slot.wrists: [-1, 2, -1, -1, -1, -1, -1, -1],
        Slot.hands: [-1, 3, 0, -1, -1, -1, -1, -1],
        Slot.tabard: [-1, -1, -1, 4, 4, -1, -1, -1],
        Slot.offHand: [-1, -1, -1, -1, -1, -1, -1, -1],
    ];
    const shapes = outfit[slot].shapes;
    // wide sleeves, long gloves, robes and high boots lie over everything else
    if (region == Region.armLower && shapes[0] && (slot == Slot.chest || slot == Slot.hands))
        return slot == Slot.chest ? 5 : 6;
    if (region == Region.legLower)
    {
        if (slot == Slot.chest && shapes[2])
            return 4;
        if (slot == Slot.legs && shapes[2])
            return outfit[Slot.chest].shapes[2] ? 3 : 4;
        if (slot == Slot.feet && shapes[0])
            return 3;
    }
    return usual[slot][region];
}

/// The pieces on that region, the lowest first. Empty ones are left out.
private string[layers] pile(Region region, const ref Outfit outfit) pure nothrow @nogc @safe
{
    string[layers] result;
    foreach (slot; Slot.shirt .. Slot.back)
    {
        const layer = layerOf(slot, region, outfit);
        if (layer >= 0 && outfit[slot].pieces[region] != "")
            result[layer] = outfit[slot].pieces[region];
    }
    if (outfit[Slot.chest].flags & hidesTrousers)
    {
        if (region == Region.legUpper)
            result[0] = result[2] = null;
        else if (region == Region.legLower)
            result[0] = result[4] = result[5] = null;
    }
    return result;
}

/// The files to paste on that region, the lowest first.
string[] picturesOn(Region region, const ref Outfit outfit, uint sex, FileSource files)
{
    string[] paths;
    foreach (piece; pile(region, outfit))
        if (piece != "")
        {
            const path = "item/texturecomponents/" ~ folders[region] ~ "/" ~ piece;
            const both = path ~ "_u.blp";
            paths ~= files.has(both) ? both : path ~ (sex ? "_f.blp" : "_m.blp");
        }
    return paths;
}

/// Do the trousers or the chest leave this much bare that the underwear shows?
bool isBare(Region region, const ref Outfit outfit) pure nothrow @nogc @safe
{
    const pieces = pile(region, outfit);
    if (region == Region.legUpper && outfit[Slot.chest].flags & hidesTrousers)
        return true;
    return pieces[0] == "" && pieces[1] == "" && (region == Region.legUpper || pieces[2] == "");
}

// ---- shapes

/// The shapes of the body that show. Those of hair and beard are handed in; a helm can hide them.
ushort[] shapesOf(const ref Outfit outfit, const ushort[] head, const bool[] hidden)
{
    bool[2000] shown;
    void only(uint first, uint last, uint shape)
    {
        shown[first .. last + 1] = false;
        if (shape)
            shown[shape] = true;
    }

    // hair, beard, sideburns, moustache, ears: the helm puts the plain one in their place
    static immutable ushort[5] plain = [1, 101, 201, 301, 701];
    foreach (i, shape; head)
        shown[i < hidden.length && hidden[i] ? plain[i] : shape] = true;
    foreach (shape; [401, 501, 601, 801, 901, 1001, 1101, 1201, 1301, 1401, 1501, 1601, 1701, 1801])
        shown[shape] = true;

    const shapes(Slot slot)
    {
        return outfit[slot].shapes;
    }
    const chest = shapes(Slot.chest), legs = shapes(Slot.legs), shirt = shapes(Slot.shirt);
    const noTrousers = (outfit[Slot.chest].flags & hidesTrousers) != 0;
    if (shapes(Slot.hands)[0])
        only(401, 499, 401 + shapes(Slot.hands)[0]);
    else if (chest[0])
        shown[801 + chest[0]] = true;
    const sleeves = pile(Region.armLower, outfit);
    bool bareArms = true;
    foreach (piece; sleeves[1 .. $])
        bareArms &= piece == "";
    if (bareArms && shirt[0])
        shown[801 + shirt[0]] = true;

    const robe = chest[2] != 0, skirt = !robe && legs[2] && !noTrousers;
    bool tabard;
    if (robe || skirt)
    {
        only(501, 599, 0);
        only(902, 999, 0);
        only(1100, 1199, 0);
        only(1300, 1399, 1301 + (robe ? chest[2] : legs[2]));
    }
    else
    {
        if (shapes(Slot.feet)[0])
            only(501, 599, 501 + shapes(Slot.feet)[0]);
        else if (legs[1] && !noTrousers)
            shown[901 + legs[1]] = true;
        if (shapes(Slot.tabard)[0])
        {
            shown[1201 + shapes(Slot.tabard)[0]] = true;
            tabard = true;
        }
    }
    if (!robe)
    {
        if (!tabard && shirt[1])
            shown[1001 + shirt[1]] = true;
        if (legs[0] && !noTrousers && (legs[0] > 2 || !tabard))
        {
            if (legs[0] > 2)
                only(1300, 1399, 0);
            shown[1101 + legs[0]] = true;
        }
    }
    if (shapes(Slot.back)[0])
        only(1500, 1599, 1501 + shapes(Slot.back)[0]);
    if (shapes(Slot.waist)[0])
        only(1800, 1899, 1801 + shapes(Slot.waist)[0]);

    ushort[] result;
    foreach (i, on; shown)
        if (on)
            result ~= cast(ushort) i;
    return result;
}

/// Which of hair, beard, sideburns, moustache and ears the helm hides on that race.
bool[5] hiddenBy(const Display helm, uint race, uint sex, FileSource files)
{
    bool[5] hidden;
    if (!helm.worn || helm.models[0] == "" || helm.helmRule[sex] == 0)
        return hidden;
    const rules = Dbc(files.read("dbfilesclient/helmetgeosetvisdata.dbc"));
    foreach (row; 0 .. rules.rows)
        if (rules.get!uint(row, 0) == helm.helmRule[sex])
            foreach (i, ref hides; hidden)
                hides = (rules.get!uint(row, 1 + cast(uint) i) >> race & 1) != 0;
    return hidden;
}

// ---- models

/// Helm, shoulders and what the hands hold. Without shine and glow: effects stay off for now.
Attached[] attachedTo(const ref Outfit outfit, uint race, uint sex, FileSource files)
{
    Attached[] all;
    void add(string folder, string model, string picture, uint point, string ending = "")
    {
        import engine.formats.map : readModel;
        import std.algorithm : filter;
        import std.array : array;

        if (model == "")
            return;
        const base = "item/objectcomponents/" ~ folder ~ "/";
        Attached thing = {point: point};
        thing.model = readModel(files, base ~ modelPathOf(model)[0 .. $ - ".m2".length] ~ ending ~ ".m2");
        thing.model.parts = thing.model.parts.filter!(part => part.layer == 0).array;
        thing.picture = readBlp(files.read(base ~ pathOf(picture) ~ ".blp"));
        all ~= thing;
    }

    const helm = &outfit[Slot.head], shoulders = &outfit[Slot.shoulders];
    if (helm.models[0] != "")
        add("head", helm.models[0], helm.pictures[0], Point.head, "_" ~ racePrefix(files, race) ~ (sex ? "f" : "m"));
    add("shoulder", shoulders.models[0], shoulders.pictures[0], Point.leftShoulder);
    add("shoulder", shoulders.models[1], shoulders.pictures[1], Point.rightShoulder);
    add("weapon", outfit[Slot.mainHand].models[0], outfit[Slot.mainHand].pictures[0], Point.rightHand);
    enum uint shieldKind = 14;
    const isShield = outfit[Slot.offHand].kind == shieldKind;
    add(isShield ? "shield" : "weapon", outfit[Slot.offHand].models[0], outfit[Slot.offHand].pictures[0],
        isShield ? Point.shield : Point.leftHand);
    return all;
}

private string racePrefix(FileSource files, uint race)
{
    const races = Dbc(files.read("dbfilesclient/chrraces.dbc"));
    return pathOf(races.text(rowOf(races, race), 6));
}

version (unittest)
{
    import std.algorithm : canFind;

    private Display looks(uint[3] shapes, string[Region.max + 1] pieces = string[Region.max + 1].init, uint flags = 0)
    {
        Display display = {worn: true, shapes: shapes, pieces: pieces, flags: flags};
        return display;
    }

    private string[Region.max + 1] on(Region[] regions, string name)
    {
        string[Region.max + 1] pieces;
        foreach (region; regions)
            pieces[region] = name;
        return pieces;
    }

    private immutable ushort[] face = [5, 102, 202, 302, 702];
}

unittest // nothing worn
{
    Outfit naked;
    const shapes = shapesOf(naked, face, null);
    assert(shapes[0 .. 7] == [5, 102, 202, 302, 401, 501, 601] && shapes.canFind(702) && shapes.canFind(1501) && !shapes.canFind(1502));
    assert(isBare(Region.legUpper, naked) && isBare(Region.torsoUpper, naked));
    assert(shapesOf(naked, face, [true, true, true, true, true])[0 .. 4] == [1, 101, 201, 301]);
}

unittest // long gloves lie over the bracers and hide the bare hand; high boots lie over the trousers
{
    Outfit outfit;
    outfit[Slot.hands] = looks([2, 0, 0], on([Region.armLower, Region.hand], "glove"));
    outfit[Slot.wrists] = looks([0, 0, 0], on([Region.armLower], "bracer"));
    outfit[Slot.legs] = looks([0, 0, 0], on([Region.legUpper, Region.legLower], "trousers"));
    outfit[Slot.feet] = looks([2, 0, 0], on([Region.legLower, Region.foot], "boot"));
    outfit[Slot.back] = looks([1, 0, 0]);
    assert(pile(Region.armLower, outfit) == [null, null, "bracer", null, null, null, "glove"]);
    assert(pile(Region.legLower, outfit) == ["trousers", null, null, "boot", null, null, null]);
    assert(!isBare(Region.legUpper, outfit));
    const shapes = shapesOf(outfit, face, null);
    assert(shapes.canFind(403) && !shapes.canFind(401) && shapes.canFind(503) && !shapes.canFind(501));
    assert(shapes.canFind(1502) && !shapes.canFind(1501));
}

unittest // a robe with wide sleeves covers boots and trousers; short gloves leave the sleeves
{
    Outfit outfit;
    outfit[Slot.chest] = looks([1, 0, 1], on([Region.armLower, Region.legLower], "robe"));
    outfit[Slot.hands] = looks([0, 0, 0], on([Region.armLower], "glove"));
    outfit[Slot.legs] = looks([0, 1, 0], on([Region.legLower], "trousers"));
    outfit[Slot.feet] = looks([1, 0, 0], on([Region.legLower], "boot"));
    assert(pile(Region.armLower, outfit) == [null, null, null, "glove", null, "robe", null]);
    assert(pile(Region.legLower, outfit) == ["trousers", null, null, "boot", "robe", null, null]);
    const shapes = shapesOf(outfit, face, null);
    assert(shapes.canFind(802) && shapes.canFind(1302) && !shapes.canFind(1301) && !shapes.canFind(502) && !shapes.canFind(902));
}

unittest // a chest piece that hides the trousers
{
    Outfit outfit;
    outfit[Slot.chest] = looks([0, 0, 0], on([Region.legUpper], "chest"), hidesTrousers);
    outfit[Slot.legs] = looks([0, 1, 0], on([Region.legUpper], "trousers"));
    assert(pile(Region.legUpper, outfit) == [null, "chest", null, null, null, null, null]);
    assert(isBare(Region.legUpper, outfit) && !shapesOf(outfit, face, null).canFind(902));
}
