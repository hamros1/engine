/// The parts of the screens before the game, from the rows `entrance` of the widgets: lines to write in, buttons to press and lines that say something. It knows nothing of
/// what they are for. How they look is painted by entrance.sheets.
module engine.client.entrance.form;

import engine.client.ink : black, paper;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec2, Vec4;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapText;
import std.algorithm : canFind, countUntil;
import std.array : replicate;

/// What the player did in this step: pressed the button with this name, or Enter in a line.
struct Pressed
{
    string button;
    bool enter;
}

/// How a button is painted.
package enum Shape : ubyte { plain, main, tick, row }

/// A line or a button that shows. Lit: the pointer or the keyboard is there. On: it is chosen, or its line has the keyboard.
package struct Spot
{
    string name;
    WidgetId root;
    bool isLine, lit, on, hasKeys;
    Shape shape;
}

final class Form
{
    private static struct Line
    {
        string name;
        WidgetId root, text, cursor;
        TextField field;
        bool isSecret;
    }

    private static struct Button
    {
        string name;
        WidgetId root, label;
        Shape shape;
        bool isChosen;
    }

    /// One below the other in the sheet. The offset of its row says how far from the left edge, and how far below the one before.
    private static struct Stacked
    {
        WidgetId root;
        Vec2 gap;
        bool isText;
    }

    private Ui ui;
    private WidgetId root;
    private Line[] lines;
    private Button[] buttons;
    private Stacked[] column;
    private string[] order;             /// in which the Tab key goes through them
    private size_t writes = nobody;
    private string held;                /// the button that has the keyboard, if no line has it
    private bool back;                  /// Shift is down
    private float[2] pointer = [-1, -1];
    private float blink = 0;
    private Pressed pressed;
    private enum size_t nobody = size_t.max;

    this(Ui ui)
    {
        this.ui = ui;
        root = ui.create("entrance");
    }

    /// At the part with this name, which has the words beside it.
    void addLine(string name, size_t most, bool isSecret = false)
    {
        const place = ui.part(root, name), one = ui.create("entranceLine", place);
        ui[ui.part(one, "label")].text = ui[place].text;
        lines ~= Line(name, place, ui.part(one, "text"), ui.part(one, "cursor"), TextField(most), isSecret);
        ui[lines[$ - 1].text].colour = black;
        ui[lines[$ - 1].cursor].colour = black;
        order ~= name;
    }

    void addButton(string name, Shape shape = Shape.plain)
    {
        const place = ui.part(root, name), one = ui.create(shape == Shape.main ? "entranceMain" : "entranceButton", place);
        ui[ui.part(one, "label")].text = ui[place].text;
        buttons ~= Button(name, place, ui.part(one, "label"), shape);
        order ~= name;
    }

    /// One of several below each other in the part of this name. ByTab: the Tab key stops there.
    void addRow(string place, string name, size_t number, string text, bool byTab)
    {
        const row = ui.create("entranceRow", ui.part(root, place)), one = ui.create("entranceButton", row);
        ui[row].offset = ui[row].offset + Vec2(0, -float(number) * ui[row].size.y);
        ui[ui.part(one, "label")].text = text;
        buttons ~= Button(name, row, ui.part(one, "label"), Shape.row);
        if (byTab)
            order ~= name;
    }

    /// These parts lie below each other in the sheet, in this order, as far as they show.
    void stack(const string[] names)
    {
        foreach (name; names)
        {
            const place = ui.part(root, name);
            column ~= Stacked(place, ui[place].offset, name == "message" || name == "vow");
        }
    }

    /// Lays them out anew, since the words have changed, and makes the sheet as high as they are. AtRight: the sheet is as far from the right edge as else from the left.
    private void arrange()
    {
        const sheet = ui.part(root, "sheet"), whole = ui.placeOf(root);
        float down = head;
        foreach (ref one; column)
        {
            auto part = &ui[one.root];
            if (!part.shown || one.isText && !part.text.length)
                continue;
            down += -one.gap.y;
            part.offset = Vec2(one.gap.x, -down);
            if (one.isText)
            {
                const font = &ui.fontOf(one.root);
                const rows = wrapText(*font, part.text, part.size.x * ui.unit).length;
                part.size.y = (1 + (rows - 1) * 1.25f) * font.height / ui.unit;       // a quarter of a line between two
            }
            down += part.size.y + (one.isText ? below : 0);
        }
        ui[sheet].size.y = down + foot + room;
        if (margin == 0)
            margin = ui[sheet].offset.x;
        ui[sheet].offset.x = atRight ? (whole.z - whole.x) / ui.unit - ui[sheet].size.x - margin : margin;
    }

    private enum float head = 30;       /// room for the title
    private enum float below = 8;       /// what one reads, more than what one presses, needs air
    private enum float foot = 24;       /// from the last part to the lower edge of the sheet
    private float margin = 0;           /// from the edge of the window
    bool atRight;
    float room = 0;                     /// kept free at the foot of the sheet

    /// Whether a part that is no line and no button shows.
    void reveal(string part, bool on)
    {
        ui[ui.part(root, part)].shown = on;
    }

    /// It covers the window.
    WidgetId whole() const
    {
        return root;
    }

    /// Where a part lies, as of the last draw.
    Vec4 placeOf(string part)
    {
        return ui.placeOf(ui.part(root, part));
    }

    /// Only these are there. The first line of them that is empty gets the keyboard.
    void show(const string[] names)
    {
        writes = nobody;
        foreach (i, ref one; lines)
        {
            ui[one.root].shown = names.canFind(one.name);
            if (writes == nobody && ui[one.root].shown && !one.field.text.length)
                writes = i;
        }
        foreach (ref one; buttons)
            ui[one.root].shown = names.canFind(one.name);
        if (writes != nobody || !names.canFind(held))       // else the same button is still there
            held = null;
        blink = 0;
    }

    string text(string line)
    {
        return find(line).field.text;
    }

    void set(string line, string text)
    {
        find(line).field.set(text);
    }

    /// The words of a part, as they are now.
    void say(string part, string text)
    {
        ui[ui.part(root, part)].text = text;
    }

    string said(string part)
    {
        return ui[ui.part(root, part)].text.idup;
    }

    void rename(string button, string text)
    {
        foreach (ref one; buttons)
            if (one.name == button)
                ui[one.label].text = text;
    }

    /// This one is chosen, or not.
    void mark(string button, bool isOn)
    {
        foreach (ref one; buttons)
            if (one.name == button)
                one.isChosen = isOn;
    }

    /// As if the player had pressed it.
    void press(string button)
    {
        pressed.button = button;
    }

    bool shows(string name)
    {
        foreach (ref one; buttons)
            if (one.name == name)
                return ui[one.root].shown;
        foreach (ref one; lines)
            if (one.name == name)
                return ui[one.root].shown;
        return false;
    }

    /// All that show.
    package Spot[] spots()
    {
        Spot[] all;
        foreach (i, ref one; lines)
            if (ui[one.root].shown)
                all ~= Spot(one.name, one.root, true, ui.contains(one.root, pointer), writes == i, writes == i);
        foreach (ref one; buttons)
            if (ui[one.root].shown)
                all ~= Spot(one.name, one.root, false, ui.contains(one.root, pointer) || held == one.name, one.isChosen, held == one.name, one.shape);
        return all;
    }

    void handle(const InputEvent event)
    {
        switch (event.kind)
        {
        case InputEvent.Kind.pointer:
            pointer = [event.x, event.y];
            break;
        case InputEvent.Kind.buttonDown:
            pointer = [event.x, event.y];
            if (event.button == MouseButton.left)
                click();
            break;
        case InputEvent.Kind.text:
            if (held.length)
            {
                if (event.letter == '\r' || event.letter == ' ')
                    pressed.button = held;
            }
            else if (event.letter == '\r')
                pressed.enter = true;
            else if (writes != nobody)
                lines[writes].field.type(event.letter);
            blink = 0;
            break;
        case InputEvent.Kind.keyDown:
            if (event.key == Key.leftShift || event.key == Key.rightShift)
                back = true;
            else if (event.key == Key.tab)
                next(back ? -1 : 1);
            else if (event.key == Key.escape && shows("back"))
                pressed.button = "back";
            else if (writes != nobody)
                lines[writes].field.move(event.key);
            blink = 0;
            break;
        case InputEvent.Kind.keyUp:
            if (event.key == Key.leftShift || event.key == Key.rightShift)
                back = false;
            break;
        case InputEvent.Kind.focusLost:
            back = false;
            break;
        default:
            break;
        }
    }

    /// What was pressed since the last time.
    Pressed take()
    {
        scope (exit)
            pressed = Pressed.init;
        return pressed;
    }

    private void click()
    {
        held = null;
        foreach (ref one; buttons)
            if (ui.contains(one.root, pointer))
            {
                pressed.button = one.name;
                return;                 // whoever writes goes on in the same line
            }
        writes = nobody;
        foreach (i, ref one; lines)
            if (ui.contains(one.root, pointer))
            {
                writes = i;
                const place = ui.placeOf(one.text);
                auto shown = shownOf(one);
                shown.point(Vec2(pointer[0] - place.x, pointer[1] - place.y), ui.fontOf(one.text), wide);
                one.field = one.isSecret ? one.field : shown;
            }
        blink = 0;
    }

    /// To the next line or button that shows, or the one before.
    private void next(int way)
    {
        const here = writes != nobody ? lines[writes].name : held;
        ptrdiff_t at = order.countUntil(here);
        if (at < 0)
            at = way > 0 ? -1 : 0;
        foreach (_; 0 .. order.length)
        {
            at = (at + way + order.length) % order.length;
            if (!shows(order[at]))
                continue;
            writes = lines.countUntil!(one => one.name == order[at]);       // nobody, if it is a button
            held = writes == nobody ? order[at] : null;
            return;
        }
    }

    void draw(float seconds)
    {
        blink = (blink + seconds) % 1;
        // What is chosen, and the main one, is written in ink on a bright strip
        foreach (ref one; buttons)
            ui[one.label].colour = one.shape == Shape.main || one.shape == Shape.row && one.isChosen ? black : paper;
        arrange();
        foreach (i, ref one; lines)
        {
            const shown = shownOf(one);
            const font = &ui.fontOf(one.text);
            const at = shown.place(*font, wide).x, room = ui[one.text].size.x * ui.unit;
            // of a long one the end is to be seen, where the letters go
            size_t first;
            while (first < shown.text.length && font.widthOf(shown.text[first .. $]) > room)
                first += strideOf(shown.text, first);
            ui[one.text].text = shown.text[first .. $];
            ui[one.cursor].shown = writes == i && blink < 0.5f;
            ui[one.cursor].offset = ui[one.text].offset + Vec2((at - font.widthOf(shown.text[0 .. first])) / ui.unit, 0);
        }
    }

    private enum wide = 100_000f;       /// a line never becomes two

    private static size_t strideOf(string text, size_t at)
    {
        import std.utf : stride;

        return stride(text, at);
    }

    /// A password is a row of stars, with the cursor at its end.
    private static TextField shownOf(const ref Line one)
    {
        if (!one.isSecret)
            return one.field;
        TextField stars = {most: one.field.most};
        stars.set("*".replicate(one.field.length));
        return stars;
    }

    private ref Line find(string name)
    {
        foreach (ref one; lines)
            if (one.name == name)
                return one;
        assert(false, "there is no line " ~ name);
    }
}
