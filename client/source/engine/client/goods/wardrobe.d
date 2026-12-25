/// The wardrobe beside the character: every look that the player has ever owned for one place on the body. A click lets the thing that is worn there show it.
module engine.client.goods.wardrobe;

import engine.client.goods.cell : Cell;
import engine.core.math : Vec2;
import engine.game.itemdefs : ItemPlace;
import engine.protocol.items : Box;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView, ThingView;
import std.algorithm : filter;
import std.array : array;
import std.conv : to;

package struct Wardrobe
{
    private enum size_t first = 11_000, columns = 5, perPage = 45;
    enum size_t more = 11_900;              /// the button

    bool isOpen;
    ubyte place = 1;                        /// on the body, from 1
    package(engine.client) WidgetId root;
    private WidgetId title, nothing, nobody, moreButton;
    private Cell[] cells;
    private const(ThingView)[] looks;       /// on this page
    private size_t page;
    private Vec2 corner;
    private string[ItemPlace.max + 1] titles;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("wardrobe", window);
        title = ui.part(root, "title");
        nothing = ui.part(root, "nothing");
        nobody = ui.part(root, "nobody");
        moreButton = ui.create("option", ui.part(root, "more"));
        ui[ui.part(moreButton, "label")].text = ui[ui.part(root, "more")].text;
        corner = ui[ui.part(root, "cells")].offset;
        foreach (i; 1 .. ItemPlace.bag)
            titles[i] = ui[ui.part(root, (cast(ItemPlace) i).to!string)].text.idup;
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
                number = first + i;
        if (widget == moreButton)
            number = more;
        return number != size_t.max || widget == root;
    }

    void choose(ubyte place)
    {
        this.place = place;
        page = 0;
    }

    void turnPage()
    {
        page++;
    }

    const(ThingView)* at(size_t number) const return
    {
        return number >= first && number - first < looks.length ? &looks[number - first] : null;
    }

    void show(Ui ui, const ref GoodsView view, float[2] pointer)
    {
        if (!isOpen)
            return;
        const all = view.wardrobe.filter!(one => one.wears == place).array;
        if (page * perPage >= all.length)
            page = 0;
        const from = page * perPage, to = from + perPage < all.length ? from + perPage : all.length;
        looks = all[from .. to];
        const worn = view.at(Box.worn, cast(ubyte)(place - 1));
        ui[title].text = titles[place];
        ui[nothing].shown = !worn && all.length;
        ui[nobody].shown = !all.length;
        while (cells.length < looks.length)
        {
            cells ~= Cell(ui, root);
            const i = cells.length - 1, size = ui[cells[i].root].size + Vec2(4, 4);
            cells[i].place(ui, Vec2(corner.x + i % columns * size.x, corner.y - i / columns * size.y));
        }
        foreach (i, ref cell; cells)
            if (i < looks.length)
                cell.show(ui, &looks[i], !worn, ui.contains(cell.root, pointer) || worn && worn.look == looks[i].look);
            else
                cell.hide(ui);
        ui[moreButton].shown = all.length > perPage;
        ui[ui.part(moreButton, "light")].shown = ui.contains(moreButton, pointer);
    }
}
