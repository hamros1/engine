/// What a hand can hold, by WoW's item number.
module engine.formats.held;

import engine.assets.files : FileSource;
import engine.assets.model : Model;
import engine.assets.texture : TextureData;
import engine.core.bytes : WireException;
import engine.formats.blp : readBlp;
import engine.formats.dbc : Dbc;
import engine.formats.foreign : modelPathOf, pathOf;
import engine.formats.map : readModel;

struct Held
{
    Model model;
    TextureData picture;        /// for TextureSlot.item
}

/// Without its shine and glow: effects stay off for now.
Held readHeld(FileSource files, uint item)
{
    import std.algorithm : filter;
    import std.array : array;

    const items = Dbc(files.read("dbfilesclient/item.dbc")), displays = Dbc(files.read("dbfilesclient/itemdisplayinfo.dbc"));
    const display = rowOf(displays, items.get!uint(rowOf(items, item), 5));
    enum folder = "item/objectcomponents/weapon/";
    Held held;
    held.model = readModel(files, folder ~ modelPathOf(displays.text(display, 1)));
    held.model.parts = held.model.parts.filter!(part => part.layer == 0).array;
    held.picture = readBlp(files.read(folder ~ pathOf(displays.text(display, 3)) ~ ".blp"));
    return held;
}

private uint rowOf(const Dbc table, uint id)
{
    foreach (row; 0 .. table.rows)
        if (table.get!uint(row, 0) == id)
            return row;
    throw new WireException("no such item");
}
