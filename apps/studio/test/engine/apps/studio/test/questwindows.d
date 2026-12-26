/// Where the windows with words lie: beside whoever speaks, under the upper edge, and at the left of the middle. On the real rows, and through a whole window at four sizes.
module engine.apps.studio.test.questwindows;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.errands : everyBody;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Spot;
import engine.client.talkwindow : TalkWindow;
import engine.core.input : Key;
import engine.core.math : Vec2, Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.protocol : Talk;
import engine.scene.frame : Frame;
import engine.ui.ui : Ui;
import engine.uimodel.views : TalkView;
import std.algorithm : max, min;
import std.conv : text;
import std.math : abs, PI;

/// In units of a window of 1600 by 900, which is 1517.04 by 853.33 of them.
private enum float unit = 1.0546875f;

unittest // Words so long that they take all the width: 384 by at least 90 units. Somebody who is 63.28 pixels wide to each side, which are 60 units, has them 24 further out
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
    auto talk = TalkWindow(ui);
    ui.resize(1600, 900, testFonts(rows));
    enum string line = "Those who walk the old road at night should follow the lights and speak to nobody. ";
    talk.show(ui, TalkView("Akari", line ~ line ~ line, 7, 1, ["I will go", "Not now"]), 100, [0, 0]);
    float high;
    Vec2 middleAt(float x, float y, float[2] free = [0, 1517])
    {
        talk.place(ui, Vec2(1600, 900), free, Vec2(x, y) * unit, 60 * unit);
        high = ui[talk.root].size.y;
        const wide = ui[talk.root].size.x;
        assert(wide > 340 && wide <= 384 && high > 90 && high < 200, text(ui[talk.root].size));
        const at = ui[talk.root].offset;
        return Vec2(at.x < x ? at.x + wide / 2 : at.x - wide / 2, at.y);        // the edge towards the speaker, and the lower one
    }
    bool are(Vec2 a, float x, float y) { return abs(a.x - x) < 0.1f && abs(a.y - y) < 0.1f; }
    assert(are(middleAt(600, 300), 600 - 84, 853.33f - 300 - 0.55f * high), text(ui[talk.root].offset));        // left of the middle: at the left
    assert(are(middleAt(900, 300), 900 + 84, 853.33f - 300 - 0.55f * high), text(ui[talk.root].offset));
    assert(are(middleAt(300, 300), 300 + 84, 853.33f - 300 - 0.55f * high), text(ui[talk.root].offset));        // no room there
    assert(are(middleAt(600, 800), 600 - 84, 130) && are(middleAt(600, 0), 600 - 84, 853.33f - high - 60), text(ui[talk.root].offset));
    // At 400 there are 400 - 84 - 10 = 306 at the left, which is enough for more and shorter lines
    talk.place(ui, Vec2(1600, 900), [0, 1517], Vec2(400, 300) * unit, 60 * unit);
    const slim = ui[talk.root].size, at = ui[talk.root].offset;
    assert(slim.x <= 306.1f && slim.x > 250 && slim.y > high + 10 && abs(at.x + slim.x / 2 - (400 - 84)) < 0.1f && at.x - slim.x / 2 > 9.9f, text(slim, " ", at));
    talk.show(ui, TalkView("Akari", line ~ line ~ line, 7, 1, ["I will go", "Not now"]), 100, [0, 0]);
    // While she still speaks the first word stands in one line of its own, in a window as large as for all of them. Later each line stays where it came
    const words = ui.part(talk.root, "words"), all = ui[words].size.y, whole = ui[talk.root].size.y;
    talk.show(ui, TalkView("Akari", line ~ line ~ line, 7, 2, ["I will go", "Not now"]), 0, [0, 0]);
    const one = ui[words].size.y;
    talk.show(ui, TalkView("Akari", line ~ line ~ line, 7, 2, ["I will go", "Not now"]), 100, [0, 0]);
    assert(one > 0 && 3 * one <= all + 0.1f && ui[words].size.y == all && ui[talk.root].size.y == whole, text(one, " ", all, " ", ui[words].size.y));
    // Between a window on each side there is no room beside anybody: over the head as before, 8 above it
    middleAt(700, 400, [500, 1000]);
    assert(abs(ui[talk.root].offset.y - (853.33f - 400 + 8)) < 0.1f && ui[talk.root].offset.x > 500 && ui[talk.root].offset.x < 1000, text(ui[talk.root].offset));
}

unittest // Akari speaks, and then the sheet lies open at the gate: whole on the screen, over neither her nor oneself nor the way ahead. In a wide window, in 16:9, in a small one and in 4:3
{
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[3440, 1440], [1600, 900], [1280, 720], [1200, 900], [1024, 768]])
    {
        auto pair = new Pair(false, ClassId(3), ClassId(4), 10, "free", everyBody, yard: Yard.gated);
        auto window = pair.windows[0];
        window.display.resize(size[0], size[1], testFonts(looks));
        const ratio = size[0] / float(size[1]);
        Frame frame;
        void run(int steps)
        {
            foreach (_; 0 .. steps)
            {
                pair.run(1);
                frame = Frame.init;
                window.show(frame, null, ratio);
                window.over(frame.camera.projection(ratio));
            }
        }
        void walk(Key key, scope bool delegate(float x) done)
        {
            pair.key(0, key);
            while (!done(pair.connections[0].client.world.own.shown.x))
                run(1);
            pair.key(0, key, false);
            run(40);
        }
        /// What this window covers of these points in the world. The rows of the screen are read every 8 pixels.
        void isFree(Spot.Kind kind, string what, scope const Vec3[] points)
        {
            auto box = Vec4(float.infinity, float.infinity, 0, 0);
            for (int x = 0; x < size[0]; x += 8)
                for (int y = 0; y < size[1]; y += 8)
                    if (window.display.spotAt(x, y).kind == kind)
                        box = Vec4(min(box.x, x), min(box.y, y), max(box.z, x), max(box.w, y));
            assert(box.z - box.x > 0.1f * size[1] && box.x > 0 && box.y > 0 && box.z < size[0] - 8 && box.w < size[1] - 8, text(size, " ", what, " ", box));
            assert((box.z - box.x) * (box.w - box.y) < 0.15f * size[0] * size[1], text(size, " ", what, " ", box));
            foreach (at; points)
            {
                const seen = frame.camera.projection(ratio) * Vec4(at.x, at.y, at.z, 1);
                const x = (seen.x / seen.w + 1) / 2 * size[0], y = (1 - seen.y / seen.w) / 2 * size[1];
                assert(seen.w < 0.2f || !(x > box.x && x < box.z && y > box.y && y < box.w), text(size, " ", what, " ", box, " ", at, " ", x, " ", y));
            }
        }
        Vec3[] pointsOf(Vec3 feet, float way)
        {
            Vec3[] all;
            foreach (height; [0.1f, 1, 1.7f])
                all ~= feet + Vec3(0, 0, height);
            foreach (yards; 5 .. 25)
                if (way)
                    all ~= feet + Vec3(way * yards, 0, 0.5f);
            return all;
        }
        run(30);
        walk(Key.w, x => x > -33.5f);
        foreach (id, ref one; pair.connections[0].client.world.units)
            if (one.name == "Akari")
                pair.connections[0].send(Talk(id));
        Vec3 akari;
        foreach (i, known; pair.connections[0].view.names)
            if (known == "Akari")
                akari = pair.connections[0].view.world.units[i].body_.position;
        run(180);
        assert(window.screen.talk.name == "Akari");
        isFree(Spot.Kind.talk, "talk", pointsOf(akari, 0) ~ pointsOf(pair.connections[0].client.world.own.shown, 1));
        pair.key(0, Key.escape);
        pair.key(0, Key.escape, false);
        window.play.actions.controls.facing = PI;
        walk(Key.w, x => x < -50);
        assert(window.display.windows.paper.isOpen);
        isFree(Spot.Kind.paper, "paper", pointsOf(pair.connections[0].client.world.own.shown, -1));
    }
}
