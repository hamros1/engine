/// Where the player keeps the large parts of the interface. While they are being moved each has a cover that can be dragged. After WoW's Edit Mode.
module engine.client.places;

import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec2;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : clamp, max;
import std.array : array;
import std.conv : ConvException, text, to;
import std.math : abs;

final class Places
{
    void delegate(string) store;            /// takes the places whenever one changes
    bool isOpen;

    private struct Part
    {
        string name;
        WidgetId root, cover;
        Vec2 start;                         /// as in the rows
        Vec2 chosen;                        /// as the player has it. In a window without room for that it lies elsewhere
    }

    private Part[] parts;
    private WidgetId help;
    private size_t held = nobody;
    private bool moved;                     /// it lies elsewhere since the press
    private float[2] at = 0;                /// the pointer, when it last moved
    private enum size_t nobody = size_t.max;

    /// The names are those of the screens. A root's text is what its cover says.
    this(Ui ui, const string[] names, const WidgetId[] roots)
    {
        store = (text) {};
        help = ui.create("moveHelp");
        foreach (i, name; names)
        {
            Part part = {name: name, root: roots[i], cover: ui.create("moveCover"), start: ui[roots[i]].offset, chosen: ui[roots[i]].offset};
            ui[ui.part(part.cover, "title")].text = ui[roots[i]].text;
            parts ~= part;
        }
    }

    void open(Ui ui, bool shown)
    {
        isOpen = shown;
        letGo(ui);
        ui[help].shown = shown;
        foreach (ref part; parts)
            ui[part.cover].shown = shown;
    }

    /// While they are moved everything is about that. Only a press that hits no cover goes on to the world.
    bool takes(Ui ui, const InputEvent event, Vec2 window)
    {
        if (!isOpen)
            return false;
        final switch (event.kind)
        {
        case InputEvent.Kind.keyDown:
            if (event.key == Key.escape)
                open(ui, false);
            return true;
        case InputEvent.Kind.buttonDown:
            at = [event.x, event.y];
            letGo(ui);
            foreach (i, ref part; parts)
                if (ui.contains(part.cover, at))
                {
                    if (event.button == MouseButton.left)
                        held = i;
                    else if (event.button == MouseButton.right)
                    {
                        ui[part.root].offset = part.chosen = part.start;
                        store(save(ui));
                    }
                    return true;
                }
            return false;
        case InputEvent.Kind.pointer:
            if (held == nobody)
                return false;
            const before = ui[parts[held].root].offset;
            drag(ui, parts[held], Vec2(event.x - at[0], event.y - at[1]), window);
            if (ui[parts[held].root].offset != before)
            {
                parts[held].chosen = ui[parts[held].root].offset;
                moved = true;
            }
            at = [event.x, event.y];
            return true;
        case InputEvent.Kind.buttonUp:
            if (held == nobody || event.button != MouseButton.left)
                return false;
            letGo(ui);
            return true;
        case InputEvent.Kind.focusLost:
            letGo(ui);
            return false;
        case InputEvent.Kind.keyUp, InputEvent.Kind.text, InputEvent.Kind.wheel, InputEvent.Kind.turn, InputEvent.Kind.resized,
            InputEvent.Kind.closed, InputEvent.Kind.pointerLeft:
            return false;
        }
    }

    /// A press that moved nothing chooses nothing: a small window may have pushed it aside.
    private void letGo(Ui ui)
    {
        held = nobody;
        if (moved)
            store(save(ui));
        moved = false;
    }

    /// It stays whole inside the window.
    private static void drag(Ui ui, ref Part part, Vec2 by, Vec2 window)
    {
        const now = ui.placeOf(part.root);
        if (window.x <= 0 || now.z <= now.x)        // no picture of it yet
            return;
        const x = clamp(now.x + by.x, 0, max(0, window.x - (now.z - now.x))) - now.x;
        const y = clamp(now.y + by.y, 0, max(0, window.y - (now.w - now.y))) - now.y;
        if (abs(x) < 0.5f && abs(y) < 0.5f)
            return;
        const pixels = ui.unit * ui[part.root].scale;
        ui[part.root].offset += Vec2(x, -y) * (1 / pixels);
        ui.draw();                          // two moves can come before the next picture
    }

    /// The window or the size of the interface changes: everything goes back to where the player wants it, and show looks whether there is room.
    void settle(Ui ui)
    {
        foreach (ref part; parts)
            ui[part.root].offset = part.chosen;
    }

    /// The covers lie over what they move, which is shown for that time even when it has nothing to show.
    void show(Ui ui, Vec2 window)
    {
        foreach (ref part; parts)
            if (ui[part.root].offset != part.start)
                drag(ui, part, Vec2.init, window);      // the file or a smaller window put it outside
        if (!isOpen)
            return;
        foreach (ref part; parts)
        {
            ui[part.root].shown = true;
            const place = ui.placeOf(part.root);
            ui[part.cover].offset = Vec2(place.x, -place.y) * (1 / ui.unit);
            ui[part.cover].size = Vec2(place.z - place.x, place.w - place.y) * (1 / ui.unit);
        }
    }

    /// One line for each that is not where it began.
    string save(Ui ui) const
    {
        string lines;
        foreach (ref part; parts)
            if (part.chosen != part.start)
                lines ~= text(part.name, " = ", part.chosen.x, ", ", part.chosen.y, "\n");
        return lines;
    }

    /// Takes what save gave. What it does not understand stays where it begins.
    void load(Ui ui, string source)
    {
        import std.algorithm : findSplit;
        import std.math : isFinite;
        import std.string : lineSplitter, strip;

        foreach (line; source.lineSplitter)
        {
            const sides = line.findSplit("="), numbers = sides[2].findSplit(",");
            foreach (ref part; parts)
                if (part.name == sides[0].strip)
                    try
                    {
                        const x = numbers[0].strip.to!float, y = numbers[2].strip.to!float;
                        if (x.isFinite && y.isFinite)
                            ui[part.root].offset = part.chosen = Vec2(x, y);
                    }
                    catch (ConvException)
                    {
                    }
        }
    }
}
