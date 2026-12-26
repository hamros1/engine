/// The player's own size of the interface: the row of the menu under a pointer that does not move, and windows that are open while it changes, against a player
/// who had that size from the start. On the real rows.
module engine.apps.studio.test.interfacesizes;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4, Vec4;
import std.conv : text;
import std.math : abs;

/// What the window does before each picture.
private void fit(Table t, float[2] window)
{
    const rows = Content.named("../..", "free").load!LookTables;
    t.fight.display.resize(window[0], window[1], testFonts(rows), t.fight.display.unitIn(window[0], window[1]));
    t.run(2);
}

unittest // At 1600 by 900: the row is the eleventh of twelve, 42 + 10 * 34 + 13 = 395 below the top of 460, so 165 under the middle, and its buttons are 79 to each side.
         // The pointer stays where it is, and each click goes one step further until there is no more
{
    enum float[2] window = [1600, 900];
    auto t = new Table(false);
    int[] kept;
    t.fight.display.menu.size.keep = (percent) { kept ~= percent; };
    t.tap(Key.escape);
    void press(float[2] at, int times)
    {
        kept = null;
        foreach (_; 0 .. times)
        {
            t.click(at);
            t.fit(window);
        }
    }
    const float[2] minus = [800 - 79 * unit, 450 + 165 * unit];
    press(minus, 6);
    assert(kept == [95, 90, 85], text(kept));
    // The one for more is 158 units to the right of it, and a unit is 0.85 as large now
    const float[2] plus = [minus[0] + 158 * unit * 0.85f, minus[1]];
    press(plus, 8);
    assert(kept == [90, 95, 100, 105, 110], text(kept));
    assert(abs(t.fight.display.unitIn(1600, 900) - unit * 1.1f) < 0.0001f);
    // Opened again it lies in the middle: Exit Game is the last row, 199 under it
    t.tap(Key.escape);
    t.tap(Key.escape);
    t.run(1);
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: 800, y: 450 + 199 * unit * 1.1f};
        t.fight.handle(event);
    }
    assert(t.fight.display.menu.leaves);
}

unittest // Whatever is open while the size changes, or while the window does, lies as if it had been so from the start: in 16:9, in a wide window and in 4:3, with both bars and one that was moved
{
    enum string moved = "actionBar = 60, 180\nchat = 500, 400\n";
    string wrong;
    foreach (float[2] window; [[1600f, 900f], [3440f, 1440f], [1024f, 768f], [1600f, 1200f]])
        foreach (open; ["bags", "spellbook", "talents", "people", "character", "menu"])
        {
            Vec4[][2] places;
            foreach (i, float[2] before; [window, [1280f, 720f]])
            {
                auto t = new Table(false);
                auto hud = t.fight.display;
                hud.loadPlaces(moved);
                hud.menu.secondBar = true;
                if (!i)
                    hud.menu.size.load("95");
                t.fit(before);
                t.tap(Key.tab);
                final switch (open)
                {
                case "bags": hud.toggleBags(); break;
                case "spellbook": hud.toggleBook(); break;
                case "talents": hud.toggleTalents(); break;
                case "people": hud.togglePeople(); break;
                case "character": hud.toggleCharacter(); break;
                case "menu": hud.openMenu(); break;
                }
                t.run(5);
                // As many pictures for both: the one stays as it is
                foreach (size; ["95", "110", "95"])
                {
                    if (i)
                        hud.menu.size.load(size);
                    t.fit(window);
                }
                t.run(5);
                foreach (ref quad; t.fight.over(Mat4.init).quads)
                    places[i] ~= quad.place;
            }
            if (places[0].length != places[1].length)
                wrong ~= text("\n", window, " ", open, " ", places[0].length, " and ", places[1].length);
            else
                foreach (n; 0 .. places[0].length)
                {
                    const a = places[0][n], b = places[1][n];
                    if (abs(a.x - b.x) > 0.6f || abs(a.y - b.y) > 0.6f || abs(a.z - b.z) > 0.6f || abs(a.w - b.w) > 0.6f)
                        wrong ~= text("\n", window, " ", open, " ", n, " ", a, " ", b);
                }
        }
    assert(!wrong.length, wrong[0 .. wrong.length > 3000 ? 3000 : $]);
}

unittest // The chat is 430 by 172 and had better be at 900, 400. A window of 900 by 700 has 1136 units, so there it lies at 706. A click on it chooses nothing, and in a large window it
         // is back. What was dragged counts, also when another window comes to the front meanwhile: 10 pixels are 9.48 units, 200 are 189.63
{
    import std.algorithm : findSplit;
    import std.conv : to;

    enum float[2] small = [900, 700], large = [1600, 900];
    auto t = new Table(false);
    string[] kept;
    t.fight.display.places.store = (text) { kept ~= text; };
    t.fight.display.loadPlaces("chat = 900, 400\n");
    float x() { return kept[$ - 1].findSplit("chat = ")[2].findSplit(",")[0].to!float; }
    void send(InputEvent.Kind kind, float[2] at)
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: at[0], y: at[1]};
        t.fight.handle(event);
    }
    void open(float[2] window)              // the ninth of twelve rows is 97 under the middle
    {
        t.fit(window);
        t.tap(Key.escape);
        t.click([window[0] / 2, window[1] / 2 + 97 * t.fight.display.unitIn(window[0], window[1])]);
        t.run(2);
        assert(t.fight.display.places.isOpen);
    }
    open(small);
    const one = 900 / 1136.0f;
    const float[2] there = [(706 + 215) * one, 700 - (400 + 86) * one];
    send(InputEvent.Kind.buttonDown, there);
    send(InputEvent.Kind.pointer, there);
    send(InputEvent.Kind.buttonUp, there);
    assert(!kept.length, text(kept));
    t.tap(Key.escape);

    open(large);
    float[2] at = [(900 + 215) * unit, 900 - (400 + 86) * unit];
    send(InputEvent.Kind.buttonDown, at);
    at[0] += 10;
    send(InputEvent.Kind.pointer, at);
    send(InputEvent.Kind.buttonUp, at);
    assert(kept.length == 1 && abs(x - 909.48f) < 0.1f, text(kept));
    send(InputEvent.Kind.buttonDown, at);
    at[0] -= 200;
    send(InputEvent.Kind.pointer, at);
    send(InputEvent.Kind.focusLost, at);
    assert(kept.length == 2 && abs(x - 719.85f) < 0.1f, text(kept));
    t.fit(small);
    t.fit(large);
    send(InputEvent.Kind.buttonDown, at);
    at[0] += 10;
    send(InputEvent.Kind.pointer, at);
    send(InputEvent.Kind.buttonUp, at);
    assert(kept.length == 3 && abs(x - 729.33f) < 0.1f, text(kept));
}
