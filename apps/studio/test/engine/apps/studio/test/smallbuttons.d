/// The small buttons in the lower right corner, through real windows: they do what the rows of the menu do, in the village, in one's own world and in a match.
module engine.apps.studio.test.smallbuttons;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.buildscreen : builderOn;
import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.errands : everyBody;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Hud, Spot;
import engine.core.input : InputEvent, Key;
import engine.core.math : Mat4;
import engine.scene.frame : Frame;
import std.conv : text;
import std.math : abs;

private enum string[] always = ["character", "bags", "spellbook", "talents", "people", "shows"];

/// Column from the left and row from below, 28 units each and 3 between them, 10 from both edges: the middle of the first is 10 + 90 - 14 from the right edge.
private float[2] cell(int column, int row)
{
    return [1600 - (86 - 31 * column) * unit, 900 - (24 + 31 * row) * unit];
}

private Hud display(Table t) { return t.fight.display; }

private bool there(Table t, string name) { return t.display.middleOf(name)[0] >= 0; }

private float[2] middle(Table t, string name)
{
    const at = t.display.middleOf(name);
    assert(at[0] >= 0, name);
    return at;
}

private void pointAt(Table t, float[2] at)
{
    InputEvent event = {kind: InputEvent.Kind.pointer, x: at[0], y: at[1]};
    t.fight.handle(event);
    t.run(2);
}

/// Without moving away again: the name and the key of what is pointed at.
private string tip(Table t, string name)
{
    pointAt(t, middle(t, name));
    return t.display.windows.small.tip.title;
}

unittest // In the village: six and the red door. Each opens its window, looks pressed meanwhile, and closes it again. The names are those of the menu, with the key where there is one
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.run(40);
    foreach (i, name; always)
    {
        const at = middle(t, name), where = cell(i % 3, i < 3 ? 1 : 0);
        assert(abs(at[0] - where[0]) < 1.1f && abs(at[1] - where[1]) < 1.1f, text(name, at, where));
        assert(!t.display.windows.small.looksPressed(name));
        t.click(at);
        t.run(1);
        assert(t.display.windows.small.looksPressed(name) && t.display.closeWindows(), name);   // it was open, and is closed here
        t.run(1);
        assert(!t.display.windows.small.looksPressed(name), name);
        t.click(at);
        t.run(1);
        t.click(at);
        t.run(1);
        assert(!t.display.windows.small.looksPressed(name) && !t.display.closeWindows(), name);
    }
    assert(tip(t, "spellbook") == text("Spellbook (", t.display.bindings.labelOf(spellbookKey), ")"), tip(t, "spellbook"));
    assert(tip(t, "shows") == "What I show" && tip(t, "door") == "Go to your own world" && !there(t, "build"));
    const door = middle(t, "door"), right = cell(2, 2);
    assert(abs(door[0] - right[0]) < 1.1f && abs(door[1] - right[1]) < 1.1f);
}

private enum spellbookKey = imported!"engine.client.input.bindings".Doing.spellbook;

unittest // The red door leads to one's own world and back. There the hammer stands beside it, and it opens the tool
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto one = t.pair.connections[0];
    t.run(40);
    t.click(middle(t, "door"));
    t.run(90);
    assert(one.worlds.isThere && one.worlds.site.owns && tip(t, "door") == "Go to the village" && !there(t, "build"));
    t.fight.play.comesTo(builderOn(t.display, one.worlds.site));        // as main.d does
    t.run(2);
    assert(tip(t, "build") == "Build" && middle(t, "door")[0] > middle(t, "build")[0]);
    t.click(middle(t, "build"));
    assert(t.fight.play.presentation.builder.isOpen);
    t.fight.play.presentation.builder.close();
    t.run(2);
    t.click(middle(t, "door"));
    t.run(90);
    assert(!one.worlds.isThere && tip(t, "door") == "Go to your own world" && !there(t, "build"));
}

unittest // In a match there is no door and no hammer. In a fight a click there is for the world, and one that began before it does nothing. After it they are whole again
{
    auto t = new Table(false);
    t.run(20);
    foreach (name; always)
        assert(there(t, name));
    assert(!there(t, "door") && !there(t, "build"));
    const at = middle(t, "spellbook");
    assert(t.display.spotAt(at[0], at[1]).kind == Spot.Kind.small);
    t.mouse(true, at);
    t.tap(Key.tab);
    t.tap(Key.digit1);
    foreach (_; 0 .. 300)
    {
        t.run(1);
        if (t.fight.screen.fights)
            break;
    }
    t.run(2);
    assert(t.fight.screen.fights && t.display.spotAt(at[0], at[1]).kind == Spot.Kind.none);
    t.mouse(false, at);
    t.run(1);
    assert(!t.display.closeWindows());
    pointAt(t, at);
    assert(!t.display.windows.small.tip.title.length);
}

unittest // Beside the frame of an opponent stand up to three icons in a row, from 426 + 142 + 8 = 576 to 657 units right of the middle and 47 to 125 up. A unit is 0.9 of a point of a screen 768 high, so half of 1600 by 900 is 758.5 of them, and the group, 100 from the edge, begins at 658.5 and stays. Half of 1600 by 1000 is 682.7: it begins at 582.7 and makes way
{
    auto t = new Table(false);
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1600, 900], [3440, 1440], [1600, 1000]])
    {
        t.display.resize(size[0], size[1], testFonts(looks));
        t.fight.play.targeting.target = imported!"engine.game.unit".UnitId.init;
        t.run(30);
        const at = middle(t, "bags");
        assert(t.fight.screen.fights || t.display.spotAt(at[0], at[1]).kind == Spot.Kind.small);
        t.tap(Key.tab);
        t.run(30);
        assert(t.fight.screen.hasTarget && there(t, "bags") == (size[1] != 1000));
        assert((t.display.spotAt(at[0], at[1]).kind == Spot.Kind.small) == (size[1] != 1000 && !t.fight.screen.fights));
    }
}

unittest // At all three sizes they are clear of the target's frame, which ends 426 + 142 units right of the middle, and of the second bar, which ends 274 below it
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1280, 720], [1600, 900], [3440, 1440]])
    {
        t.display.resize(size[0], size[1], testFonts(looks));
        t.run(3);
        const one = size[1] / 900f * unit, first = middle(t, "character"), top = middle(t, "door");
        assert(first[0] - 14 * one > size[0] / 2f + 568 * one && top[1] - 14 * one > size[1] / 2f + 274 * one, text(size, first, top));
        assert(middle(t, "shows")[0] + 14 * one < size[0] && middle(t, "shows")[1] + 14 * one < size[1]);
    }
}

unittest // They are moved like the other parts
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.run(3);
    const before = middle(t, "bags");
    t.display.loadPlaces("smallButtons = -110, 40\n");     // from -10 and 10: 100 to the left and 30 up
    t.run(3);
    const now = middle(t, "bags");
    assert(abs(before[0] - now[0] - 100 * unit) < 1.1f && abs(before[1] - now[1] - 30 * unit) < 1.1f, text(before, now));
}
