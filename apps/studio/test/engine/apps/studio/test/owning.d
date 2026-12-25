/// The bags, the character and the sets, through the same windows as two players who own the test pieces.
module engine.apps.studio.test.owning;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.portrait : portrait;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.talking : everyBody;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Spot;
import engine.client.view.fighter : Side;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4, Vec4;
import engine.game.defs : ClassId;
import engine.protocol.items : Box;
import engine.scene.frame : AssetId, Frame;
import engine.scene.flat : DrawList;
import engine.uimodel.goods : GoodsView, ThingView;
import std.algorithm : count, countUntil;

package final class Closet
{
    Pair pair;
    Fight fight;
    float[2] pointer = [800, 60];
    DrawList drawn;

    this(Side[] sides = null)
    {
        const content = Content.named("../..", "free");
        auto rows = content.load!LookTables;
        pair = new Pair(false, ClassId(3), ClassId(4), 10, "free", sides ? sides : everyBody(content, rows), yard: Yard.lived, owns: true);
        fight = pair.windows[0];
        fight.display.resize(1600, 900, testFonts(rows));
        run(5);
    }

    void run(int steps)
    {
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            Frame frame;
            fight.show(frame, null, 16f / 9);
            drawn = fight.over(Mat4.init);
        }
    }

    void tap(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
        run(2);
    }

    /// Letters come beside the keys.
    void type(string line)
    {
        foreach (dchar letter; line)
        {
            InputEvent event = {kind: InputEvent.Kind.text, letter: letter};
            fight.handle(event);
        }
        run(1);
    }

    void point(float[2] at)
    {
        pointer = at;
        InputEvent event = {kind: InputEvent.Kind.pointer, x: at[0], y: at[1]};
        fight.handle(event);
        run(1);
    }

    void press(bool down, MouseButton button = MouseButton.left)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp, button: button, x: pointer[0], y: pointer[1]};
        assert(fight.handle(event));
    }

    void click(float[2] at, MouseButton button = MouseButton.left)
    {
        point(at);
        press(true, button);
        press(false, button);
        run(10);
    }

    void drag(float[2] from, float[2] to)
    {
        point(from);
        press(true);
        point([from[0] + 20, from[1]]);
        point(to);
        press(false);
        run(10);
    }

    /// The middle of what has this number there, found as the mouse finds it.
    float[2] spot(Spot.Kind kind, size_t number)
    {
        for (float y = 3; y < 900; y += 6)
            for (float x = 3; x < 1600; x += 6)
                if (fight.display.spotAt(x, y) == Spot(kind, number))
                    return [x + 8, y + 8];
        assert(false, "it is not there");
    }

    GoodsView view()
    {
        return fight.screen.goods;
    }

    size_t cellOf(string title)
    {
        const all = view.things, i = all.countUntil!(one => one.title == title);
        assert(i >= 0, title);
        const cells = fight.display.windows.goods.bags.cells;
        return cells.countUntil!(cell => cell.box == all[i].box && cell.slot == all[i].slot);
    }

    const(ThingView)* worn(ubyte slot)
    {
        static GoodsView kept;
        kept = view;
        return kept.at(Box.worn, slot);
    }
}

unittest // B and C open them, and Escape closes both. The first things lie in the backpack: 14 piles in 16 places
{
    auto t = new Closet;
    assert(t.view.told && t.view.things.length == 14 && !t.fight.display.windows.goods.isOpen);
    t.tap(Key.b);
    t.tap(Key.c);
    auto goods = &t.fight.display.windows.goods;
    assert(goods.bags.isOpen && goods.character.isOpen && goods.bags.cells.length == 16 + 4);
    t.tap(Key.escape);
    assert(!goods.isOpen);
}

unittest // The menu makes way for whatever opens, and opens the bags and the character itself
{
    auto t = new Closet;
    auto display = t.fight.display;
    // 11 rows of 34 and 52 more are 426 high. The first row is Character, 42 below the upper edge, the second Bags; both are 26 high
    float[2] row(size_t number) { return [800, 450 + (42 + 34 * number + 13 - 426 / 2f) * unit]; }
    bool menuAt(float[2] at) { return display.spotAt(at[0], at[1]).kind == Spot.Kind.option; }
    foreach (number, key; [Key.c, Key.b])
    {
        bool isOpen() { return number ? display.windows.goods.bags.isOpen : display.windows.goods.character.isOpen; }
        display.openMenu();
        t.run(2);
        assert(menuAt(row(5)) && !isOpen);
        t.tap(key);
        assert(isOpen && !menuAt(row(5)));
        t.tap(Key.escape);
        display.openMenu();
        t.run(2);
        assert(!isOpen && menuAt(row(5)));
        t.click(row(number));
        assert(isOpen && !menuAt(row(5)));
        t.tap(Key.escape);
    }
}

unittest // A right click puts on and takes off, a drag moves, and a bag that is hung up gives 8 more places. Fresh oil fills the pile that has room: 20 and 5
{
    auto t = new Closet;
    t.tap(Key.b);
    t.tap(Key.c);
    t.click(t.spot(Spot.Kind.bags, t.cellOf("Test coat")), MouseButton.right);
    assert(t.worn(2) && t.worn(2).title == "Test coat" && t.view.wardrobe.length == 10);
    t.click(t.spot(Spot.Kind.character, 2), MouseButton.right);
    assert(!t.worn(2));
    t.drag(t.spot(Spot.Kind.bags, t.cellOf("Test cloak")), t.spot(Spot.Kind.character, 7));
    assert(t.worn(7) && t.worn(7).title == "Test cloak");
    t.drag(t.spot(Spot.Kind.bags, t.cellOf("Test sash")), t.spot(Spot.Kind.character, 0));     // not on the head
    assert(!t.worn(0) && !t.view.things[0].waits);
    t.drag(t.spot(Spot.Kind.bags, t.cellOf("Test bag")), t.spot(Spot.Kind.bags, 16));
    assert(t.view.rooms == [8, 0, 0, 0] && t.fight.display.windows.goods.bags.cells.length == 16 + 8 + 4);
    t.click(t.spot(Spot.Kind.bags, 10_000));
    assert(t.view.at(Box.backpack, 0) !is null);
}

unittest // Over a thing its tooltip has the frame and the seal of its quality, and beside a grid nothing of it is drawn
{
    auto t = new Closet;
    t.tap(Key.b);
    bool has(string picture)
    {
        size_t large;
        foreach (ref quad; t.drawn.quads)
            large += quad.picture == AssetId.of(picture) && quad.place.z - quad.place.x > 20;
        return large > 0;
    }
    t.point([800, 300]);
    assert(!has("ink-seal-living.rgba"));
    t.point(t.spot(Spot.Kind.bags, t.cellOf("Test coat")));
    assert(has("ink-seal-living.rgba"));
    size_t lit;
    foreach (ref quad; t.drawn.quads)
        lit += quad.fades;
    assert(lit == "Breathing...".length);           // only that line has the light, one piece for each letter that is there anyway
}

unittest // The wardrobe lets the hood look like the hat, and a set brings both back. Its name is typed, and no key of it does anything else. To choose it, to wear it
// and to name it anew are three things, and it only goes after a second question
{
    auto t = new Closet;
    t.tap(Key.b);
    t.tap(Key.c);
    t.click(t.spot(Spot.Kind.bags, t.cellOf("Test hood")), MouseButton.right);
    t.click(t.spot(Spot.Kind.character, 10_000));                       // the wardrobe
    t.click(t.spot(Spot.Kind.character, 0));                            // of the head
    t.click(t.spot(Spot.Kind.character, 11_001));                       // the hat is the second look for it
    assert(t.worn(0).shownAs == "Test hat");
    t.click(t.spot(Spot.Kind.character, 10_001));                       // the sets
    t.click(t.spot(Spot.Kind.character, 12_100));
    t.type("Bc");
    t.tap(Key.b);                                                       // the letter's key
    assert(t.fight.display.windows.goods.bags.isOpen);
    t.click(t.spot(Spot.Kind.character, 12_101));
    assert(t.view.sets.length == 1 && t.view.sets[0].name == "Bc" && t.view.sets[0].isWorn);
    t.click(t.spot(Spot.Kind.character, 0), MouseButton.right);
    assert(!t.worn(0) && !t.view.sets[0].isWorn && t.view.sets[0].isWhole);
    t.run(40);
    t.click(t.spot(Spot.Kind.character, 12_000));
    assert(!t.worn(0));
    t.click(t.spot(Spot.Kind.character, 12_105));
    t.type("d");
    t.click(t.spot(Spot.Kind.character, 12_101));
    assert(t.view.sets[0].name == "Bcd" && t.view.sets[0].isWhole && !t.view.sets[0].isWorn);
    t.run(40);
    t.click(t.spot(Spot.Kind.character, 12_103));
    assert(t.worn(0).shownAs == "Test hat" && t.view.sets[0].isWorn);
    foreach (_; 0 .. 2)                                                 // Delete, and at the same place Keep it
        t.click(t.spot(Spot.Kind.character, 12_102));
    assert(t.view.sets.length == 1);
    t.click(t.spot(Spot.Kind.character, 12_102));
    t.click(t.spot(Spot.Kind.character, 12_101));
    assert(!t.view.sets.length);
}

unittest // The other player sees the coat go on and off while both stand there. Only the owner sees what is tried on
{
    auto t = new Closet;
    t.tap(Key.b);
    t.tap(Key.c);
    size_t coats(size_t window)
    {
        Frame frame;
        t.pair.windows[window].show(frame, null, 16f / 9);
        return frame.instances.count!(one => one.model == AssetId.of("test_coat.mesh"));
    }
    size_t shownAlone()
    {
        Frame frame;
        uint width, height;
        assert(t.fight.portrait(frame, width, height) && width > 100 && height > width);
        return frame.instances.count!(one => one.model == AssetId.of("test_coat.mesh"));
    }
    t.point(t.spot(Spot.Kind.bags, t.cellOf("Test coat")));
    assert(coats(0) == 0 && coats(1) == 0 && shownAlone == 1);
    t.press(true, MouseButton.right);
    t.press(false, MouseButton.right);
    t.point([800, 60]);
    t.run(15);
    assert(coats(0) == 1 && coats(1) == 1 && shownAlone == 1);
    t.click(t.spot(Spot.Kind.character, 2), MouseButton.right);
    t.point([800, 60]);
    t.run(5);
    assert(coats(0) == 0 && coats(1) == 0 && shownAlone == 0);
}

unittest // The window loses the focus while something hangs on the pointer. The next press puts it down, and nothing else moves with it: not another thing, and not the first ability
{
    auto t = new Closet;
    t.tap(Key.b);
    t.tap(Key.p);
    InputEvent lost = {kind: InputEvent.Kind.focusLost};
    const bar = t.fight.bar;
    const coat = t.view.things[t.view.things.countUntil!(one => one.title == "Test coat")];
    auto goods = &t.fight.display.windows.goods;
    foreach (what; [t.spot(Spot.Kind.bags, t.cellOf("Test hood")), t.spot(Spot.Kind.entry, 0)])
    {
        t.point(what);
        t.press(true);
        t.point([what[0] + 20, what[1]]);
        assert(goods.lifted || t.fight.display.carried.what);
        t.fight.handle(lost);
        t.drag(t.spot(Spot.Kind.bags, t.cellOf("Test coat")), [800, 60]);
        assert(!goods.lifted && !t.fight.display.carried.what && t.fight.bar == bar);
        assert(t.view.things[t.view.things.countUntil!(one => one.title == "Test coat")] == coat);
    }
}

unittest // The windows stand side by side, and the one that has been open longest makes room
{
    auto t = new Closet;
    float[2] reach(Spot.Kind kind)
    {
        float[2] all = [float.infinity, -float.infinity];
        for (float y = 2; y < 900; y += 8)
            for (float x = 2; x < 1600; x += 8)
                if (t.fight.display.spotAt(x, y).kind == kind)
                    all = [x < all[0] ? x : all[0], x > all[1] ? x : all[1]];
        return all;
    }
    foreach (key; [Key.p, Key.c, Key.b])
        t.tap(key);
    auto display = t.fight.display;
    assert(display.book.isOpen && display.windows.goods.character.isOpen && display.windows.goods.bags.isOpen);
    assert(reach(Spot.Kind.entry)[1] < reach(Spot.Kind.character)[0] && reach(Spot.Kind.character)[1] < reach(Spot.Kind.bags)[0]);
    t.click(t.spot(Spot.Kind.character, 10_001));                       // the panel beside it needs the room of the book
    assert(!display.book.isOpen && display.windows.goods.character.isOpen && display.windows.goods.bags.isOpen);
    assert(reach(Spot.Kind.character)[1] < reach(Spot.Kind.bags)[0]);
}

unittest // The menu lies over the windows that are open when it comes, with its own ink. Without it there is nothing in its layer
{
    auto t = new Closet;
    t.tap(Key.b);
    t.tap(Key.n);
    assert(t.drawn.topQuads < t.drawn.quads.length && t.drawn.topTriangles < t.drawn.triangles.length);
    assert(t.drawn.menuQuads == t.drawn.quads.length && t.drawn.menuTriangles == t.drawn.triangles.length);
    t.fight.display.openMenu();
    t.run(2);
    assert(t.fight.display.talents.isOpen && t.drawn.topTriangles < t.drawn.menuTriangles && t.drawn.menuTriangles < t.drawn.triangles.length);
    assert(t.drawn.topQuads < t.drawn.menuQuads && t.drawn.menuQuads < t.drawn.quads.length);
}

unittest // The longest name of a set, sixteen wide letters, has room in its row and where it is written. What nobody knows is grey and can be seen
{
    import engine.client.goods : Goods;
    import engine.ui.ui : Ui;
    import std.algorithm : canFind;

    const rows = Content.named("../..", "free").load!LookTables;
    auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
    ui.resize(1600, 900, testFonts(rows));
    enum longest = "WWWWWWWWWWWWWWWW";
    const row = ui.create("setRow"), title = ui.part(row, "title"), text = ui.part(ui.create("field"), "text");
    assert(ui.fontOf(title).widthOf(longest) <= (ui[row].size.x - ui[title].offset.x - 2) * ui.unit);
    assert(ui.fontOf(text).widthOf(longest) <= ui[text].size.x * ui.unit && ui[text].size.x + 10 <= ui[ui.part(ui.create("sets"), "name")].size.x);

    auto goods = Goods(ui);
    goods.toggleBags(ui);
    ThingView thing = {id: 5, item: 60_000, box: Box.backpack, count: 3, known: false};
    GoodsView view = {told: true, things: [thing]};
    Vec4[3] colours;
    goods.show(ui, view, [float.nan, float.nan], 0, colours);
    assert(ui.draw.quads.canFind!(quad => quad.picture == AssetId.of("ink-unknown.rgba") && quad.colour.w == 1));
}
