/// The menu and the key screen, through the same windows as two players.
module engine.apps.studio.test.keys;

import engine.apps.studio.test.clicks : Table, unit;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.unit : UnitId;

private enum me = UnitId(1);

// Both panels lie around the middle of 1600 by 900 pixels. The menu is 256 units high, with six options of 24, 34 apart, from 42 below its top.
private enum float[2] toKeys = [800, 450 + 28 * unit], leave = [800, 450 + 96 * unit];
// The key screen is 1108 by 560, with its buttons of 125 by 24 at 14 from the bottom.
private enum float low = 450 + 254 * unit;
private enum float[2] reset = [800 - 477.5f * unit, low], unbind = [800 - 342.5f * unit, low], okay = [800 + 342.5f * unit, low],
    cancel = [800 + 477.5f * unit, low];

// The order of commands.txt.
private enum { forward = 0, firstSlot = 7, dash = 19 }

/// Two columns, 548 apart, of 22 rows of 20 from 42 below the top. Of each the last 150 units are the second key, and the 150 before a gap of 6 the first.
private float[2] field(int command, int place)
{
    return [800 + (-274 + 548 * (command / 22) + (place ? 191 : 35)) * unit, 450 + (-280 + 42 + 10 + 20 * (command % 22)) * unit];
}

private void open(Table t)
{
    t.tap(Key.escape);
    t.click(toKeys);
}

private string first(Table t, int command)
{
    const keys = t.fight.display.bindings;
    return keys.label(keys.at(command, 0));
}

unittest // Escape first clears the target, then opens the menu, then closes it. Only the menu's own option leaves.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.tap(Key.escape);
    assert(!t.fight.screen.hasTarget);
    bool leaves()
    {
        InputEvent event = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: leave[0], y: leave[1]};
        assert(t.fight.handle(event));
        event.kind = InputEvent.Kind.buttonUp;
        const stays = t.fight.handle(event);
        t.run(1);
        return !stays;
    }
    assert(!leaves);
    t.tap(Key.escape);
    t.tap(Key.escape);
    assert(!leaves);
    t.tap(Key.escape);
    assert(leaves);
}

unittest // An ability gets a new key. While the field waits nothing is cast, and afterwards the old key does nothing.
{
    foreach (delayed; [false, true])
    {
        auto t = new Table(delayed);
        string kept;
        t.fight.display.menu.store = (text) { kept = text; };
        t.open();
        t.tap(Key.tab);
        assert(!t.fight.screen.hasTarget);          // the screen has the keyboard
        t.click(field(firstSlot, 0));
        t.tap(Key.g);
        t.click(okay);
        assert(kept == "slot1 = g\n" && t.first(firstSlot) == "G");
        t.tap(Key.tab);
        t.run(3);
        assert(t.fight.screen.hasTarget && t.growths == 4);
        t.tap(Key.digit1);
        t.run(20);
        assert(t.growths == 4);
        t.tap(Key.g);
        t.run(20);
        assert(t.growths < 4);
    }
}

unittest // Somebody loses the key. Cancel and Escape bring everything back, and a reset only counts with Okay.
{
    auto t = new Table(false);
    int kept;
    t.fight.display.menu.store = (text) { kept++; };
    foreach (byKey; [false, true])
    {
        t.open();
        t.click(field(firstSlot, 0));
        t.tap(Key.f);
        assert(t.first(firstSlot) == "F" && t.first(dash) == "");
        if (byKey)
            t.tap(Key.escape);
        else
            t.click(cancel);
        assert(t.first(firstSlot) == "1" && t.first(dash) == "F" && !kept);
    }
    t.open();
    t.click(unbind);                                // nothing is chosen
    t.click(field(dash, 0));
    t.click(unbind);
    assert(t.first(dash) == "" && t.first(firstSlot) == "1");
    t.click(okay);
    t.open();
    t.click(reset);
    assert(t.first(dash) == "F" && kept == 1);
    t.tap(Key.escape);
    assert(t.first(dash) == "");
}

unittest // Escape stops the waiting and leaves the screen open. The same field again does so too. The first two mouse buttons are no keys.
{
    auto t = new Table(false);
    t.open();
    t.click(field(dash, 0));
    t.tap(Key.escape);
    t.tap(Key.g);
    assert(t.first(dash) == "F");
    t.click(field(dash, 0));
    t.click(field(dash, 0));
    t.tap(Key.g);
    assert(t.first(dash) == "F");
    t.click(field(dash, 0));
    t.click([800, 450 - 260 * unit], MouseButton.right);        // the panel itself
    assert(t.first(dash) == "F");
    t.pair.key(0, Key.leftShift);
    t.click(field(firstSlot, 1), MouseButton.back);             // on another field it is still a key
    t.pair.key(0, Key.leftShift, false);
    assert(t.first(dash) == "Shift-Mouse 4");
    t.click(okay);
    t.tap(Key.tab);
    t.run(3);
    t.pair.key(0, Key.w);
    const x = t.fight.feet(me).x;
    t.pair.key(0, Key.leftShift);
    t.click([800, 60], MouseButton.back);
    t.run(15);
    assert(t.fight.feet(me).x > x + 6);                         // a Dash of 8 yards, and not 7 yards a second
}

unittest // Who runs into the screen stops on release, also when the key has gone to another command.
{
    auto t = new Table(false, 30);
    t.open();
    t.click(okay);
    t.pair.key(0, Key.w);
    t.open();
    t.click(field(dash, 0));
    t.tap(Key.w);
    assert(t.first(forward) == "Up");
    t.run(2);
    const x = t.fight.feet(me).x;
    t.run(20);
    assert(t.fight.feet(me).x == x);
}
