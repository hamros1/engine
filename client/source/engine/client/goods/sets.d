/// The equipment sets beside the character. A click chooses one; what can be done with it stands below.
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
    enum size_t first = 12_000, fresh = 12_100, save = 12_101, remove = 12_102, wear = 12_103, take = 12_104, nameField = 12_105, iconButton = 12_106;
    private enum size_t longest = 16;       /// letters of a name, as in WoW

    bool isOpen;
    ubyte chosen;                           /// the number of the set below, or 0
    private uint icon;                      /// an item
    package(engine.client) WidgetId root;
    private WidgetId nobody, box, words, cursor, picture;
    private WidgetId[mostSets] rows;
    private WidgetId[5] buttons;            /// in the order of their numbers
    private const(SetView)[] sets;
    private const(ThingView)[] worn;
    private TextField name;
    private string whole, missing, saves, deletes, sure, keepIt;
    private bool writes;
    private bool asks;                      /// whether the chosen set shall really go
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
        sure = ui[ui.part(root, "sure")].text.idup;
        keepIt = ui[ui.part(root, "keep")].text.idup;
        foreach (i, part; ["fresh", "save", "remove", "wear", "take"])
        {
            const where = ui.part(root, part);
            buttons[i] = ui.create("option", where);
            ui[ui.part(buttons[i], "label")].text = ui[where].text;
        }
        saves = ui[ui.part(root, "save")].text.idup;
        deletes = ui[ui.part(root, "remove")].text.idup;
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
        writes = asks = false;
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
        asks = false;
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
                asks = false;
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

    /// The chosen one is saved, and not only being written.
    private bool isSaved() const
    {
        return sets.canFind!(one => one.number == chosen);
    }

    /// The wish to save the chosen set under this name, or to forget it. Keeps: with the clothes that are in it. False: it has no name.
    private bool wish(bool forget, bool keeps, out SaveSet what)
    {
        writes = false;
        if (!chosen || !forget && !name.text.strip.length)
            return false;
        what = SaveSet(0, chosen, forget ? null : name.text.strip, forget ? 0 : icon, null, null, keeps && isSaved);
        if (forget)
        {
            chosen = 0;
            name.set("");
        }
        return true;
    }

    /// One of the buttons but the one that puts it on. True when there is something to ask the server for. Delete asks first, and then the two buttons
    /// change: what keeps the set lies where Delete was, so that nobody loses one by pressing twice.
    bool press(size_t number, out SaveSet what)
    {
        const asked = asks;
        asks = number == remove && !asked;
        if (asked && number == save)
            return wish(true, false, what);
        if (number == fresh)
            begin();
        else if (number == nameField)
            write();
        else if (number == iconButton)
            nextIcon();
        return (number == save || number == take) && wish(false, number == save, what);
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

    /// Which one is to be put on, or 0.
    ubyte wanted(size_t number) const
    {
        return number == wear && isSaved ? chosen : 0;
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
            ui[button].shown = i == 0 ? sets.length < mostSets : i == 1 ? chosen > 0 : isSaved && (i == 2 || !asks);
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        }
        ui[ui.part(buttons[1], "label")].text = asks ? sure : saves;
        ui[ui.part(buttons[2], "label")].text = asks ? keepIt : deletes;
        ui[ui.part(root, "asks")].shown = asks;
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
