/// A mission through real windows, keys and clicks, over a good line and a bad one: Akari's question, the sheet of paper at the gate, Hotaru, and home.
/// The first stands at -42, 0. Akari is at -30, 3.2, and the sheet opens within 4 yards of -52, 0.
module engine.apps.studio.test.errands;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.fighter : Side;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.protocol.party : PartyAct, PartyWish;
import engine.scene.frame : AssetId, Fill, Frame;
import engine.uimodel.views : NameMark, PaperWay;
import std.algorithm : canFind, count, countUntil;
import std.conv : text;

/// Of every class and everybody who lives somewhere.
package Side[] everyBody()
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto meshes = new Meshes(content.files);
    Side[] bodies;
    foreach (ref row; scene.bodies)
        bodies ~= Side(assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init), row.class_, barOf(looks, row.class_), row.look, row.stance);
    return bodies;
}

private final class Errand
{
    Pair pair;

    this(bool slow)
    {
        const looks = Content.named("../..", "free").load!LookTables;
        pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", everyBody, yard: Yard.gated);
        foreach (window; pair.windows)
            window.display.resize(1600, 900, testFonts(looks));
        run(30);
    }

    Frame run(int steps, size_t who = 0)
    {
        Frame frame;
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            foreach (i, window; pair.windows)
            {
                Frame other;
                window.show(i == who ? frame : other, null, 16f / 9);
                window.over((i == who ? frame : other).camera.projection(16f / 9));
            }
        }
        return frame;
    }

    void click(float x, float y, MouseButton button = MouseButton.left)
    {
        foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: button, x: x, y: y};
            pair.windows[0].handle(event);
        }
        run(60);
    }

    /// With the right button at the chest of somebody.
    void speak(string name)
    {
        const frame = run(1);
        const view = pair.connections[0].view;
        foreach (i, known; view.names)
            if (known == name)
                return touch(frame, view.world.units[i].body_.position + Vec3(0, 0, 1.2f));
        assert(0, name);
    }

    /// The same with a thing.
    void use(string name)
    {
        const frame = run(1);
        foreach (ref one; pair.windows[0].play.presentation.things.all)
            if (one.name == name)
                return touch(frame, one.position + Vec3(0, 0, 1.3f));
        assert(0, name);
    }

    private void touch(const Frame frame, Vec3 at)
    {
        const seen = frame.camera.projection(16f / 9) * Vec4(at.x, at.y, at.z, 1);
        assert(seen.w > 0);
        click((seen.x / seen.w + 1) * 800, (1 - seen.y / seen.w) * 450, MouseButton.right);
    }

    void walk(Key key, int steps)
    {
        pair.key(0, key);
        run(steps);
        pair.key(0, key, false);
        run(40);
    }

    void answer(string words)
    {
        const place = pair.windows[0].display.middleOf(words);
        click(place[0], place[1]);
    }

    ushort find(string name)
    {
        foreach (id, ref one; world.units)
            if (one.name == name)
                return id;
        assert(0, name);
    }

    auto screen() { return pair.windows[0].screen; }
    auto world() { return &pair.connections[0].client.world; }
}

unittest
{
    foreach (slow; [false, true])
    {
        auto t = new Errand(slow);
        t.walk(Key.w, 60);
        t.speak("Akari");
        assert(t.screen.talk.name == "Akari" && t.screen.talk.answers == ["Is there something I can do?"], text(t.screen.talk));
        assert(!t.screen.goals.title.length && t.screen.names.count!(one => one.mark == NameMark.first) == 2, text(t.screen.names));   // Genta and the notice board. Whoever speaks has no name over them
        t.run(180);                                                     // her 38 words come 16 a second
        t.answer("Is there something I can do?");
        assert(t.screen.talk.text.canFind("Hotaru") && t.screen.talk.answers == ["I will go", "Not now"], text(t.screen.talk));
        t.run(180);
        t.answer("I will go");
        assert(t.screen.talk.text.canFind("old road") && !t.screen.talk.answers.length, text(t.screen.talk));
        t.run(20);
        assert(t.screen.goals.title == "The oil cart" && t.screen.goals.lines.length == 1 && t.screen.goals.lines[0].text == "Go through the gate", text(t.screen.goals));
        // And there they are, on their way to the gate at -52, for them and for nobody else
        const(string)[] waysOf(size_t who)
        {
            foreach (ref one; t.pair.windows[who].play.presentation.things.all)
                if (one.leads.length && one.position.x == -52)
                    return one.leads;
            return null;
        }
        assert(waysOf(0) == ["way_lantern"] && !waysOf(1).length);
        // One's own effects begin under the strip: 20 from the edge, 40 for the name, 20 for the line and 8 of air. Without it they stand where WoW has them
        assert(t.pair.windows[0].display.windows.underGoals == 88 && t.pair.windows[1].display.windows.underGoals == 0);

        // Back through the gate, 4.5 yards a second backwards, from -33.5 to about -50
        assert(!t.screen.paper.places.length);
        t.walk(Key.s, 220);
        const places = t.screen.paper.places;
        assert(places.length == 3 && places[1].way == PaperWay.open && places[2].way == PaperWay.notTaken, text(t.world.own.shown, t.screen.paper));
        assert(t.pair.windows[0].display.windows.paper.isOpen);
        ref const(string) says() { return t.pair.windows[0].display.windows.paper.says; }
        assert(says == "The old road: click on it to go there.", says);     // nothing is pointed at: the one that is open
        InputEvent points = {kind: InputEvent.Kind.pointer, x: 800 + (places[2].at[0] - 0.5f) * 620 * unit, y: 450 - 40 * unit + (places[2].at[1] - 0.5f) * 400 * unit};
        t.pair.windows[0].handle(points);
        t.run(1);
        assert(says == "The empty shrine: you have nothing to do there yet. Speak to Genta.", says);
        t.pair.key(0, Key.escape);
        t.run(1);
        assert(!t.pair.windows[0].display.windows.paper.isOpen);        // until they come again
        t.walk(Key.w, 60);
        assert(!t.screen.paper.places.length);
        t.walk(Key.s, 110);
        assert(t.pair.windows[0].display.windows.paper.isOpen);
        // The sheet is 620 by 400 units, its middle 40 above that of the screen, and the place at 0.68 and 0.6 of it
        t.click(800 + (0.68f - 0.5f) * 620 * unit, 450 - 40 * unit + (0.6f - 0.5f) * 400 * unit);
        t.run(30);

        assert(t.world.area.map == 4 && t.screen.goals.title == "The oil cart" && t.screen.goals.rank == "C", text(t.world.area));
        assert(t.screen.goals.lines.length == 2 || t.screen.goals.lines.length == 1, text(t.screen.goals));
        assert(t.screen.goals.lines[0].text == "Speak to Hotaru by the cart" && !t.screen.seek.there && !t.screen.paper.places.length);
        auto frame = t.run(1);
        assert(frame.instances.count!(one => one.model == AssetId.of("thing oil_cart")) == 1);
        t.walk(Key.w, 20);                                              // she is 6.2 yards away, and hears whoever is within 5.5
        t.speak("Hotaru");
        t.run(30);
        assert(t.world.mission.stage == 2 && t.pair.windows[0].display.windows.bubbles.over(t.pair.connections[0].view.local(t.find("Hotaru")).value).canFind("Stay close") && t.screen.goals.lines[0].text == "Escort Hotaru's cart to the bend", text(t.screen.goals, t.screen.talk));
        t.run(7 * 60);
        assert(!t.screen.talk.name.length, text(t.screen.talk));        // nothing covers the road

        // Home by the menu, whose way home is there only here
        foreach (_; 0 .. 2)                                             // the first lets go of Hotaru, who is still selected
        {
            assert(t.screen.hasTarget == !_);
            t.pair.key(0, Key.escape);
            t.run(1);
        }
        assert(t.pair.windows[0].display.menu.mayGoHome);
        // The menu has twelve rows here, so it is 52 + 12 * 34 = 460 high, and this button is the eleventh: 42 + 10 * 34 = 382 below its upper edge, 26 high
        void home() { t.click(800, 450 + (382 + 13 - 460 / 2) * unit); t.run(2); }
        void say(float side) { t.click(800 + side * 64 * unit, (132 + 88 - 18 - 13) * unit); t.run(30); }       // the strip lies as in partying.d
        const road = t.world.area.matchId;
        home();
        assert(t.world.area.matchId == road && t.screen.question.words == "Leave the mission?" && t.screen.question.answers == ["Leave", "Stay"], text(t.screen.question));
        say(1);
        assert(t.world.area.matchId == road && !t.screen.question.words.length);
        // The red door asks the same, and once however often it is pressed
        foreach (_; 0 .. 2)
        {
            const door = t.pair.windows[0].display.middleOf("door");
            t.click(door[0], door[1]);
        }
        assert(t.world.area.matchId == road && t.screen.question.words == "Leave the mission?");
        // Somebody asks something that can run out: that is seen now. Whoever wishes to go again is asked that first, and the invitation is still there afterwards
        t.pair.connections[1].send(PartyWish(PartyAct.invite, "First"));
        t.run(60);
        assert(t.screen.question.words.canFind("Second"), text(t.screen.question));
        void press()
        {
            t.pair.windows[0].display.menu.goesHome = true;     // what the row of the menu does. The robbers have come, and in a fight the door takes no click
            t.run(30);
            assert(t.screen.question.words == "Leave the mission?", text(t.screen.question));
        }
        press();
        say(1);
        assert(t.world.area.matchId == road && t.screen.question.words.canFind("Second"), text(t.screen.question));
        press();
        say(1);
        say(1);                                                         // no to the invitation as well
        assert(t.world.area.matchId == road && !t.screen.question.words.length, text(t.screen.question));
        press();
        say(-1);
        assert(t.world.area.map == 3 && t.screen.goals.lines[0].text == "Go through the gate" && t.pair.windows[0].display.banner.shown == null);
        t.run(5);
        assert(!t.pair.windows[0].display.menu.mayGoHome);
    }
}

unittest // The notice board stands at -36.2, 3.7, 6.9 yards from where one arrives: too far at first. From close by it gives both missions, one after the other
{
    foreach (slow; [false, true])
    {
        auto t = new Errand(slow);
        auto frame = t.run(1);
        foreach (thing; ["notice_board", "signpost"])
            assert(frame.instances.count!(one => one.model == AssetId.of("thing " ~ thing)) == 1, thing);
        t.use("Notice board");
        assert(!t.screen.talk.name.length);
        t.walk(Key.w, 25);
        t.use("Signpost");
        assert(t.screen.talk.name == "Signpost" && t.screen.talk.text.canFind("stalls") && !t.screen.talk.answers.length, text(t.screen.talk, t.world.own.shown));
        t.use("Notice board");
        assert(t.screen.talk.name == "Notice board" && t.screen.talk.answers.length == 3, text(t.screen.talk));
        t.run(120);
        size_t hanging(string paper) { return t.run(1).instances.count!(one => one.model == AssetId.of("thing " ~ paper)); }
        assert(hanging("oil_paper") == 1 && hanging("black_paper") == 1);
        t.answer("Take the black one");
        assert(hanging("oil_paper") == 1 && !hanging("black_paper"));
        assert(t.screen.talk.text.canFind("fold it") && t.screen.goals.title == "The last page" && t.screen.goals.lines.length == 1 && t.screen.goals.lines[0].text == "Go through the gate", text(t.screen.talk, t.screen.goals));
        t.use("Notice board");
        assert(t.screen.talk.answers == ["Take the paper that smells of oil", "Not today"], text(t.screen.talk));
        t.run(120);
        t.answer("Take the paper that smells of oil");
        t.use("Notice board");
        assert(t.screen.talk.text.canFind("nails") && !hanging("oil_paper") && t.screen.goals.lines.length == 2, text(t.screen.talk, t.screen.goals));
        // and away from it the words go
        t.walk(Key.w, 90);
        assert(!t.screen.talk.name.length);
    }
}

unittest // The lantern at the end of the road, before anybody has brought the cart there: it has a name from near and no star, and says why it cannot be lit
{
    auto t = new Errand(false);
    t.walk(Key.w, 60);
    t.speak("Akari");
    t.run(120);
    t.answer("Is there something I can do?");
    t.run(180);
    t.answer("I will go");
    t.walk(Key.s, 220);
    t.click(800 + (0.68f - 0.5f) * 620 * unit, 450 - 40 * unit + (0.6f - 0.5f) * 400 * unit);
    t.run(30);
    assert(t.world.area.map == 4 && t.world.objects.length == 1 && t.world.objects[0].closed && !t.screen.names.length, text(t.world.objects));
    t.walk(Key.w, 560);                                                 // from -6 on, 8.5 yards a second
    assert(t.screen.names.length == 1 && t.screen.names[0].name == "Dark lantern" && t.screen.names[0].mark == NameMark.none, text(t.screen.names, t.world.own.shown));
    t.use("Dark lantern");
    assert(!t.world.objects[0].used && !t.world.casts.shown.spell && t.pair.windows[0].display.errorShown == "First the cart has to get here", t.pair.windows[0].display.errorShown);
}

unittest // every mission, goal, look and gate of the rows has its words, its shape and its place on the sheet
{
    import engine.game.mission : MissionPlan, MissionTables;
    import engine.server.arearows : AreaTables;
    import engine.apps.studio.test.yard : placesOf;
    import std.algorithm : any;

    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const rows = content.load!MissionTables;
    const bodies = content.at.load!SceneryTables.bodies;
    auto areas = content.load!AreaTables;
    foreach (ref mission; rows.missions)
    {
        assert(looks.missionTexts.any!((ref const row) => row.mission == mission.id), text(mission.id));
        assert(looks.paperPlaces.any!((ref const row) => row.mission == mission.id), text(mission.id));
        assert(looksOf(looks).errands.askerOf(mission.id).length, text(mission.id));
        assert(areas.areas.count!((ref const row) => row.mission == mission.id) == 1);
    }
    // What the flame needs: lanterns that lead to every mission, one person with each name, and a marker for each place
    foreach (ref mission; rows.missions)
        assert(looks.objectPapers.any!((ref const row) => row.mission == mission.id && row.leads), text(mission.id));
    foreach (ref person; looks.people)
        assert(!rows.goals.any!((ref const goal) => goal.person == person.id) || looks.people.count!((ref const row) => row.name == person.name) == 1, person.name);
    foreach (ref area; areas.areas)
        foreach (ref goal; rows.goals)
            if (area.mission && goal.mission == area.mission && goal.place.length)
                assert(placesOf(content, areas, area.map).markers.any!((ref const row) => row.name == goal.place), text(goal.id));
    foreach (ref goal; rows.goals)
        assert(looks.goalTexts.any!((ref const row) => row.goal == goal.id), text(goal.id));
    foreach (ref goal; rows.goals)                                      // whoever comes too early reads why
        assert(!goal.object || looks.objects.any!((ref const row) => row.id == goal.object && row.notYet.length), text(goal.id));
    foreach (ref talk; rows.talks)
        assert(looks.talkTexts.any!((ref const row) => row.talk == talk.id), text(talk.id));
    foreach (ref answer; looks.talkOptions)
        assert(looks.optionTexts.any!((ref const row) => row.option == answer.id), text(answer.id));
    foreach (ref look; rows.looks)
        assert(looks.lookShapes.any!((ref const row) => row.look == look.id) + bodies.canFind!(row => row.look == look.id)
            + looks.clothes.any!((ref const row) => row.look == look.id) == 1, text(look.id));
    foreach (ref area; areas.areas)
        if (area.mission)
        {
            const plan = MissionPlan(rows, area.mission, placesOf(content, areas, area.map));
            assert(!plan.problem, plan.problem);
        }
}

unittest // The road is free: nothing solid within 2 yards of the line on which Hotaru walks, and the two robbers can come out from where they wait
{
    import engine.apps.studio.test.yard : placesOf;
    import engine.game.mapdata : buildCollision, standingAt;
    import engine.server.arearows : AreaTables;

    const content = Content.named("../..", "free");
    auto rows = content.load!AreaTables;
    foreach (ref area; rows.areas)
    {
        if (!area.map || content.namesIn("maps")[rows.maps.countUntil!(row => row.id == area.map)] != "old_road")
            continue;
        const places = placesOf(content, rows, area.map);
        const map = buildCollision(places);
        const from = standingAt(places, "cart").position + Vec3(0, 0, 1), to = standingAt(places, "post").position + Vec3(0, 0, 1);
        foreach (side; [-2, 0, 2])
            assert(map.isClear(from + Vec3(0, side, 0), to + Vec3(0, side, 0)), text(side));
        assert(map.isClear(standingAt(places, "thicket").position + Vec3(0, 0, 1), standingAt(places, "bend").position + Vec3(0, 0, 1)));
        assert(map.isClear(standingAt(places, "rocks").position + Vec3(0, 0, 1), standingAt(places, "ford").position + Vec3(0, 0, 1)));
    }
}
