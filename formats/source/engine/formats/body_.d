/// How WoW puts a body together: one skin from many pictures, and the shapes that show.
module engine.formats.body_;

import engine.assets.files : FileSource;
import engine.assets.pixels : Pixels;
import engine.assets.texture : TextureData;
import engine.core.bytes : WireException;
import engine.formats.armour : Attached, attachedTo, hiddenBy, isBare, Outfit, picturesOn, Region, shapesOf, Slot;
import engine.formats.blp : readBlp;
import engine.formats.dbc : Dbc;
import engine.formats.foreign : pathOf;

/// What a player chooses when making a character. The numbers are WoW's.
struct Looks
{
    uint race, sex, skin, face, hairStyle, hairColour, beard;
}

struct Body
{
    TextureData skin, hair;
    TextureData cape;       /// empty without one. For TextureSlot.item
    ushort[] shapes;        /// those that show
    Attached[] attached;
}

private struct Place
{
    uint x, y, width, height;
}

private enum skinSide = 512;
private enum upperFace = Place(0, 320, 256, 64), lowerFace = Place(0, 384, 256, 128);
private immutable Place[Region.max + 1] regions = [Place(0, 0, 256, 128), Place(0, 128, 256, 128), Place(0, 256, 256, 64),
    Place(256, 0, 256, 128), Place(256, 128, 256, 64), Place(256, 192, 256, 128), Place(256, 320, 256, 128), Place(256, 448, 256, 64)];

private enum Kind : uint
{
    skin, face, beard, hair, underwear,
}

Body readBody(FileSource files, const Looks looks, const Outfit outfit)
{
    const sections = Dbc(files.read("dbfilesclient/charsections.dbc"));
    string[3] pictures(Kind kind, uint variation, uint colour)
    {
        foreach (row; 0 .. sections.rows)
            if (sections.get!uint(row, 1) == looks.race && sections.get!uint(row, 2) == looks.sex && sections.get!uint(row, 3) == kind
                && sections.get!uint(row, 8) == variation && sections.get!uint(row, 9) == colour)
                return [pathOf(sections.text(row, 4)), pathOf(sections.text(row, 5)), pathOf(sections.text(row, 6))];
        throw new WireException("no such skin, face or hair");
    }

    auto all = Pixels(skinSide, skinSide);
    void paste(string path, Place place)
    {
        if (path != "")
            all.paste(readBlp(files.read(path)), place.x, place.y, place.width, place.height);
    }
    const hair = pictures(Kind.hair, looks.hairStyle, looks.hairColour);
    const beard = pictures(Kind.beard, looks.beard, looks.hairColour);
    const face = pictures(Kind.face, looks.face, looks.skin);
    paste(pictures(Kind.skin, 0, looks.skin)[0], Place(0, 0, skinSide, skinSide));
    const underwear = pictures(Kind.underwear, 0, looks.skin);
    if (isBare(Region.legUpper, outfit))
        paste(underwear[0], regions[Region.legUpper]);
    if (isBare(Region.torsoUpper, outfit))
        paste(underwear[1], regions[Region.torsoUpper]);
    paste(face[0], lowerFace);
    paste(face[1], upperFace);
    paste(beard[0], lowerFace);
    paste(beard[1], upperFace);
    paste(hair[1], lowerFace);
    paste(hair[2], upperFace);

    foreach (i, place; regions)
        foreach (path; picturesOn(cast(Region) i, outfit, looks.sex, files))
            paste(path, place);

    Body result;
    result.skin = all.finished;
    if (hair[0] != "")
        result.hair = readBlp(files.read(hair[0]));
    enum ushort ears = 702;
    const hidden = hiddenBy(outfit[Slot.head], looks.race, looks.sex, files);
    result.shapes = shapesOf(outfit, hairShape(files, looks) ~ beardShapes(files, looks) ~ ears, hidden[]);
    result.attached = attachedTo(outfit, looks.race, looks.sex, files);
    if (outfit[Slot.back].pictures[0] != "")
        result.cape = readBlp(files.read("item/objectcomponents/cape/" ~ pathOf(outfit[Slot.back].pictures[0]) ~ ".blp"));
    return result;
}

private ushort hairShape(FileSource files, const Looks looks)
{
    const table = Dbc(files.read("dbfilesclient/charhairgeosets.dbc"));
    foreach (row; 0 .. table.rows)
        if (table.get!uint(row, 1) == looks.race && table.get!uint(row, 2) == looks.sex && table.get!uint(row, 3) == looks.hairStyle)
        {
            const shape = table.get!uint(row, 4);
            return cast(ushort)(shape ? shape : 1);
        }
    return 1;
}

/// Beard, sideburns and moustache.
private ushort[] beardShapes(FileSource files, const Looks looks)
{
    const table = Dbc(files.read("dbfilesclient/characterfacialhairstyles.dbc"));
    foreach (row; 0 .. table.rows)
        if (table.get!uint(row, 0) == looks.race && table.get!uint(row, 1) == looks.sex && table.get!uint(row, 2) == looks.beard)
            return [cast(ushort)(100 + table.get!uint(row, 3)), cast(ushort)(200 + table.get!uint(row, 5)),
                cast(ushort)(300 + table.get!uint(row, 4))];
    return [101, 201, 301];
}
