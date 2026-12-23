/// The parts of the screens before the game, from the rows `entrance` of the widgets: lines to write in, buttons to press and lines that say something. It knows nothing of
/// what they are for.
module engine.client.entrance.form;

import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec2, Vec4;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import std.array : replicate;
import std.math : round;

/// What the player did in this step: pressed the button with this name, or Enter in a line.
struct Pressed
{
    string button;
    bool enter;
}

final class Form
{
    private static struct Line
    {
        string name;
        WidgetId root, label, box, text, cursor;
        TextField field;
        bool isSecret;
    }

    private static struct Button
    {
        string name;
        WidgetId root, label, light;
        bool isChosen;
    }

    private Ui ui;
    private WidgetId root;
    private Line[] lines;
    private Button[] buttons;
    private size_t writes = nobody;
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
        lines ~= Line(name, place, ui.part(one, "label"), ui.part(one, "box"), ui.part(one, "text"), ui.part(one, "cursor"), TextField(most), isSecret);
    }

    void addButton(string name)
    {
        const place = ui.part(root, name), one = ui.create("option", place);
        ui[ui.part(one, "label")].text = ui[place].text;
        buttons ~= Button(name, place, ui.part(one, "label"), ui.part(one, "light"));
    }

    /// One of several below each other in the part of this name.
    void addRow(string place, string name, size_t number, string text)
    {
        const row = ui.create("entranceRow", ui.part(root, place)), one = ui.create("option", row);
        ui[row].offset = ui[row].offset + Vec2(0, -float(number) * ui[row].size.y);
        ui[ui.part(one, "label")].text = text;
        buttons ~= Button(name, row, ui.part(one, "label"), ui.part(one, "light"));
    }

    /// Nothing is to be seen behind it.
    void dark(bool on)
    {
        ui[ui.part(root, "dark")].shown = on;
    }

    /// Only these are there. The first line of them that is empty gets the keyboard.
    void show(const string[] names)
    {
        import std.algorithm : canFind;

        writes = nobody;
        foreach (i, ref one; lines)
        {
            ui[one.root].shown = names.canFind(one.name);
            if (writes == nobody && ui[one.root].shown && !one.field.text.length)
                writes = i;
        }
        foreach (ref one; buttons)
            ui[one.root].shown = names.canFind(one.name);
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

    /// The one that is chosen is lit.
    void mark(string button, bool isOn, const Vec4[2] colours)
    {
        foreach (ref one; buttons)
            if (one.name == button)
            {
                one.isChosen = isOn;
                ui[one.label].colour = colours[isOn];
            }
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
            if (event.letter == '\r')
                pressed.enter = true;
            else if (writes != nobody)
                lines[writes].field.type(event.letter);
            blink = 0;
            break;
        case InputEvent.Kind.keyDown:
            if (event.key == Key.tab)
                next();
            else if (writes != nobody)
                lines[writes].field.move(event.key);
            blink = 0;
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
        writes = nobody;
        foreach (ref one; buttons)
            if (ui.contains(one.root, pointer))
                pressed.button = one.name;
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

    private void next()
    {
        foreach (step; 1 .. lines.length + 1)
        {
            const i = (writes == nobody ? step - 1 : writes + step) % lines.length;
            if (ui[lines[i].root].shown)
            {
                writes = i;
                return;
            }
        }
    }

    /// Colours are of a line, and of the one that has the keyboard.
    void draw(float seconds, const Vec4[2] colours)
    {
        blink = (blink + seconds) % 1;
        foreach (ref one; buttons)
            ui[one.light].shown = one.isChosen || ui.contains(one.root, pointer);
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
            ui[one.box].colour = colours[writes == i];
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
