/// Two friends and the last page of the black book, through real windows: Genta's question, the sheet at the gate, the empty shrine, and Narai.
/// Genta is at 46.5, -3 on the upper place, and the first of them walks there from -42, 0 and back. The sheet opens within 4 yards of -52, 0.
module engine.apps.studio.test.hunting;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec3, Vec4;
import engine.scene.frame : Frame;
import engine.uimodel.views : PaperWay;
import std.algorithm : canFind, max;
import std.conv : text;

private void click(Talkers t, size_t who, float x, float y, MouseButton button = MouseButton.left)
{
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: button, x: x, y: y};
        t.pair.windows[who].handle(event);
    }
    t.run(60);
}

/// With the right button at the chest of somebody.
private void speak(Talkers t, string name)
{
    Frame frame;
    t.pair.windows[0].show(frame, null, 16f / 9);
    const view = t.pair.connections[0].view;
    foreach (i, known; view.names)
        if (known == name)
        {
            const at = view.world.units[i].body_.position + Vec3(0, 0, 1.2f), seen = frame.camera.projection(16f / 9) * Vec4(at.x, at.y, at.z, 1);
            assert(seen.w > 0);
            return t.click(0, (seen.x / seen.w + 1) * 800, (1 - seen.y / seen.w) * 450, MouseButton.right);
        }
    assert(0, name);
}

unittest // Both see his ring and whom he goes for, and after 12 s it is the other one
{
    foreach (slow; [false, true])
    {
        auto t = new Talkers(slow, Yard.gated);
        auto screen(size_t who) { return t.pair.windows[who].screen; }
        auto at() { return t.pair.connections[0].client.world.own.shown; }
        void walk(Key key, bool delegate() there)
        {
            t.pair.key(0, key);
            foreach (_; 0 .. 60 * 40)
            {
                if (there())
                    break;
                t.run(1);
            }
            t.pair.key(0, key, false);
            t.run(40);
        }
        t.writes(0, "/invite second");
        t.click(1, 800 - 64 * unit, (132 + 88 - 18 - 13) * unit);
        walk(Key.w, () => at.x > 42);
        t.speak("Genta");
        assert(screen(0).talk.name == "Genta" && screen(0).talk.answers == ["What is that book?"], text(at, screen(0).talk));
        t.run(60 * 4);                                                  // 30 words, 16 a second
        t.presses(0, "What is that book?");
        assert(screen(0).talk.text.canFind("Narai") && screen(0).talk.answers == ["I will go", "Not now"], text(screen(0).talk));
        t.run(60 * 4);
        t.presses(0, "I will go");
        assert(screen(0).talk.text.canFind("empty shrine"), text(screen(0).talk));
        walk(Key.s, () => at.x < -50);
        const places = screen(0).paper.places;
        assert(places.length == 3 && places[1].way == PaperWay.notTaken && places[2].way == PaperWay.open, text(at, places));
        assert(t.pair.windows[0].display.windows.paper.says == "The empty shrine: click on it to go there.");
        t.click(0, 800 + (places[2].at[0] - 0.5f) * 620 * unit, 450 - 40 * unit + (places[2].at[1] - 0.5f) * 400 * unit);
        assert(screen(1).question.words.canFind("The last page"), text(screen(1).question));
        t.click(1, 800 - 64 * unit, (132 + 88 - 18 - 13) * unit);
        t.run(30);

        foreach (i; 0 .. 2)
        {
            assert(t.pair.connections[i].client.world.area.map == 5 && screen(i).goals.title == "The last page" && screen(i).goals.rank == "A");
            assert(!screen(i).boss.there && !screen(i).hunted.length);
            const mark = screen(i).goals.mark;                          // over the middle of the court, where nobody stands
            assert(screen(i).goals.lines[0].text == "Go to the middle of the court" && mark.there && !mark.unit && mark.at.z == 2.5f && mark.yards > 11, text(mark));
            t.pair.key(i, Key.w);
        }
        t.run(130);                                                     // 7 yards a second, and it has to be 11
        foreach (i; 0 .. 2)
            t.pair.key(i, Key.w, false);
        t.run(60);
        string[] hunted;
        int[] since;
        size_t[2] teeth;
        foreach (now; 0 .. 60 * 20)
        {
            if (now % 45 == 0)
            {
                foreach (i; 0 .. 2)
                {
                    t.tap(i, Key.tab);
                    t.tap(i, Key.digit1);
                }
            }
            t.run(1);
            foreach (i; 0 .. 2)
            {
                const seen = screen(i);
                assert(seen.boss.there && seen.boss.name == "Narai" && seen.boss.maxHealth == 3_600_000 && seen.boss.ring.there && seen.rings.length == 1, text(i, seen.boss, seen.rings));
                assert(seen.goals.lines[0].text == "Defeat Narai" && !seen.goals.mark.there);
                teeth[i] = max(teeth[i], seen.boss.ring.teeth);
            }
            const after = screen(1).boss.after;
            assert(screen(1).hunted.length == (after.length > 0));
            if (after.length && !hunted.canFind(after))
            {
                hunted ~= after;
                since ~= now;
            }
            if (hunted.length == 2 && teeth[0] && teeth[1])
                break;
        }
        // 12 s, and to the end of the blow that he has begun, of at most 2.5 s. The first may have been hunted before anybody looked
        assert(hunted.length == 2 && since[1] - since[0] <= 60 * 15 && (!since[0] || since[1] - since[0] >= 60 * 12 - 20), text(hunted, since));
        assert(hunted.length == 2 && teeth[0] > 0 && teeth[1] > 0, text(hunted, teeth, screen(0).boss, screen(1).target, t.pair.connections[1].view.world.units[$ - 1].auras));
    }
}
