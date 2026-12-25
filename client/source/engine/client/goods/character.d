/// The window of the character: the body in the middle, which turns, and around it the eight places for clothes and the six sockets.
module engine.client.goods.character;

import engine.client.goods.cell : Cell;
import engine.client.goods.sets : SetsPanel;
import engine.client.goods.wardrobe : Wardrobe;
import engine.core.math : Vec2, Vec4;
import engine.game.itemdefs : ItemPlace;
import engine.protocol.items : Box, wornPlaces;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView, ThingView;
import std.conv : to;
import std.math : PI;
import std.string : capitalize;

/// The picture of the body, which the app has drawn before the interface.
enum string portraitName = "the body in the window of the character";

package struct CharacterWindow
{
    enum size_t wardrobeButton = 10_000, setsButton = 10_001;

    bool isOpen;
    Cell[wornPlaces] cells;
    Wardrobe wardrobe;
    SetsPanel sets;
    package(engine.client) WidgetId root;
    private WidgetId portrait;
    private WidgetId[] holes;       /// for spirits, from the head to the feet
    private WidgetId[2] buttons;
    float turn = 0;                 /// of the body, in radians
    float open_ = 0;                /// seconds

    this(Ui ui)
    {
        root = ui.create("character");
        foreach (i, ref cell; cells)
        {
            const where = ui.part(root, (cast(ItemPlace)(i + 1)).to!string);
            cell = Cell(ui, where);
            cell.box = Box.worn;
            cell.slot = cast(ubyte) i;
            if (ui.has(root, "socket" ~ (cast(ItemPlace)(i + 1)).to!string.capitalize))
                holes ~= ui.create("socket", ui.part(root, "socket" ~ (cast(ItemPlace)(i + 1)).to!string.capitalize));
        }
        foreach (i, name; ["wardrobe", "sets"])
        {
            const where = ui.part(root, name);
            buttons[i] = ui.create("option", where);
            ui[ui.part(buttons[i], "label")].text = ui[where].text;
        }
        portrait = ui.part(root, "portrait");
        ui[portrait].picture = AssetId.of(portraitName);
        wardrobe = Wardrobe(ui, root);
        sets = SetsPanel(ui, root);
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        sets.leave();
        turn = open_ = 0;
    }

    /// Of the panels beside it the numbers go on where these end.
    bool find(WidgetId widget, out size_t number) const
    {
        number = size_t.max;
        foreach (i, ref cell; cells)
            if (cell.root == widget)
                number = i;
        foreach (i, button; buttons)
            if (button == widget)
                number = wardrobeButton + i;
        return number != size_t.max || widget == root || wardrobe.find(widget, number) || sets.find(widget, number);
    }

    void togglePanel(Ui ui, bool ofSets)
    {
        const now = ofSets ? !sets.isOpen : !wardrobe.isOpen;
        wardrobe.open(ui, now && !ofSets);
        sets.open(ui, now && ofSets);
    }

    /// The spell of the spirit under the pointer, or 0.
    uint socketUnder(const Ui ui, const ref GoodsView view, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, hole; holes)
                if (i < view.sockets.length && ui.contains(hole, pointer))
                    return view.sockets[i].spell;
        return 0;
    }

    /// The panel beside it, or none.
    package(engine.client) WidgetId panel() const
    {
        return wardrobe.isOpen ? wardrobe.root : sets.isOpen ? sets.root : WidgetId.init;
    }

    /// Where the body is, in pixels of the window.
    Vec4 portraitPlace(const Ui ui) const
    {
        return ui.placeOf(portrait);
    }

    /// Colours are of what is written, of what counts, and of what is less.
    void show(Ui ui, const ref GoodsView view, ulong lifted, float[2] pointer, float seconds, const Vec4[3] colours)
    {
        enum float round = 16;          // ours, seconds
        if (!isOpen)
            return;
        open_ += seconds;
        turn = (turn + seconds * 2 * float(PI) / round) % (2 * float(PI));
        foreach (i, ref cell; cells)
        {
            const thing = view.at(cell.box, cell.slot);
            cell.show(ui, thing, thing && (thing.id == lifted || thing.waits), ui.contains(cell.root, pointer) || wardrobe.isOpen && wardrobe.place == i + 1);
        }
        foreach (i, hole; holes)
        {
            const full = i < view.sockets.length && view.sockets[i].spell;
            ui[ui.part(hole, "icon")].shown = full;
            ui[ui.part(hole, "rim")].shown = !full;
            if (full)
                ui[ui.part(hole, "icon")].picture = AssetId.of(view.sockets[i].picture);
        }
        foreach (button; buttons)
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        wardrobe.show(ui, view, pointer);
        sets.show(ui, view, pointer, seconds, colours);
    }
}
