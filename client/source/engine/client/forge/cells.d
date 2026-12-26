/// What the window of the forge is made of: cells with pictures, and the question before something is melted.
module engine.client.forge.cells;

import engine.core.math : Vec2, Vec4;
import engine.protocol.items : Box, ItemRow, SetRow;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind;
import std.array : join, replace;

/// There are as many cells as rows. The part of that name says where the first one is and how large each is.
package void grow(Ui ui, WidgetId root, ref WidgetId[] cells, string name, size_t wanted, size_t inRow)
{
    enum float gap = 4;
    const first = ui[ui.part(root, name)];
    const offset = first.offset, size = first.size;
    while (cells.length < wanted)
    {
        const i = cells.length, cell = ui.create("swatch", root);
        ui[cell].size = size;
        ui[cell].offset = Vec2(offset.x + i % inRow * (size.x + gap), offset.y - i / inRow * (size.y + gap));
        cells ~= cell;
    }
}

/// With a frame when it is chosen or can be. Whether its name belongs over the cells: then it is chosen, or one points at it.
package bool showPicture(Ui ui, WidgetId cell, string file, bool isChosen, bool may, bool over, const Vec4[3] colours)
{
    const mark = ui.part(cell, "mark"), icon = ui.part(cell, "icon");
    ui[mark].shown = isChosen || may && over;
    ui[mark].colour = isChosen ? colours[1] : colours[2];
    ui[icon].shown = file.length > 0;
    if (file.length)
        ui[icon].picture = AssetId.of(file);
    ui[icon].colour = may || isChosen ? Vec4(1, 1, 1, 1) : Vec4(0.32f, 0.32f, 0.36f, 1);
    return isChosen || over;
}

/// Whether one has it on, in which sets it is, and whether one is sure. Of gives the words of a part.
package string meltQuestion(scope string delegate(string) of, const ItemRow[] items, const SetRow[] sets, ulong piece)
{
    string[] all;
    if (items.canFind!(one => one.id == piece && one.spot.box == Box.worn))
        all ~= of("asksWorn");
    foreach (ref set; sets)
        if (set.pieces.canFind!(one => one.id == piece))
            all ~= of("asksSet").replace("{set}", set.name);
    return (all ~ of("asks")).join(" ");
}

unittest // The piece 7 is worn and in one of two sets, and the piece 8 is in the bags and in none
{
    import engine.protocol.items : SetPiece, Spot;

    string of(string part) { return ["asksWorn": "Worn.", "asksSet": "In {set}.", "asks": "Sure?"][part]; }
    const items = [ItemRow(id: 7, spot: Spot(Box.worn, 2)), ItemRow(id: 8, spot: Spot(Box.backpack, 0))];
    const sets = [SetRow(number: 1, name: "Rain", pieces: [SetPiece(2, 7)]), SetRow(number: 2, name: "Snow", pieces: [SetPiece(2, 9)])];
    assert(meltQuestion(&of, items, sets, 7) == "Worn. In Rain. Sure?" && meltQuestion(&of, items, sets, 8) == "Sure?");
}

package void showButton(Ui ui, WidgetId cell, string label, bool shown, bool may, bool over, const Vec4[3] colours)
{
    ui[cell].shown = shown;
    ui[ui.part(cell, "label")].text = label;
    ui[ui.part(cell, "label")].colour = may ? colours[0] : colours[2];
    ui[ui.part(cell, "light")].shown = may && over;
}

/// The great buttons take turns in the same places. When another one stands there it takes no press for a moment: a second click was meant for the one before.
package struct Steady
{
    private enum float quiet = 0.4f;        /// seconds, as with the questions. Ours
    private bool[2] was;
    private float age = 0;

@safe:

    void follow(bool free, bool asks, float seconds)
    {
        age = was == [free, asks] ? age + seconds : 0;
        was = [free, asks];
    }

    bool isOver() const { return age >= quiet; }
}

unittest // An answer comes: 0.3 seconds later the button is still quiet, 0.4 later it is not, and when it asks whether one is sure it is quiet again
{
    Steady one;
    one.follow(false, false, 0.1f);
    one.follow(true, false, 0.1f);
    one.follow(true, false, 0.3f);
    assert(!one.isOver);
    one.follow(true, false, 0.125f);
    assert(one.isOver);
    one.follow(true, true, 0.1f);
    assert(!one.isOver);
}
