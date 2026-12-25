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
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4;
import engine.game.unit : UnitId;
import engine.protocol.matches : SeekMatch;
import engine.protocol.party : Question, QuestionKind;
import engine.protocol.worlds : BuildRefusal, BuildRefused, VisitWorld;
import engine.scene.flat : DrawList, FlatVertex;
import engine.scene.frame : Frame;
import std.algorithm : canFind, max, min;
import std.conv : text;
import std.math : abs, round;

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
    t.run(80);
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

/// So many units from the lower edge does the group begin.
private float begins(Table t, int high) { return (high - middle(t, "talents")[1]) / (high / 768f * 0.9f) - 14; }

unittest // It lies on no frame, whoever is selected, and does not move for them. In 16:10 the middle is 682.7 units from the edge, so it would begin at 582.7, where the icons
         // beside a frame lie from 576 to 657 and up to 125 high: it stands 3 over them, at 128. At 1600 by 900 and 3440 by 1440 it stays in the corner, at 10
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1600, 1000], [1600, 900], [3440, 1440], [1280, 720], [1024, 768], [1280, 1024], [1500, 1000]])
    {
        t.display.resize(size[0], size[1], testFonts(looks));
        t.fight.play.targeting.target = UnitId.init;
        t.run(30);
        const at = middle(t, "talents"), low = t.begins(size[1]);
        if (size == [1600, 1000])
            assert(abs(low - 128) < 1.1f, text(low));
        else if (size == [1600, 900] || size == [3440, 1440])
            assert(abs(low - 10) < 1.1f, text(size, low));
        t.fight.play.targeting.target = UnitId(2);          // a friend
        t.run(30);
        assert(t.fight.screen.hasTarget && middle(t, "talents") == at, text(size));
        float[2][] frame;                                   // every point of it that takes a click while the group is far away
        t.display.loadPlaces("smallButtons = -10, 500\n");
        t.run(2);
        for (float y = size[1] / 2; y < size[1]; y += 6)
            for (float x = size[0] / 2; x < size[0]; x += 6)
                if (t.display.spotAt(x, y).kind == Spot.Kind.frame)
                    frame ~= [x, y];
        t.display.loadPlaces("smallButtons = -10, 10\n");
        t.run(2);
        assert(frame.length > 100 && middle(t, "talents") == at, text(size, frame.length));
        foreach (point; frame)
            assert(t.display.spotAt(point[0], point[1]).kind == Spot.Kind.frame, text(size, point));
        t.click(at);                                        // and each can still be clicked
        assert(t.display.windows.small.looksPressed("talents"));
        t.click(at);
        assert(!t.display.windows.small.looksPressed("talents"));
        t.click(middle(t, "bags"));
        t.run(2);
        assert(t.display.windows.small.looksPressed("bags"));
        t.click(middle(t, "bags"));                         // its window does not lie on it
        t.run(1);
        assert(!t.display.windows.small.looksPressed("bags"), text(size));
    }
}

unittest // A double click on the door goes one way, however far apart the two are within a second, over a good line and a bad one, and reaches nothing else
{
    foreach (slow; [false, true])
    {
        auto t = new Table(slow, yard: Yard.gated, sides: everyBody);
        auto one = t.pair.connections[0];
        t.run(80);
        bool away;
        foreach (gap; [1, 4, 9, 15, 22, 30, 45, 55])
        {
            const at = middle(t, "door");
            t.click(at);
            t.run(gap);
            foreach (down; [true, false])
            {
                InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp, button: MouseButton.left, x: at[0], y: at[1]};
                t.fight.handle(event);
            }
            t.run(130);
            away = !away;
            assert(one.worlds.isThere == away && !t.fight.screen.hasTarget && !t.display.closeWindows(), text(slow, gap));
        }
    }
}

unittest // The door is shut for 1 s after an arrival, 60 pictures, and open after
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto one = t.pair.connections[0];
    t.run(80);
    t.click(middle(t, "door"));
    uint waited;
    for (; !one.worlds.isThere; waited++)
        t.run(1);
    t.run(50);
    t.click(middle(t, "door"));
    t.run(60);
    assert(one.worlds.isThere && waited < 60);
    t.click(middle(t, "door"));
    t.run(60);
    assert(!one.worlds.isThere);
}

unittest // Whoever was refused is still where they were, and the door still leads there: a friend that there is not, and a server that cannot save
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto one = t.pair.connections[0];
    t.run(80);
    one.send(VisitWorld("Nobody"));
    t.run(30);
    assert(t.display.errorShown == "This world is not open to you", t.display.errorShown);
    assert(!one.worlds.isThere && !t.display.menu.mayGoHome && t.display.menu.mayEnterWorld);
    one.client.on(BuildRefused(0, BuildRefusal.cannotSave));
    t.run(2);
    assert(!one.worlds.isThere && tip(t, "door") == "Go to your own world" && t.display.errorShown == "The world can not be saved right now");
    one.client.on(BuildRefused(0, BuildRefusal.full));
    t.run(2);
    assert(t.display.errorShown == "Too many people are there");
    t.click(middle(t, "door"));
    t.run(60);
    assert(one.worlds.isThere && one.worlds.site.owns);
}

unittest // The server goes on looking for a match while they go through the door and back, and the button says so
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto one = t.pair.connections[0];
    t.run(80);
    one.send(SeekMatch(true, 1, 2));
    t.run(20);
    assert(t.fight.screen.seek.on && t.fight.screen.seek.size == 2);
    foreach (_; 0 .. 2)
    {
        t.click(middle(t, "door"));
        t.run(130);
        assert(t.fight.screen.seek.there && t.fight.screen.seek.on && t.fight.screen.seek.size == 2);
    }
    one.send(SeekMatch(false));
    t.run(20);
    assert(!t.fight.screen.seek.on);
}

unittest // At all three sizes they are clear of the target's frame, which ends 426 + 142 units right of the middle, and of the second bar, which ends 274 below it
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.display.menu.secondBar = true;                       // so there is no room over the frame, and the group stays in the corner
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
    t.display.loadPlaces("smallButtons = -2, 240\n");     // from -10 and 10: 8 to the right and 230 up
    t.run(3);
    const now = middle(t, "bags");
    assert(abs(now[0] - before[0] - 8 * unit) < 1.1f && abs(before[1] - now[1] - 230 * unit) < 1.1f, text(before, now));
}

unittest // What somebody asks lies over the menu and every window: a strip of 366.6 by 68.64 units, 78 below the top. All of it takes its clicks, and it is painted after all else.
         // Whoever asks later is seen, and a click in the first 0.4 s after that answers nothing
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto together = &t.pair.connections[0].client.together;
    t.run(80);
    foreach (window; ["", "spellbook", "talents", "people", "shows", "menu"])
    {
        if (window == "menu")
            t.display.openMenu();
        else if (window.length)
            t.click(middle(t, window));
        const number = 900 + cast(uint) window.length * 10;
        together.ask(Question(number, QuestionKind.party, "Bo", 60));
        t.run(3);
        const box = t.display.asks;
        assert(abs(box.z - box.x - 366.6f * unit) < 1.1f && abs(box.y - 78 * unit) < 1.1f, text(window, box));
        foreach (i; 1 .. 40)
            foreach (j; 1 .. 8)
                assert(t.display.spotAt(box.x + (box.z - box.x) * i / 40, box.y + (box.w - box.y) * j / 8).kind == Spot.Kind.question, text(window, " ", i, " ", j));
        const list = t.fight.over(Mat4.init);
        assert(list.menuQuads <= list.askQuads && list.askQuads < list.quads.length && list.askTriangles < list.triangles.length, window);
        foreach (ref quad; list.quads[list.askQuads .. $])
            assert(quad.place.x >= box.x && quad.place.z <= box.z && quad.place.y >= box.y && quad.place.w <= box.w, window);
        const float[2] no = [(box.x + box.z) / 2 + 52 * unit, box.w - 24.5f * unit];
        together.ask(Question(number + 1, QuestionKind.duel, "Eva", 60));
        t.run(20);                                          // a third of a second
        assert(t.fight.screen.question.words.canFind("Eva"));
        t.click(no);
        assert(t.fight.screen.question.words.canFind("Eva"), window);
        t.run(20);
        t.click(no);
        t.run(20);
        assert(t.fight.screen.question.words.canFind("Bo"), window);
        t.run(20);
        t.click(no);
        t.run(20);
        assert(!t.fight.screen.question.words.length, window);
        t.display.closeWindows();
        t.run(2);
    }
}

unittest // Words that are too long for one line of 330 units take more, and the paper grows by them: its buttons stay 14 over its lower edge
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto together = &t.pair.connections[0].client.together;
    t.run(80);
    float high(string name)
    {
        together.ask(Question(77, QuestionKind.party, name, 60));
        t.run(30);
        const box = t.display.asks;
        t.fight.over(Mat4.init);
        const float[2] no = [(box.x + box.z) / 2 + 52 * unit, box.w - 24.5f * unit];
        t.click(no);
        t.run(20);
        assert(!t.fight.screen.question.words.length, name);
        return (box.w - box.y) / unit;
    }
    enum string long_ = "Wwwwwwwwwwww of Wwwwwwwwwwww of ";
    const one = high("Bo"), two = high(long_ ~ long_), more = high(long_ ~ long_ ~ long_ ~ long_);
    const line = two - one, lines = (more - one) / line;
    assert(abs(one - 68.64f) < 1 && line > 9 && line < 20 && lines > 1.9f && abs(lines - round(lines)) < 0.1f, text(one, " ", two, " ", more));
}

unittest // Over a picture that covers the whole interface only the question is left, and only it takes a click
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.run(80);
    const bags = middle(t, "bags");
    const FlatVertex[3] paint;
    auto below = DrawList(null, paint);
    assert(t.display.drawQuestion(below).triangles.length == 3);
    assert(t.display.spotAt(bags[0], bags[1]).kind == Spot.Kind.none);
    t.pair.connections[0].client.together.ask(Question(77, QuestionKind.party, "Bo", 60));
    t.run(30);
    const list = t.display.drawQuestion(below);
    assert(list.askTriangles == 3 && list.triangles.length > 3 && list.askQuads == 0 && list.quads.length);
    const box = t.display.asks;
    assert(t.display.spotAt((box.x + box.z) / 2 + 52 * unit, box.w - 24.5f * unit).kind == Spot.Kind.question && t.display.spotAt(bags[0], bags[1]).kind == Spot.Kind.none);
}

unittest // A click on the paper beside its buttons, on one of them in the first 0.4 s, or on the ground of a window does nothing: it once opened the talents and closed the window
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.run(80);
    foreach (name; ["people", "shows"])
    {
        t.click(middle(t, name));
        t.pair.connections[0].client.together.ask(Question(77, QuestionKind.party, "Bo", 60));
        t.run(3);
        const box = t.display.asks;
        const float[2] no = [(box.x + box.z) / 2 + 52 * unit, box.w - 24.5f * unit], paper = [box.x + 30 * unit, box.w - 24.5f * unit];
        t.click(no);
        t.run(30);
        t.click(paper);
        t.run(5);
        assert(t.fight.screen.question.words.length && t.display.windows.small.looksPressed(name) && !t.display.windows.small.looksPressed("talents"), name);
        t.click(no);
        t.run(5);
        float[2][] ground;                                  // of the window, wherever no part of it does something
        foreach (i; 0 .. 80)
            foreach (j; 0 .. 45)
            {
                const spot = t.display.spotAt(i * 20, j * 20);
                if (spot.kind != Spot.Kind.none && spot.slot == size_t.max)
                    ground ~= [i * 20f, j * 20f];
            }
        assert(ground.length > 10, name);
        t.click(ground[$ / 2]);
        t.run(5);
        assert(t.display.windows.small.looksPressed(name) && !t.display.windows.small.looksPressed("talents"), name);
        t.display.closeWindows();
        t.run(5);
    }
}

unittest // Yes that was pressed for one question and let go over the next one answers nothing, however long it was held
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    auto together = &t.pair.connections[0].client.together;
    t.run(80);
    together.ask(Question(77, QuestionKind.party, "Bo", 60));
    t.run(30);
    const box = t.display.asks;
    void send(InputEvent.Kind kind)
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: (box.x + box.z) / 2 - 52 * unit, y: box.w - 24.5f * unit};
        t.fight.handle(event);
    }
    send(InputEvent.Kind.buttonDown);
    together.ask(Question(78, QuestionKind.duel, "Eva", 60));
    t.run(120);
    send(InputEvent.Kind.buttonUp);
    t.run(5);
    assert(t.fight.screen.question.words.canFind("Eva") && t.fight.screen.question.more);
    send(InputEvent.Kind.buttonDown);
    send(InputEvent.Kind.buttonUp);
    t.run(5);
    assert(t.fight.screen.question.words.canFind("Bo") && !t.fight.screen.question.more);
}

unittest // The red words of the fight stand below what somebody asks: 14 units under the paper, which ends at 78 + 68.64
{
    auto t = new Table(false, yard: Yard.gated, sides: everyBody);
    t.run(80);
    float[2] reach()        // of the red letters, in units from the upper edge
    {
        t.display.error("Out of range");
        t.run(1);
        float top = float.infinity, foot = 0;
        const red = t.display.colour("error");
        foreach (ref quad; t.fight.over(Mat4.init).quads)
            if (quad.colour.x == red.x && quad.colour.y == red.y && quad.colour.z == red.z && quad.place.x > 700 && quad.place.z < 900)
            {
                top = min(top, quad.place.y / unit);
                foot = max(foot, quad.place.w / unit);
            }
        return [top, foot];
    }
    const free = reach();
    assert(free[0] > 115 && free[1] < 145, text(free));
    t.pair.connections[0].client.together.ask(Question(77, QuestionKind.party, "Bo", 60));
    t.run(3);
    const asked = reach();
    assert(asked[0] > 78 + 68.64f && asked[1] < 78 + 68.64f + 40, text(asked));
}
