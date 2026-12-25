/// All bags as one window: the backpack, then what hangs beside it, each on rows of its own. The bags themselves lie below.
module engine.client.goods.bagwindow;

import engine.client.goods.cell : Cell;
import engine.core.math : Vec2;
import engine.protocol.items : bagPlaceCount, Box, backpackRoom;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView, ThingView;
import std.array : replace;
import std.conv : text;

package struct BagWindow
{
    enum size_t sort = 10_000;      /// the number of the button. Below it are the cells

    bool isOpen;
    Cell[] cells;                   /// those for the bags come last
    package(engine.client) WidgetId root;
    private WidgetId sorts, waits;
    private const(char)[] waiting;
    private ubyte[bagPlaceCount] rooms;
    private Vec2 first;             /// the corner of the first cell
    private float foot;             /// from the beginning of the last row to the foot of the window
    private bool made;

    this(Ui ui)
    {
        root = ui.create("bags");
        sorts = ui.create("option", ui.part(root, "sort"));
        ui[ui.part(sorts, "label")].text = ui[ui.part(root, "sort")].text;
        waits = ui.part(root, "waits");
        waiting = ui[waits].text.idup;
        first = ui[ui.part(root, "cells")].offset;
        foot = ui[root].size.y + first.y;
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
    }

    bool find(WidgetId widget, out size_t number) const
    {
        number = size_t.max;
        foreach (i, ref cell; cells)
            if (cell.root == widget)
                number = i;
        if (widget == sorts)
            number = sort;
        return number != size_t.max || widget == root;
    }

    /// Another bag hangs there: the cells lie elsewhere.
    private void arrange(Ui ui, const ubyte[bagPlaceCount] now)
    {
        enum size_t columns = 12;
        rooms = now;
        made = true;
        size_t used;
        float y = first.y;
        void put(ubyte box, size_t room, bool below)
        {
            foreach (i; 0 .. room)
            {
                if (used == cells.length)
                    cells ~= Cell(ui, root);
                auto cell = &cells[used++];
                cell.box = box;
                cell.slot = cast(ubyte) i;
                const size = ui[cell.root].size + Vec2(2, 2);
                cell.place(ui, Vec2(first.x + i % columns * size.x, y - i / columns * size.y));
                if (i + 1 == room && !below)
                    y -= (i / columns + 1) * size.y + 4;
            }
        }
        put(Box.backpack, backpackRoom, false);
        foreach (i, room; now)
            put(cast(ubyte)(Box.bag1 + i), room, false);
        y -= 6;
        put(Box.bagPlaces, bagPlaceCount, true);
        foreach (ref cell; cells[used .. $])
            cell.hide(ui);
        cells = cells[0 .. used];       // a hidden one is made anew when it is needed again
        ui[root].size.y = foot - y;             // y is where the last row begins
    }

    void show(Ui ui, const ref GoodsView view, ulong lifted, float[2] pointer)
    {
        if (!isOpen)
            return;
        if (!made || rooms != view.rooms)
            arrange(ui, view.rooms);
        foreach (ref cell; cells)
        {
            const thing = view.at(cell.box, cell.slot);
            cell.show(ui, thing, thing && (thing.id == lifted || thing.waits), ui.contains(cell.root, pointer));
        }
        ui[ui.part(sorts, "light")].shown = ui.contains(sorts, pointer);
        ui[waits].shown = view.waiting > 0;
        if (view.waiting)
            ui[waits].text = waiting.replace("{count}", text(view.waiting));
    }
}
