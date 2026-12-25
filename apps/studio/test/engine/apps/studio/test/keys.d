/// The menu and the key screen, through the same windows as two players.
module engine.apps.studio.test.keys;

import engine.apps.studio.test.clicks : Table, unit;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.unit : UnitId;

private enum me = UnitId(1);

// Both panels lie around the middle of 1600 by 900 pixels. The menu is 426 units high, with eleven options of 26, 34 apart, from 42 below its top. These are the eighth, the tenth and the last.
package enum float[2] toKeys = [800, 450 + 80 * unit], secondBar = [800, 450 + 148 * unit], leave = [800, 450 + 182 * unit];
// The key screen is 1266 by 620, with its buttons of 125 by 24 at 14 from the bottom.
private enum float low = 450 + 284 * unit;
private enum float[2] reset = [800 - 556.5f * unit, low], unbind = [800 - 421.5f * unit, low], okay = [800 + 421.5f * unit, low],
    cancel = [800 + 556.5f * unit, low];

// The order of commands.txt.
private enum { forward = 0, firstSlot = 7, thirdRow = 31, dash = 55 }

/// Three columns, 418 apart, of 25 rows of 20 from 42 below the top. Of each the last 110 units are the second key, and the 110 before a gap of 6 the first.
private float[2] field(int command, int place)
{
    return [800 + (-418 + 418 * (command / 25) + (place ? 146 : 30)) * unit, 450 + (-310 + 42 + 10 + 20 * (command % 25)) * unit];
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

unittest // Online there is "Logout" too, where "Exit Game" stands otherwise. The menu is 34 higher and its middle stays, so that both are 17 up.
{
    auto t = new Table(false);
    t.tap(Key.escape);
    t.run(1);
    t.fight.display.menu.mayLogOut = true;
    t.run(1);
    InputEvent event = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: leave[0], y: leave[1] - 17 * unit};
    t.fight.handle(event);
    event.kind = InputEvent.Kind.buttonUp;
    assert(!t.fight.handle(event) && t.fight.display.menu.logsOut && !t.fight.display.menu.leaves);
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
        t.tap(Key.h);
        t.click(okay);
        assert(kept == "slot1 = h\n" && t.first(firstSlot) == "H");
        t.tap(Key.tab);
        t.run(3);
        assert(t.fight.screen.hasTarget && t.growths == 4);
        t.tap(Key.digit1);
        t.run(20);
        assert(t.growths == 4);
        t.tap(Key.h);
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
    t.click([800, 450 - 290 * unit], MouseButton.right);        // the panel itself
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

unittest // The second action bar: off at the start, and the menu stays open while it comes and goes. It has no keys until the player sets one.
{
    import engine.client.hud : Spot;
    import std.array : replicate;

    // 88 by 548 around the middle, 6 from the right edge. The third row is the outer one, from the top down.
    const float[2] first = [1600 - (6 + 21) * unit, 450 - (274 - 21) * unit], fourth = [first[0] - 46 * unit, first[1]];
    foreach (delayed; [false, true])
    {
        auto t = new Table(delayed, 10, "living_weapon_caster = " ~ "-, ".replicate(24) ~ "living_weapon_shard");
        bool[] kept;
        t.fight.display.menu.keepSecondBar = (on) { kept ~= on; };
        Spot at(float[2] place) => t.fight.display.spotAt(place[0], place[1]);
        t.tap(Key.tab);
        t.run(3);
        assert(at(first).kind == Spot.Kind.none && t.fight.screen.hasTarget && t.growths == 4);
        t.tap(Key.escape);
        t.tap(Key.escape);
        foreach (on; [true, false, true])
        {
            t.click(secondBar);
            t.run(1);
            assert(kept[$ - 1] == on && at(first).kind == (on ? Spot.Kind.button : Spot.Kind.none));
        }
        assert(at(first).slot == 24 && at(fourth).slot == 36);
        assert(at([first[0], first[1] + 11 * 46 * unit]).slot == 35);
        t.tap(Key.escape);

        t.open();
        assert(t.first(thirdRow) == "");
        t.click(field(thirdRow, 0));
        t.tap(Key.h);
        t.click(okay);
        t.tap(Key.tab);
        t.run(3);
        t.tap(Key.h);
        t.run(20);
        assert(t.growths < 4);
    }
}
