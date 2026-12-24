/// What two windows in the village show of deeds, once the server has said it. The two stand near each other at the gate, both 1600 by 900.
module engine.apps.studio.test.titled;

import engine.apps.studio.test.talking : Visit;
import engine.core.input : InputEvent, MouseButton;
import engine.core.math : Vec3, Vec4;
import engine.protocol.deeds;
import engine.uimodel.views : ShowView;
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
    window.display.windows.shows.press(0);
    t.run(2);
    assert(!window.display.windows.shows.wishes.length);
    Deeds mine = {unit: own, title: 1};
    one.client.world.units[own].shown = mine;                           // the server has heard it
    t.run(2);
    assert(window.screen.shows[0].chosen && !window.screen.shows[0].golden);

    FormWon won = {mission: 4, form: 3, isWon: true, tookMs: 61_000, marks: 2};
    one.client.deeds.won = [won];
    t.run(2);
    assert(!one.client.deeds.won.length && window.screen.gains.number == 1 && window.screen.gains.lines[0] == "In 1:01");
}
