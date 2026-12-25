/// The window with all abilities of the player, after WoW's SpellBookFrame but on one page under headings, and the ability that hangs on the pointer.
module engine.client.spellbook;

import engine.client.bars : Placed;
import engine.client.bookrows : mostSigns;
import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : BookView, TooltipView;
import std.algorithm : canFind;
import std.conv : text;

final class SpellBook
{
    enum size_t columns = 2;
    bool isOpen;
    package WidgetId root;
    private Entry[] entries;                /// as many as were ever shown
    private Heading[] headings;
    private const(BookView)[] book;
    private string passive, ownKey;         /// what stands under such an ability
    private string first, then, both;       /// and under one that belongs to the one under the pointer
    private string missing;                 /// and under one that the player does not have
    private float faint;                    /// how much is seen of that one
    private float top;                      /// of the first heading. The row in the table is as high as the empty window

    this(Ui ui)
    {
        root = ui.create("spellbook");
        string wording(string part) { return ui[ui.part(root, part)].text.idup; }
        passive = wording("passive");
        ownKey = wording("ownKey");
        first = wording("first");
        then = wording("then");
        both = wording("both");
        missing = wording("missing");
        faint = ui[ui.part(root, "missing")].alpha;
        top = ui[root].size.y;
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
    }

    /// Which entry this is the root of. Of the window around them it is none.
    bool find(WidgetId widget, out size_t number) const
    {
        foreach (i, ref entry; entries)
            if (entry.root == widget)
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
                if (i < entries.length && ui.contains(entries[i].root, pointer))
                    return &one;
        return null;
    }

    /// What the sign under the pointer means. Without a title there is none.
    TooltipView signUnder(const Ui ui, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, ref one; book)
                if (i < entries.length && ui.contains(entries[i].root, pointer))
                    foreach (n, ref sign; one.signs)
                        if (n < entries[i].signs.length && ui.contains(entries[i].signs[n], pointer))
                            return TooltipView(title: sign.title, description: sign.text);
        return TooltipView.init;
    }

    /// Colours are of a title, of one that is always active, and of the line under both.
    void show(Ui ui, const BookView[] book, float[2] pointer, const Vec4[3] colours)
    {
        this.book = book;
        if (!isOpen)
            return;
        const pointed = under(ui, pointer);
        float y = top;
        size_t column, heads;
        foreach (i, ref one; book)
        {
            if (!i || one.heading != book[i - 1].heading)
            {
                if (column)
                    y += ui[entries[i - 1].root].size.y;
                column = 0;
                if (one.heading.title.length)
                {
                    if (headings.length <= heads)
                        headings ~= Heading(ui, root);
                    y += headings[heads++].show(ui, one, y, colours);
                }
            }
            if (entries.length <= i)
                entries ~= Entry(ui, root);
            const comesFirst = pointed && pointed.first.canFind(one.spell), comesThen = pointed && pointed.then.canFind(one.spell);
            const light = comesFirst && comesThen ? both : comesFirst ? first : comesThen ? then : "";
            entries[i].show(ui, one, column, y, light.length ? light : one.missing ? missing : one.passive ? passive : one.ownKey ? ownKey : one.note,
                colours, light.length > 0, one.missing ? faint : 1);
            entries[i].light(ui, comesFirst, comesThen, one.movable && pointed is &one);
            column = (column + 1) % columns;
            if (!column)
                y += ui[entries[i].root].size.y;
        }
        if (column)
            y += ui[entries[book.length - 1].root].size.y;
        foreach (ref entry; entries[book.length < $ ? book.length : $ .. $])
            ui[entry.root].shown = false;
        foreach (ref heading; headings[heads .. $])
            ui[heading.root].shown = false;
        ui[root].size = Vec2(ui[root].size.x, y + 8);
    }
}

private struct Heading
{
    WidgetId root;
    private WidgetId sign, title, question;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("bookHeading", window);
        sign = ui.part(root, "sign");
        title = ui.part(root, "title");
        question = ui.part(root, "question");
    }

    /// Gives its height.
    float show(Ui ui, const ref BookView one, float y, const Vec4[3] colours)
    {
        ui[root].shown = true;
        ui[root].offset = Vec2(ui[root].offset.x, -y);
        ui[sign].shown = one.heading.picture.length > 0;
        ui[sign].picture = AssetId.of(one.heading.picture);
        ui[title].text = one.heading.title;
        ui[title].colour = colours[1];
        ui[question].text = one.heading.question;
        ui[question].colour = colours[2];
        return ui[root].size.y;
    }
}

private struct Entry
{
    WidgetId root;
    WidgetId[mostSigns] signs;
    private WidgetId icon, shine, title, note, first, then;
    private float left;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("bookAbility", window);
        left = ui[root].offset.x;
        icon = ui.part(root, "icon");
        shine = ui.part(root, "light");
        title = ui.part(root, "title");
        note = ui.part(root, "note");
        first = ui.part(root, "first");
        then = ui.part(root, "then");
        foreach (i, ref sign; signs)
            sign = ui.part(root, text("sign", i + 1));
    }

    void show(Ui ui, const ref BookView one, size_t column, float y, const(char)[] line, const Vec4[3] colours, bool isLit, float alpha)
    {
        ui[root].shown = true;
        ui[root].offset = Vec2(left + column * ui[root].size.x, -y);
        ui[icon].picture = AssetId.of(one.picture);
        ui[icon].alpha = ui[title].alpha = alpha;       // the line below says why, so it is not paler
        ui[title].text = one.title;
        ui[title].colour = colours[one.passive];
        ui[note].text = line;
        ui[note].colour = colours[isLit ? 0 : 2];
        foreach (i, sign; signs)
        {
            ui[sign].alpha = alpha;
            ui[sign].shown = i < one.signs.length && one.signs[i].picture.length;
            if (ui[sign].shown)
                ui[sign].picture = AssetId.of(one.signs[i].picture);
        }
    }

    void light(Ui ui, bool comesFirst, bool comesThen, bool isPointed)
    {
        ui[first].shown = comesFirst;
        ui[then].shown = comesThen;
        ui[shine].shown = isPointed;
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
