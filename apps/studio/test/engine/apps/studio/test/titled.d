/// What two windows in the village show of deeds, once the server has said it. The two stand near each other at the gate, both 1600 by 900.
module engine.apps.studio.test.titled;

import engine.apps.studio.test.talking : Visit;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec3, Vec4;
import engine.protocol.deeds;
import engine.game.combat : enterCombat;
import engine.game.defs : ClassId;
import engine.game.events : GameEvent, UnitDied;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.errands : MissionOutcome, MissionState;
import engine.uimodel.views : ShowView;
import std.algorithm : any;
import std.conv : text;

unittest // the title of the other, in gold, and its sentence under the pointer. What one owns stands in the window, and a click there is sent
{
    auto t = new Visit(false);
    t.run(30);
    auto one = t.pair.connections[0], window = t.pair.windows[0];
    const other = t.pair.connections[1].client.world.area.you, own = one.client.world.area.you;
    const name = one.client.world.units[other].name;
    Deeds shown = {unit: other, title: 1, vow: 9999, mission: 4, form: 3, friends: 2, shadow: 1};
    one.client.world.units[other].shown = shown;
    one.client.deeds.everybodys.shares = [DeedShare(Deed(DeedKind.title, 1), 40), DeedShare(Deed(DeedKind.golden, 1), 3)];
    t.run(2);
    size_t titled;
    foreach (ref view; window.screen.names)
        if (view.title.length)
        {
            titled++;
            assert(view.name == name && view.title == "Taught by Narai" && view.golden && !view.person);
        }
    assert(titled == 1);
    assert(!window.screen.person.title.length);

    // in a fight only the name is seen, on both sides of it, and 5 s after the last blow the title is there again
    auto server = cast(World) t.pair.matches.stateOf(one.client.welcome.session);
    enterCombat(server, UnitId(own), UnitId(other));
    t.run(10);
    assert(window.screen.names.any!(view => view.name == name) && !window.screen.names.any!(view => view.title.length));
    t.run(320);
    assert(window.screen.names.any!(view => view.name == name && view.title == "Taught by Narai"));

    const frame = t.run(1);
    const at = one.view.world.unit(one.view.local(other)).body_.position + Vec3(0, 0, 1.2f), seen = frame.camera.projection(16f / 9) * Vec4(at.x, at.y, at.z, 1);
    if (seen.w > 0)
    {
        InputEvent points = {kind: InputEvent.Kind.pointer, x: (seen.x / seen.w + 1) * 800, y: (1 - seen.y / seen.w) * 450};
        window.handle(points);
        t.run(2);
        const tip = window.screen.person;
        assert(tip.title == name && tip.cast_ == "3 in 1000 have it" && tip.description == "Beat Narai's Last Form with two friends.", text(tip));     // a vow without a row has no sentence
    }

    one.client.deeds.own.titles = [TitleRow(1, 4, 3, 0)];
    one.client.deeds.own.owned = [Deed(DeedKind.shadow, 1)];
    t.run(2);
    assert(window.screen.shows.length == 2 && !window.screen.shows[0].chosen && window.screen.shows[1].kind == ShowView.Kind.shadow);
    InputEvent opens = {kind: InputEvent.Kind.keyDown, key: Key.escape};
    window.handle(opens);
    t.run(1);
    // With "Logout" the seventh line of the menu is around 481 below the edge, without it 499. The window then has three lines, 24 high, 30 apart, the first around 433
    foreach (y; [490, 433, 463])
    {
        foreach (kind; [InputEvent.Kind.pointer, InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent clicks = {kind: kind, button: kind == InputEvent.Kind.pointer ? MouseButton.none : MouseButton.left, x: 800, y: y};
            window.handle(clicks);
        }
        t.run(1);                                                       // the second line at once, before the server has answered
    }
    assert(!window.display.windows.shows.wishes.length && window.screen.shows[0].chosen && window.screen.shows[1].chosen && window.screen.shows[1].title == "Shadow of Narai");
    t.run(200);                                                         // the server has refused it: they have none of it
    assert(!window.screen.shows[0].chosen && !window.screen.shows[1].chosen);
    Deeds mine = {unit: own, title: 1};
    one.client.world.units[own].shown = mine;                           // the server has heard it
    t.run(2);
    assert(window.screen.shows[0].chosen && !window.screen.shows[0].golden);

    FormWon won = {mission: 4, form: 3, isWon: true, tookMs: 61_000, marks: 2};
    one.client.deeds.won = [won];
    t.run(2);
    assert(!one.client.deeds.won.length && window.screen.gains.number == 1 && window.screen.gains.lines[0] == "In 1:01");
}

unittest // The server says that the mission is done while the picture of the end is about to come. MISSION DONE waits for it, 350 ms and 3 s, and then stands its 2.4 s
{
    auto t = new Visit(false, ClassId(13));
    t.run(30);
    auto one = t.pair.connections[0], play = t.pair.windows[0].play, banner = &t.pair.windows[0].display.banner;
    foreach (ref unit; one.view.world.units)                            // nobody is left who could hurt anybody
        unit.side = play.world.unit(play.own).side;
    const GameEvent died = UnitDied(one.view.local(t.pair.connections[1].client.world.area.you), play.own);
    play.describe(died);
    t.run(1);
    assert(play.finish.comes && !play.finish.runs);
    MissionState done = {mission: 1, stage: 1, outcome: MissionOutcome.won};
    one.client.world.mission = done;
    t.run(100);
    assert(play.finish.runs && !banner.isShown);
    t.run(100);
    assert(play.finish.runs && !banner.isShown);
    t.run(10);
    assert(!play.finish.comes && banner.shown == "MISSION DONE");
    t.run(130);
    assert(banner.isShown);
    t.run(20);
    assert(!banner.isShown);
}
