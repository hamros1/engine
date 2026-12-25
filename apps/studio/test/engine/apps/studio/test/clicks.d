/// Clicks on the interface and the focus, through the same windows as two players.
module engine.apps.studio.test.clicks;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Spot;
import engine.client.view.fighter : Side;
import engine.client.input.bindings : Chord, Doing, Modifier;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4;
import engine.game.defs : ClassId;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame;
import std.algorithm : countUntil;

private enum melee = ClassId(3), caster = ClassId(4);
private enum me = UnitId(1);

// 1600 by 900 pixels, 900 / 768 * 0.9 pixels a unit.
package enum float unit = 1.0546875f;
/// The button for yes or no of what somebody asks: a strip that begins 78 below the top and is 68.64 high, its buttons 21 high, 14 over its lower edge, 52 to each side.
package float[2] says(bool yes)
{
    return [800 + (yes ? -52 : 52) * unit, (78 + 68.64f - 14 - 10.5f) * unit];
}

/// A place on the sheet at a gate, which is 420 by 271, its middle 432 left of that of the screen and 40 over it.
package float[2] onPaper(float x, float y)
{
    return [800 + (-432 + (x - 0.5f) * 420) * unit, 450 + (-40 + (y - 0.5f) * 271) * unit];
}

private enum float[2] sky = [800, 60];
// The middle of the frames, 284 by 86: 14 over the lower edge and 426 to each side, and the focus at 330, 60 from the upper left corner, all times 0.75.
private enum float[2] ownFrame = [800 - 426 * unit, 900 - 57 * unit], targetFrame = [800 + 426 * unit, 900 - 57 * unit],
    focusFrame = [472 * 0.75f * unit, 103 * 0.75f * unit];

package float[2] slot(int i)
{
    return [800 + (46 * i + 21 - 274) * unit, 900 - 39 * unit];
}

/// The first window has a caster, the other one a melee. Or turned round.
package final class Table
{
    Pair pair;
    Fight fight;

    this(bool delayed, float apart = 10, string ownBars = "", string ownMacros = "", bool turned = false, bool countdown = false, bool rounds = false, ClassId mine = caster,
        Yard yard = Yard.none, Side[] sides = null)
    {
        pair = new Pair(delayed, turned ? melee : mine, turned ? caster : melee, apart, "free", sides, ownBars: ownBars, ownMacros: ownMacros, countdown: countdown, rounds: rounds, yard: yard);
        sit();
    }

    private void sit()
    {
        fight = pair.windows[0];
        const rows = Content.named("../..", "free").load!LookTables;
        fight.display.resize(1600, 900, testFonts(rows));
        run(1);
    }

    /// The first player comes back in a new window.
    void reconnect()
    {
        pair.reconnect(0);
        sit();
    }

    /// Each picture gives the interface its places.
    void run(int steps)
    {
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            Frame frame;
            fight.show(frame, null, 16f / 9);
            fight.over(Mat4.init);
        }
    }

    void mouse(bool down, float[2] at, MouseButton button = MouseButton.left)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp, button: button, x: at[0], y: at[1]};
        assert(fight.handle(event));
    }

    void click(float[2] at, MouseButton button = MouseButton.left)
    {
        mouse(true, at, button);
        assert(!fight.wantsMouse);
        mouse(false, at, button);
        run(1);
    }

    void tap(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
        run(1);
    }

    /// The focus has no key at the start: this player chose Shift and F.
    void focus()
    {
        auto keys = fight.display.bindings;
        keys.bind(keys.commands.countUntil!(row => row.does == Doing.focus), 0, Chord(Key.f, MouseButton.none, Modifier.shift));
        pair.key(0, Key.leftShift);
        tap(Key.f);
        pair.key(0, Key.leftShift, false);
    }

    int growths()
    {
        return fight.screen.player.power;
    }
}

unittest // A click on a button uses it, with either mouse button. The target stays and the camera does not take the mouse.
{
    foreach (delayed; [false, true])
        foreach (button; [MouseButton.left, MouseButton.right])
        {
            auto t = new Table(delayed);
            t.tap(Key.tab);
            const health = t.fight.screen.target.health, before = t.growths;
            t.click(slot(0), button);
            t.run(60);
            assert(t.fight.screen.hasTarget && t.fight.screen.target.health < health);
            assert(t.growths < before);
        }
}

unittest // Only where it began counts, and only together with where it ended.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    foreach (end; [sky, slot(3), ownFrame])
    {
        t.mouse(true, slot(0));
        assert(!t.fight.wantsMouse);
        t.run(3);
        t.mouse(false, end);
        t.run(3);
        assert(t.fight.screen.target.hostile && t.growths == 4);
    }
    // Pressed in the world and released over a button: a click into the sky.
    t.mouse(true, sky);
    assert(t.fight.wantsMouse);
    t.mouse(false, slot(0));
    t.run(3);
    assert(!t.fight.screen.hasTarget && t.growths == 4 && !t.fight.wantsMouse);
}

unittest // While one button looks around, the other one runs, also over an ability.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.mouse(true, sky, MouseButton.right);
    t.mouse(true, slot(0));
    const x = t.fight.feet(me).x;
    t.run(10);
    t.mouse(false, slot(0));
    t.mouse(false, sky, MouseButton.right);
    t.run(3);
    assert(t.fight.feet(me).x > x + 0.5f && t.growths == 4);
}

unittest // The window loses the keyboard in the middle of a click: nothing happens, and the next click works.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.mouse(true, slot(0));
    t.fight.handle(InputEvent(InputEvent.Kind.focusLost));
    t.mouse(false, slot(0));
    t.run(3);
    assert(t.growths == 4);
    t.click(slot(0));
    t.run(3);
    assert(t.growths < 4);
}

unittest // A frame selects whom it shows. An empty place and a frame that is not there belong to the world.
{
    auto t = new Table(false);
    t.click(ownFrame);
    assert(t.fight.screen.target.there && !t.fight.screen.target.hostile);
    t.click(targetFrame);
    assert(t.fight.screen.target.there && !t.fight.screen.target.hostile);
    t.mouse(true, focusFrame);
    assert(t.fight.wantsMouse);
    t.mouse(false, focusFrame);
    t.run(1);
    assert(!t.fight.screen.hasTarget);
    t.tap(Key.tab);
    t.focus();
    t.click(ownFrame);
    assert(!t.fight.screen.target.hostile && t.fight.screen.focus.hostile && t.fight.screen.focus.name == "Second");
    t.click(focusFrame, MouseButton.right);
    assert(!t.fight.screen.target.hostile);
    t.click(focusFrame);
    assert(t.fight.screen.target.hostile);
}

unittest // A window that the interface does not know keeps the click from the world and does nothing. The covers for moving are such, once nobody moves.
{
    foreach (button; [MouseButton.left, MouseButton.right])
    {
        auto t = new Table(false);
        t.tap(Key.tab);
        t.focus();
        t.tap(Key.escape);
        t.tap(Key.escape);
        t.click([800, 450 + 114 * unit]);                       // the ninth of eleven options
        t.run(1);
        t.fight.display.places.isOpen = false;
        assert(t.fight.display.spotAt(slot(0)[0], slot(0)[1]) == Spot(Spot.Kind.unknown));
        t.click(slot(0), button);
        t.run(20);
        assert(t.fight.screen.focus.hostile && !t.fight.screen.hasTarget && t.growths == 4);
    }
}

unittest // Ctrl means nothing by itself, by key or click: the ability goes to the target, never to the focus.
{
    foreach (byKey; [false, true])
    {
        auto t = new Table(false);
        void use()
        {
            t.pair.key(0, Key.leftControl);
            if (byKey)
                t.tap(Key.digit1);
            else
                t.click(slot(0));
            t.pair.key(0, Key.leftControl, false);
            t.run(90);
        }
        t.tap(Key.tab);
        const health = t.fight.screen.target.health;
        t.focus();
        t.tap(Key.escape);
        use();
        assert(t.fight.screen.focus.health == health);          // nobody is selected
        t.tap(Key.tab);
        use();
        assert(t.fight.screen.target.health < health);
        // Setting the focus without a target clears it, as in WoW.
        t.tap(Key.escape);
        t.focus();
        assert(!t.fight.screen.focus.there);
    }
}

unittest // The focus shows casts while somebody else is selected. Shift and F is no Dash.
{
    auto t = new Table(false, 2);
    t.tap(Key.tab);
    t.pair.key(0, Key.s);
    const x = t.fight.feet(me).x;
    t.focus();
    t.run(20);
    t.pair.key(0, Key.s, false);
    assert(x - t.fight.feet(me).x < 4);      // backwards at 5.5 yards a second, and a Dash is 8 yards
    t.click(ownFrame);
    t.pair.key(1, Key.tab);
    t.pair.key(1, Key.digit3);      // Impale
    t.run(20);
    assert(t.fight.screen.focus.cast_.active && !t.fight.screen.target.cast_.active);
}
