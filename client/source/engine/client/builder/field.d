/// One line that one can type in: a box, the text in it and the cursor, each a part of a screen by the same name.
module engine.client.builder.field;

import engine.core.input : Key;
import engine.core.math : Vec2, Vec4;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;

package struct Field
{
    private WidgetId box, words, cursor;
    private TextField field;
    private float blink = 0;
    private bool fresh;                     /// the first letter takes the place of what was there

    this(Ui ui, WidgetId root, string name, size_t most)
    {
        box = ui.part(root, name ~ "Box");
        words = ui.part(root, name ~ "Text");
        cursor = ui.part(root, name ~ "Cursor");
        field.most = most;
    }

    string text() const { return field.text; }
    void set(string text) { field.set(text); }
    bool isAt(const Ui ui, float[2] at) const { return ui.contains(box, at); }

    void begin()
    {
        fresh = true;
        blink = 0;
    }

    void type(dchar letter)
    {
        if (fresh)
            field.set("");
        fresh = false;
        blink = 0;
        field.type(letter);
    }

    void move(Key key)
    {
        fresh = false;
        blink = 0;
        field.move(key);
    }

    void show(Ui ui, bool writes, float seconds, Vec4 less, Vec4 chosen)
    {
        blink = blink + seconds >= 1 ? 0 : blink + seconds;
        ui[words].text = field.text;
        ui[words].colour = writes && fresh ? chosen : Vec4(1, 1, 1, 1);
        ui[box].colour = writes ? chosen : less;
        ui[cursor].shown = writes && blink < 0.5f;
        if (writes && ui.hasLetters)
        {
            const at = field.place(ui.fontOf(words), 10_000);
            ui[cursor].offset = ui[words].offset + Vec2(at.x / ui.unit, 0);
        }
    }
}

/// Two places behind the point, and none that say nothing.
package string shortly(float number)
{
    import std.string : format;

    auto line = format("%.2f", number);
    while (line[$ - 1] == '0')
        line = line[0 .. $ - 1];
    if (line[$ - 1] == '.')
        line = line[0 .. $ - 1];
    return line == "-0" ? "0" : line;
}

unittest
{
    assert(shortly(2) == "2" && shortly(-1.25f) == "-1.25" && shortly(0.5f) == "0.5" && shortly(-0.001f) == "0" && shortly(100) == "100");
}
