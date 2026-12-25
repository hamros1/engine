/// A line that one writes with the keyboard, in the window of the forge.
module engine.client.forge.written;

import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import std.math : round;

package struct Written
{
    WidgetId root;
    TextField line;
    bool writes;
    private WidgetId words, cursor;
    private float blink = 0;

    this(Ui ui, WidgetId where, size_t longest)
    {
        root = ui.create("field", where);
        words = ui.part(root, "text");
        cursor = ui.part(root, "cursor");
        line.most = longest;
    }

    void begin()
    {
        writes = true;
        blink = 0;
    }

    /// While it has the keyboard no key does anything else. Releases still reach the game.
    bool takes(const InputEvent event)
    {
        if (!writes)
            return false;
        blink = 0;
        if (event.kind == InputEvent.Kind.text)
        {
            line.type(event.letter);
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown)
            return false;
        if (event.key == Key.escape || event.key == Key.enter)
            writes = false;
        else
            line.move(event.key);
        return true;
    }

    void show(Ui ui, float seconds)
    {
        blink = (blink + seconds) % 1;
        ui[words].text = line.text;
        if (!ui.hasLetters)
            return;
        const place = ui.placeOf(words);
        const at = line.place(ui.fontOf(words), round(place.z - place.x));
        ui[cursor].shown = writes && blink < 0.5f;
        ui[cursor].offset = ui[words].offset + Vec2(at.x, -at.y) * (1 / ui.unit);
    }
}
