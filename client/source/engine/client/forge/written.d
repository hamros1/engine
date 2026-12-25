/// A line that one writes with the keyboard, in the window of the forge.
module engine.client.forge.written;

import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : max, min;

package struct Written
{
    WidgetId root;
    TextField line;
    bool writes;
    private WidgetId words, cursor;
    private float blink = 0;
    private Vec2 begins;                    /// where the words begin while they have their size

    this(Ui ui, WidgetId where, size_t longest)
    {
        root = ui.create("field", where);
        words = ui.part(root, "text");
        cursor = ui.part(root, "cursor");
        line.most = longest;
        begins = ui[words].offset;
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
        const place = ui.placeOf(root), room = (place.z - place.x) / ui.unit - 2 * begins.x;
        if (!ui.hasLetters || room <= 0)
            return;
        // Always one line: what is wider than the field stands smaller in it
        const wide = ui.fontOf(words).widthOf(line.text) / ui.unit, share = min(1, room / max(wide + 1, 1)), high = ui[words].size.y;
        ui[words].scale = share;
        ui[words].size.x = room / share;
        ui[words].offset = begins / share - Vec2(0, high * (1 - share) / 2) / share;
        const at = line.place(ui.fontOf(words), float.max);
        ui[cursor].shown = writes && blink < 0.5f;
        ui[cursor].offset = begins + Vec2(at.x * share / ui.unit, 0);
    }
}
