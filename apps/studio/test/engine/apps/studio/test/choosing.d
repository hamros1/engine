/// The one window where one chooses what one is, and the strip that reminds one of it: the same clicks as a player, through the real server.
module engine.apps.studio.test.choosing;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.spiritsheet : at, leaf, takeIt, vow;
import engine.apps.studio.test.talentsonline : choice, reminder;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Hud, Spot;
import engine.core.input : Key;
import engine.core.math : Vec2;
import engine.game.combat : enterCombat;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.spirits : CardKind;
import std.algorithm : any, canFind, filter, max;
import std.array : array;
import std.conv : text;

private enum float[2] cross = [reminder[0] + 85 * unit, reminder[1]];

private bool reminds(Table t)
{
    return t.fight.display.spotAt(reminder[0], reminder[1]).kind == Spot.Kind.reminder;
}

/// What stands over each row of the talents.
private string[] lines(Table t)
{
    auto hud = t.fight.display;
    auto ui = __traits(getMember, hud, "ui");
    string[] all;
    foreach (head; __traits(getMember, hud.talents, "heads"))
        if (ui[head].shown)
            all ~= ui[ui.part(head, "line")].text.idup;
    return all;
}

unittest // At both sizes every leaf stands over one's own frame with its marks, and over the bar. At 1280 by 720 a unit is 0.9375 pixels, so the 624 units end 384 + 312 - 50 = 646 from the top, and the marks begin at 768 - 94 - 25 = 649
{
    auto t = new Table(false, turned: true, yard: Yard.empty);
    auto hud = t.fight.display;
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1600, 900], [1280, 720]])
    {
        hud.resize(size[0], size[1], testFonts(looks));
        auto ui = __traits(getMember, hud, "ui");
        const roots = [__traits(getMember, hud.talents, "root"), __traits(getMember, hud.windows.natures, "root"), __traits(getMember, hud.windows.spirits, "root")];
        const frames = &__traits(getMember, hud, "frames");
        float top = float.nan;
        foreach (n, root; roots)
        {
            hud.windows.turn(ui, n);
            t.run(2);
            assert(ui[root].shown && roots.filter!(other => ui[other].shown).array.length == 1);
            const place = ui.placeOf(root), one = ui.unit;
            top = n ? top : place.y;
            assert(place.z - place.x == 880 * one && place.x >= 0 && place.y >= 15 * one && place.y == top, text(size, n, place));
            const bars = __traits(getMember, hud, "bars");
            foreach (other; [frames.player.root, bars.first, bars.second])
                assert(place.w <= ui.placeOf(other).y || place.z <= ui.placeOf(other).x, text(size, n, place, ui.placeOf(other)));
            assert(place.w <= ui.placeOf(frames.player.root).y - 25 * one, text(size, n, place));
        }
        hud.windows.turn(ui, size_t.max);
    }
}

unittest // The button to look for a match stays in sight beside the window, and so does the strip of a mission. At 1280 by 720 the screen is 1365.3 wide: from 682.7 + 440 + 9 to 16 before the edge are 217.7
{
    import std.math : abs;
    auto t = new Table(false, turned: true, yard: Yard.empty);
    auto hud = t.fight.display;
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1600, 900], [1280, 720]])
    {
        hud.resize(size[0], size[1], testFonts(looks));
        auto ui = __traits(getMember, hud, "ui");
        const banner = __traits(getMember, __traits(getMember, hud.windows, "seek"), "root"), strip = __traits(getMember, __traits(getMember, hud.windows, "goals"), "root");
        auto world = &t.pair.connections[0].client.world;
        t.run(2);
        assert(ui[banner].shown && ui[banner].size.x == 330 && ui[banner].offset.x == 0);
        foreach (n, root; [__traits(getMember, hud.talents, "root"), __traits(getMember, hud.windows.natures, "root"), __traits(getMember, hud.windows.spirits, "root")])
        {
            hud.windows.turn(ui, n);
            t.run(3);
            const at = ui.placeOf(banner), window = ui.placeOf(root), one = ui.unit;
            assert(at.x >= window.z + 8 * one && at.z <= size[0] - 15 * one, text(size, n, at, window));
            assert(size[0] == 1600 || abs((at.z - at.x) / one - 217.7f) < 0.1f, text((at.z - at.x) / one));
            assert(hud.spotAt((at.x + at.z) / 2, (at.y + at.w) / 2).kind == Spot.Kind.seek);
            world.mission.mission = 1;
            t.run(3);
            assert(ui[strip].shown && ui.placeOf(root).z <= ui.placeOf(strip).x - 8 * one && ui.placeOf(root).x >= 0, text(size, n, ui.placeOf(root), ui.placeOf(strip)));
            assert(ui[banner].offset.y == -__traits(getMember, hud.windows, "goals").foot && ui.placeOf(banner).y >= ui.placeOf(strip).y + 40 * one && ui.placeOf(banner).x >= ui.placeOf(root).z + 8 * one, text(size, n, ui.placeOf(banner)));
            assert(ui[banner].size == Vec2(176, 28) && hud.windows.underGoals == __traits(getMember, hud.windows, "goals").foot + 28 + 8);       // it is small on a mission, and one's own effects begin under both
            world.mission.mission = 0;
            t.run(2);
        }
        hud.windows.turn(ui, size_t.max);
        t.run(2);
        assert(ui[banner].size.x == 330 && ui[banner].offset.x == 0);
    }
}

unittest // In the column of a match every name of a talent and of a class has room. A letter is taken as 6.5 units wide: "Domain without Walls" is 126 with the real letters, and a name begins 44 from its picture's edge
{
    auto t = new Table(false);
    t.tap(Key.n);
    auto hud = t.fight.display;
    auto ui = __traits(getMember, hud, "ui");
    const card = __traits(getMember, hud.talents, "cards")[0].root;
    size_t longest;
    const looks = t.fight.play.presentation.looks;
    foreach (ref talent; t.fight.play.world.rules.tables.talents)
        if (const look = looks.spell(talent.spell))
            longest = max(longest, look.title.length);
    foreach (ref row; looks.classes)
        longest = max(longest, row.title.length);
    assert(ui[card].size.x == 191 && longest >= 20 && 44 + 6.5f * longest <= 191, text(ui[card].size.x, " ", longest));
}

unittest // In the village a vow is asked for, until one is sworn. Not in a fight, on a mission, on a visit or while the window is open. The cross ends it for the day, and tomorrow it asks again
{
    foreach (slow; [false, true])
    {
        auto t = new Table(slow, turned: true, yard: Yard.empty);
        const wait = slow ? 40 : 20;
        t.run(wait);
        auto hud = t.fight.display;
        auto strip = hud.windows.reminder;
        string day = "2026-12-25", kept;
        strip.today = () => day;
        strip.store = (text) { kept = text; };
        assert(t.reminds);
        auto world = &t.pair.connections[0].client.world;
        world.mission.mission = 1;                              // the server says that they are on one
        t.run(1);
        assert(!t.reminds);
        world.mission.mission = 0;
        t.run(1);
        assert(t.reminds);
        auto built = &__traits(getMember, t.pair.connections[0].worlds, "area");
        *built = world.area.matchId;                            // a world that somebody built
        t.run(1);
        assert(!t.reminds);
        *built = 0;
        t.run(1);
        auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        const you = UnitId(world.area.you), other = UnitId(t.pair.connections[1].client.world.area.you);
        enterCombat(server, you, other);                        // a fight lasts 5 s = 300 steps after the last blow
        t.run(wait);
        assert(!t.reminds);
        t.run(240);
        assert(!t.reminds);
        t.run(60 + wait);
        assert(!server.unit(you).inCombat && t.reminds);
        t.click(cross);
        assert(!t.reminds && kept == "vow 2026-12-25\n" && !hud.windows.spirits.isOpen, kept);
        day = "2026-12-26";
        t.run(1);
        assert(t.reminds);
        strip.load("what is this\nvow 2026-12-26\n");            // the game was started again on that day
        t.run(1);
        assert(!t.reminds);
        day = "2026-12-27";
        t.run(1);
        assert(t.reminds);
        t.tap(Key.n);                                           // a look at the talents is none at the vows
        t.tap(Key.escape);
        assert(t.reminds);
        t.tap(Key.n);
        t.click(leaf(2));
        t.tap(Key.escape);                                      // looked and gone again, without the strip
        assert(!t.reminds && kept == "vow 2026-12-27\n", kept);
        day = "2026-12-28";
        t.run(1);
        t.click(reminder);                                      // the leaf where it is sworn, and it does not ask again that day
        assert(hud.windows.spirits.isOpen && !hud.talents.isOpen && kept == "vow 2026-12-28\n");
        day = "2026-12-29";
        t.click(vow(0));
        t.click(at(takeIt[0], takeIt[1]));
        t.run(wait);
        t.tap(Key.escape);
        assert(t.pair.connections[0].client.whole.matches.length == 1 && !hud.windows.spirits.isOpen && !t.reminds);
    }
}

unittest // A talent is asked for before the gates open, and never once they fight. What is planned is chosen. The vows are not among the talents, and in the village no clock runs
{
    auto t = new Table(false, countdown: true);
    t.run(40);
    assert(t.reminds);
    t.click(reminder);
    assert(t.fight.display.talents.isOpen && !t.reminds);
    foreach (row; 0 .. 2)
        t.click(choice(row, 0));
    t.run(6);
    t.tap(Key.n);
    assert(t.reminds);                                          // the third is still open
    t.tap(Key.n);
    const now = lines(t).text;
    assert(now.canFind("Opens in") && !now.canFind("vow") && t.fight.screen.talents.any!(row => row.isVow), now);
    t.tap(Key.n);
    while (!t.pair.connections[0].playing)
        t.run(1);
    t.run(6);
    assert(!t.reminds);                                         // it is open and undecided, but they fight

    auto calm = new Table(false, turned: true, yard: Yard.empty);
    calm.run(20);
    calm.tap(Key.n);
    const shown = lines(calm);
    assert(shown.length >= 3 && shown[0 .. 3] == ["Choose one for your next match", "Choose one for your next match", "Choose one for your next match"], text(shown));
    assert(!shown.any!(line => line.canFind("vow") || line.canFind("Opens in")));
}
