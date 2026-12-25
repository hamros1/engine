/// The equipment sets beside the character. A click on one puts it on; its name is written below.
module engine.client.goods.sets;

import engine.client.goods.cell : Cell;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.protocol.items : Box, mostSets, SaveSet, wornPlaces;
import engine.scene.frame : AssetId;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView, SetView, ThingView;
import std.algorithm : canFind;
import std.math : round;
import std.string : strip;

package struct SetsPanel
{
    enum size_t first = 12_000, fresh = 12_100, save = 12_101, remove = 12_102, nameField = 12_103, iconButton = 12_104;
    private enum size_t longest = 16;       /// letters of a name, as in WoW

    bool isOpen;
    ubyte chosen;                           /// the number of the set below, or 0
    private uint icon;                      /// an item
    private WidgetId root, nobody, box, words, cursor, picture;
    private WidgetId[mostSets] rows;
    private WidgetId[3] buttons;
    private const(SetView)[] sets;
    private const(ThingView)[] worn;
    private TextField name;
    private string whole, missing;
    private bool writes;
    private float blink = 0;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("sets", window);
        nobody = ui.part(root, "nobody");
        box = ui.create("field", ui.part(root, "name"));
        words = ui.part(box, "text");
        cursor = ui.part(box, "cursor");
        picture = ui.create("setIcon", ui.part(root, "icon"));
        whole = ui[ui.part(root, "worn")].text.idup;
        missing = ui[ui.part(root, "missing")].text.idup;
        foreach (i, part; ["fresh", "save", "remove"])
        {
            const where = ui.part(root, part);
            buttons[i] = ui.create("option", where);
            ui[ui.part(buttons[i], "label")].text = ui[where].text;
        }
        const top = ui[ui.part(root, "rows")].offset;
        foreach (i, ref row; rows)
        {
            row = ui.create("setRow", root);
            ui[row].offset = Vec2(top.x, top.y - i * (ui[row].size.y + 2));
        }
        name.most = longest;
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        writes = false;
    }

    bool find(WidgetId widget, out size_t number) const
    {
        number = size_t.max;
        foreach (i, row; rows)
            if (row == widget)
                number = first + i;
        foreach (i, button; buttons)
            if (button == widget)
                number = fresh + i;
        if (widget == box)
            number = nameField;
        if (widget == picture)
            number = iconButton;
        return number != size_t.max || widget == root;
    }

    /// The set in this row, or 0.
    ubyte at(size_t number) const
    {
        return number >= first && number - first < sets.length ? sets[number - first].number : 0;
    }

    void choose(ubyte number)
    {
        chosen = number;
        foreach (ref one; sets)
            if (one.number == number)
            {
                name.set(one.name);
                icon = one.icon;
            }
    }

    /// Another one, under the first number that is free. It is there when it is saved.
    void begin()
    {
        foreach (ubyte number; 1 .. mostSets + 1)
            if (!sets.canFind!(one => one.number == number))
            {
                chosen = number;
                name.set("");
                icon = 0;
                nextIcon();
                return write();
            }
    }

    void write()
    {
        writes = chosen > 0;
        blink = 0;
    }

    void leave()
    {
        writes = false;
    }

    /// The picture of the next thing that is worn.
    void nextIcon()
    {
        size_t next;
        foreach (i, ref one; worn)
            if (pictureOf(one) == icon)
                next = i + 1;
        if (worn.length)
            icon = pictureOf(worn[next % $]);
    }

    private static uint pictureOf(const ref ThingView thing)
    {
        return thing.item;
    }

    /// The wish to keep what is worn under this name, or to forget the set. False: there is nothing to keep it under.
    private bool wish(bool forget, out SaveSet what)
    {
        writes = false;
        if (!chosen || !forget && !name.text.strip.length)
            return false;
        what = SaveSet(0, chosen, forget ? null : name.text.strip, forget ? 0 : icon);
        if (forget)
        {
            chosen = 0;
            name.set("");
        }
        return true;
    }

    /// One of the buttons. True when there is something to ask the server for.
    bool press(size_t number, out SaveSet what)
    {
        if (number == fresh)
            begin();
        else if (number == nameField)
            write();
        else if (number == iconButton)
            nextIcon();
        return (number == save || number == remove) && wish(number == remove, what);
    }

    /// While the name has the keyboard no key does anything else. Releases still reach the game.
    bool takes(const InputEvent event)
    {
        if (!isOpen || !writes)
            return false;
        blink = 0;
        if (event.kind == InputEvent.Kind.text)
        {
            name.type(event.letter);
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown)
            return false;
        if (event.key == Key.escape || event.key == Key.enter)
            writes = false;
        else
            name.move(event.key);
        return true;
    }

    /// Colours are of what is written, of what counts, and of what is less.
    void show(Ui ui, const ref GoodsView view, float[2] pointer, float seconds, const Vec4[3] colours)
    {
        if (!isOpen)
            return;
        sets = view.sets;
        const(ThingView)[] now;
        foreach (ubyte slot; 0 .. wornPlaces)
            if (const thing = view.at(Box.worn, slot))
                now ~= *thing;
        worn = now;
        ui[nobody].shown = !sets.length;
        foreach (i, row; rows)
        {
            ui[row].shown = i < sets.length;
            if (i >= sets.length)
                continue;
            const one = &sets[i];
            ui[ui.part(row, "icon")].shown = one.picture.length > 0;
            ui[ui.part(row, "icon")].picture = AssetId.of(one.picture);
            ui[ui.part(row, "title")].text = one.name;
            ui[ui.part(row, "title")].colour = colours[one.number == chosen];
            ui[ui.part(row, "note")].text = one.isWorn ? whole : one.isWhole ? "" : missing;
            ui[ui.part(row, "light")].shown = ui.contains(row, pointer);
        }
        foreach (i, button; buttons)
        {
            ui[button].shown = i == 0 ? sets.length < mostSets : chosen > 0;
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        }
        ui[box].shown = ui[picture].shown = chosen > 0;
        string shows;
        foreach (ref one; view.things)
            if (one.item == icon)
                shows = one.picture;
        ui[ui.part(picture, "icon")].shown = shows.length > 0;
        ui[ui.part(picture, "icon")].picture = AssetId.of(shows);
        blink = (blink + seconds) % 1;
        ui[words].text = name.text;
        if (!ui.hasLetters)
            return;
        const place = ui.placeOf(words);
        const at = name.place(ui.fontOf(words), round(place.z - place.x));
        ui[cursor].shown = writes && blink < 0.5f;
        ui[cursor].offset = ui[words].offset + Vec2(at.x, -at.y) * (1 / ui.unit);
    }
}
