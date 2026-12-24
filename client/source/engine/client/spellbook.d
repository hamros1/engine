/// The window with all abilities of the player, after WoW's SpellBookFrame, and the ability that hangs on the pointer.
module engine.client.spellbook;

import engine.client.bars : Placed;
import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : BookView;

final class SpellBook
{
    enum size_t rows = 10, columns = 2;
    bool isOpen;
    private WidgetId root;
    private WidgetId[rows * columns] entries;
    private const(BookView)[] book;
    private string passive, ownKey;         /// what stands under such an ability

    this(Ui ui)
    {
        root = ui.create("spellbook");
        passive = ui[ui.part(root, "passive")].text.idup;
        ownKey = ui[ui.part(root, "ownKey")].text.idup;
        foreach (i, ref entry; entries)
        {
            entry = ui.create("bookEntry", root);
            const size = ui[entry].size;
            ui[entry].offset = ui[entry].offset + Vec2(i / rows * size.x, -float(i % rows) * size.y);
        }
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
    }

    /// Which entry this is the root of. Of the window around them it is none.
    bool find(WidgetId widget, out size_t number) const
    {
        foreach (i, entry; entries)
            if (entry == widget)
            {
                number = i;
                return true;
            }
        number = size_t.max;
        return widget == root;
    }

    /// Null for the window itself.
    const(BookView)* at(size_t number) const
    {
        return number < book.length ? &book[number] : null;
    }

    const(BookView)* under(const Ui ui, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, ref one; book)
                if (i < entries.length && ui.contains(entries[i], pointer))
                    return &one;
        return null;
    }

    /// Colours are of a title, of one that is always active, and of the line under both.
    void show(Ui ui, const BookView[] book, float[2] pointer, const Vec4[3] colours)
    {
        this.book = book;
        foreach (i, entry; entries)
        {
            ui[entry].shown = i < book.length;
            if (i >= book.length)
                continue;
            const one = &book[i];
            const title = ui.part(entry, "title"), note = ui.part(entry, "note");
            ui[ui.part(entry, "icon")].picture = AssetId.of(one.picture);
            ui[title].text = one.title;
            ui[title].colour = colours[one.passive];
            ui[note].text = one.passive ? passive : one.ownKey ? ownKey : one.note;
            ui[note].colour = colours[2];
            ui[ui.part(entry, "light")].shown = one.movable && ui.contains(entry, pointer);
        }
    }
}

/// An ability or a macro on its way to another place.
struct Carried
{
    Placed what;
    string picture;                 /// of a macro
    private WidgetId root;

    this(Ui ui)
    {
        root = ui.create("carried");
    }

    void show(Ui ui, const BookView[] book, float[2] pointer)
    {
        import std.math : isNaN;

        ui[root].shown = what && !isNaN(pointer[0]);
        if (!ui[root].shown)
            return;
        foreach (ref one; book)
            if (what.spell && one.spell == what.spell.value)
                picture = one.picture;
        ui[ui.part(root, "icon")].shown = picture.length > 0;
        if (picture.length)
            ui[ui.part(root, "icon")].picture = AssetId.of(picture);
        ui[root].offset = Vec2(pointer[0], -pointer[1]) * (1 / ui.unit);
    }
}
