/// Two friends on the old road from Akari to the end, through real windows: what the corner says, where the blue flame is for both of them, when a new goal is
/// announced, and that the cart goes only with somebody near. The first is at -42, 0, Akari at -30, 3.2, and the sheet opens within 4 yards of -52, 0.
module engine.apps.studio.test.guided;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.yard : Yard;
import engine.client.view.things : Things;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Vec3, Vec4;
import engine.game.damage : apply, Hit;
import engine.game.defs : School, Schools;
import engine.game.world : World;
import engine.protocol.errands : MissionOutcome;
import engine.protocol.party : AnswerQuestion;
import engine.scene.frame : Frame;
import engine.uimodel.views : GoalsView;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;
import std.math : abs;

package final class Road
{
    Talkers t;

    this() { t = new Talkers(false, Yard.gated); }

    ref const(GoalsView) goals(size_t who) { shown[who] = t.pair.windows[who].screen.goals; return shown[who]; }
    private GoalsView[2] shown;

    string[] lines(size_t who) { return goals(who).lines.map!(line => line.text.idup).array; }
    auto world(size_t who) { return &t.pair.connections[who].client.world; }
    Vec3 at(size_t who) { return world(who).own.shown; }
    string said(size_t who) { return t.pair.windows[who].display.windows.announcer.shown; }
    World server() { return cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session); }

    /// Its number on the screen of this one.
    uint number(size_t who, string name)
    {
        foreach (id, ref one; world(who).units)
            if (one.name == name)
                return t.pair.connections[who].view.local(id).value;
        return 0;
    }

    void until(bool delegate() done, string what, int most = 6000)
    {
        foreach (_; 0 .. most)
        {
            if (done())
                return;
            t.run(1);
        }
        assert(0, text(what, ": stage ", world(0).mission.stage, " at ", at(0)));
    }

    void walk(size_t who, Key key, bool delegate() there)
    {
        t.pair.key(who, key);
        until(there, "walk");
        t.pair.key(who, key, false);
        t.run(20);
    }

    void click(size_t who, float x, float y, MouseButton button = MouseButton.left)
    {
        foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: button, x: x, y: y};
            t.pair.windows[who].handle(event);
        }
        t.run(1);
    }

    void touch(Vec3 place)
    {
        Frame frame;
        t.pair.windows[0].show(frame, null, 16f / 9);
        const seen = frame.camera.projection(16f / 9) * Vec4(place.x, place.y, place.z, 1);
        assert(seen.w > 0);
        click(0, (seen.x / seen.w + 1) * 800, (1 - seen.y / seen.w) * 450, MouseButton.right);
    }

    void speak(string name)
    {
        touch(t.pair.connections[0].view.world.units[number(0, name) - 1].body_.position + Vec3(0, 0, 1.2f));
        t.run(60);
    }

    /// Everybody on the other side falls.
    void fell()
    {
        auto w = server;
        foreach (id; w.units.map!((ref unit) => unit.id).array)
            if (w.unit(id).side && w.unit(id).alive)
            {
                Hit hit = {source: id, target: id, amount: 1_000_000, schools: Schools(School.nature)};
                apply(w, hit);
            }
    }

    void stage(uint number) { until(() => world(0).mission.stage == number && world(1).mission.stage == number, text("stage ", number)); }

    /// Beside the cart, which stops for whoever stays behind.
    void escort(uint number)
    {
        const cart = this.number(0, "Hotaru");
        bool runs;
        foreach (step; 0 .. 6000)
        {
            if (world(0).mission.stage != number)
                break;
            const there = t.pair.connections[0].view.world.units[cart - 1].body_.position;
            assert(step < 5999, text("stage ", number, ": the cart at ", there, ", I at ", at(0), ", the other at ", at(1)));
            if (runs != (there.x > at(0).x + 4))          // a window tells only what changes, and presses are counted
                t.pair.key(0, Key.w, runs = !runs);
            t.run(1);
        }
        if (runs)
            t.pair.key(0, Key.w, false);
    }

    /// Both read the same, and the flame is over the same one, or there is none.
    void both(string[] lines, string over)
    {
        foreach (who; 0 .. 2)
        {
            assert(this.lines(who) == lines, text(who, this.lines(who)));
            const mark = goals(who).mark, wanted = over.length ? number(who, over) : 0;
            assert(mark.there == (over.length > 0) && mark.unit == wanted, text(who, " ", mark, " ", over));
            if (over.length)
                assert(abs(mark.yards - length(Vec3(mark.at.x - at(who).x, mark.at.y - at(who).y, 0))) < 0.01f);
        }
    }
}

unittest
{
    auto one = new Road;
    auto t = one.t;
    t.writes(0, "/invite second");
    one.click(1, 800 - 64 * unit, (132 + 88 - 18 - 13) * unit);
    t.run(60);
    assert(!one.goals(0).mark.there && !t.pair.windows[0].screen.seek.small);
    one.walk(0, Key.w, () => one.at(0).x > -33.5f);
    one.speak("Akari");
    t.run(180);
    t.presses(0, "Is there something I can do?");
    t.run(180);
    t.presses(0, "I will go");
    t.run(60);
    // The flame is over the gate, 18.5 yards from here, for whoever has taken it. It is not announced while she speaks
    assert(one.lines(0) == ["Go through the gate"] && !one.goals(1).title.length && t.pair.windows[0].screen.talk.text.length && !one.said(0).length);
    const gate = one.goals(0).mark;
    assert(gate.there && !gate.unit && gate.at == Vec3(-52, 0, 2.5f) && abs(gate.yards - (one.at(0).x + 52)) < 0.05f, text(gate, one.at(0)));
    t.tap(0, Key.escape);
    // Her last words stand over her for a while, and it waits for them too
    string above() { return t.pair.windows[0].display.windows.bubbles.over(one.number(0, "Akari")); }
    t.run(5);
    assert(above == "The cart is ready! Off you go!" && !one.said(0).length, above);
    one.until(() => !above.length, "her words", 9 * 60);
    one.until(() => one.said(0) == "Go through the gate", "announced", 5);
    t.run(135);                                                         // 2 s and 0.35 are 141 steps
    assert(one.said(0).length);
    t.run(10);
    assert(!one.said(0).length);
    // The button is small, 176 by 28 with its upper edge 18 below that of the screen, and one click still opens the sheet
    assert(t.pair.windows[0].screen.seek.small && !t.pair.windows[1].screen.seek.small);
    one.click(0, 800 + 80 * unit, (18 + 14) * unit);
    t.run(2);
    assert(t.pair.windows[0].display.windows.seeking.isOpen);
    one.click(0, 800 + 80 * unit, (18 + 14) * unit);
    t.run(2);
    assert(!t.pair.windows[0].display.windows.seeking.isOpen);
    one.click(0, 800 + 120 * unit, (18 + 14) * unit);                   // beside it, where the large one was
    t.run(2);
    assert(!t.pair.windows[0].display.windows.seeking.isOpen);

    // Nothing for 30 s: it flares up. Then every step counts again
    const before = one.goals(0).stuck;
    t.run(31 * 60);
    assert(one.goals(0).stuck == before + 1, text(one.goals(0).stuck - before));

    one.walk(0, Key.s, () => one.at(0).x < -50);
    const places = t.pair.windows[0].screen.paper.places;
    one.click(0, 800 + (places[1].at[0] - 0.5f) * 620 * unit, 450 - 40 * unit + (places[1].at[1] - 0.5f) * 400 * unit);
    t.run(60);
    one.click(1, 800 - 64 * unit, (132 + 88 - 18 - 13) * unit);
    one.stage(1);
    t.run(20);
    one.both(["Speak to Hotaru by the cart", "Protect Hotaru"], "Hotaru");
    foreach (who; 0 .. 2)
        assert(one.said(who) == "Speak to Hotaru by the cart");
    one.walk(0, Key.w, () => one.at(0).x > -4);
    one.speak("Hotaru");
    one.stage(2);
    t.run(10);
    one.both(["Escort Hotaru's cart to the bend", "Protect Hotaru"], "Hotaru");
    assert(!one.said(0).length && !one.said(1).length);                 // she speaks, for 8 s at most

    // Both walk back at once. The cart rolls on alone until nobody is within 30 yards, and there it stands until somebody comes
    Vec3 cart() { return t.pair.connections[0].view.world.units[one.number(0, "Hotaru") - 1].body_.position; }
    foreach (who; 0 .. 2)
        t.pair.key(who, Key.s);
    foreach (who; 0 .. 2)
    {
        one.until(() => one.at(who).x < -12.5f, "back", 600);
        t.pair.key(who, Key.s, false);
    }
    one.until(() => one.said(0).length > 0, "the announcement", 9 * 60);
    assert(one.said(0) == "Escort Hotaru's cart to the bend");
    one.until(() => one.goals(0).mark.yards > 30 && one.goals(1).mark.yards > 30, "left behind", 1200);
    t.run(60);
    const stood = cart;
    t.run(300);
    assert(one.world(0).mission.stage == 2 && length(cart - stood) < 0.05f, text(stood, cart, one.goals(0).mark));
    one.walk(0, Key.w, () => one.at(0).x > 0);
    t.run(120);
    assert(cart.x > stood.x + 1, text(stood, cart));
    one.escort(2);

    one.stage(3);
    t.run(30);
    one.both(["Defeat the robber", "Protect Hotaru"], null);
    foreach (who; 0 .. 2)                                               // the red arrow of every enemy serves
        assert(t.pair.windows[who].screen.hasMatch && t.pair.windows[who].screen.plates.map!(plate => plate.hostile).canFind(true));
    one.fell();
    one.stage(4);
    t.run(30);
    one.both(["Protect Hotaru"], null);
    foreach (who; 0 .. 2)
        t.pair.connections[who].send(AnswerQuestion(t.pair.windows[who].screen.question.number, true));
    one.stage(5);
    t.run(10);
    one.both(["Escort Hotaru's cart to the ford", "Protect Hotaru"], "Hotaru");
    one.escort(5);
    one.stage(6);
    t.run(30);
    one.both(["Defeat the second robber", "Protect Hotaru"], null);
    one.fell();
    one.stage(7);
    t.run(10);
    one.both(["Escort Hotaru's cart to the lamp post", "Protect Hotaru"], "Hotaru");
    one.escort(7);
    one.stage(10);
    t.run(10);
    foreach (who; 0 .. 2)
    {
        const mark = one.goals(who).mark;
        assert(one.lines(who) == ["Light the lantern by the last post", "Protect Hotaru"] && Things.has(mark.unit) && mark.at == Vec3(80, -3.4f, 0), text(one.lines(who), mark));
    }
    one.walk(0, Key.w, () => one.at(0).x > 78.5f);
    one.touch(Vec3(80, -3.4f, 1.3f));
    one.until(() => one.world(1).mission.outcome == MissionOutcome.won, "won", 600);
    t.run(5);
    foreach (who; 0 .. 2)
        assert(!one.goals(who).mark.there && !one.said(who).length);
}
