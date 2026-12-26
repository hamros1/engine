/// Two windows write to each other with real keys: in the village and in a match, over a good line and a bad one.
module engine.apps.studio.test.chatting;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.chat.window : ChatWindow;
import engine.client.view.fighter : Side;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.defs : ClassId;
import engine.protocol.party : AnswerQuestion;
import engine.protocol.social : RelationKind;
import engine.scene.frame : Fill, Frame;
import std.algorithm : canFind, count;
import std.conv : text;

package final class Talkers
{
    Pair pair;

    this(bool slow, Yard yard, ClassId[] others = null)
    {
        const content = Content.named("../..", "free");
        const looks = content.load!LookTables;
        const scene = content.load!SceneryTables;
        auto meshes = new Meshes(content.files);
        Side[] bodies;
        foreach (ref row; scene.bodies)
            bodies ~= Side(assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init), row.class_, barOf(looks, row.class_), row.look, row.stance);
        pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", bodies, yard: yard, others: others);
        fit(0);
        fit(1);
        run(60);
    }

    /// A window that has just come has no letters yet.
    void fit(size_t who)
    {
        const looks = Content.named("../..", "free").load!LookTables;
        pair.windows[who].display.resize(1600, 900, testFonts(looks));
    }

    void run(int steps)
    {
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            foreach (one; pair.standing)
                one.attend();
            Frame frame;
            foreach (window; pair.windows)
            {
                window.show(frame, null, 16f / 9);
                window.over(frame.camera.projection(16f / 9));
            }
        }
    }

    ChatWindow chat(size_t who)
    {
        return pair.windows[who].display.windows.chat;
    }

    /// As a keyboard gives it: the key, and the letter that it writes.
    void tap(size_t who, Key key, string letters = null)
    {
        pair.key(who, key);
        foreach (dchar letter; letters)
        {
            InputEvent event = {kind: InputEvent.Kind.text, letter: letter};
            pair.windows[who].handle(event);
        }
        pair.key(who, key, false);
    }

    void writes(size_t who, string line)
    {
        const enter = [cast(char) 13].idup;
        tap(who, Key.enter, enter);
        tap(who, Key.a, line);
        tap(who, Key.enter, enter);
        run(60);
    }

    bool reads(size_t who, string line)
    {
        return chat(who).all.canFind(line);
    }

    /// In the window with friends, on the first button that says so.
    void presses(size_t who, string label)
    {
        auto display = pair.windows[who].display;
        const at = display.middleOf(label);
        assert(at[0] > 0, label);
        foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: MouseButton.left, x: at[0], y: at[1]};
            pair.windows[who].handle(event);
        }
        run(60);
    }

    RelationKind kind(size_t who, string name)
    {
        auto others = pair.connections[who].client.others;
        return name in others ? others[name].kind : RelationKind.none;
    }
}

unittest // What is said stands in both windows and over the head of whoever said it. The keys that write it do nothing else.
{
    foreach (slow; [false, true])
        foreach (yard; [Yard.lived, Yard.none])
        {
            auto t = new Talkers(slow, yard);
            const before = t.pair.windows[0].feet(t.pair.connections[0].view.own);
            t.tap(0, Key.enter);
            foreach (key; [Key.w, Key.digit1, Key.n, Key.space])
                t.tap(0, key, "x");
            assert(t.chat(0).writing.isOpen && t.chat(0).writing.field.text == "xxxx");
            t.run(30);
            assert(t.pair.windows[0].feet(t.pair.connections[0].view.own) == before && !t.pair.windows[0].display.talents.isOpen);
            t.tap(0, Key.escape);
            assert(!t.chat(0).writing.isOpen);

            t.writes(0, "Hej på dig");
            assert(t.reads(0, "First says: Hej på dig") && t.reads(1, "First says: Hej på dig"), text(slow, yard, t.chat(0).all, t.chat(1).all));
            foreach (i; 0 .. 2)
            {
                auto view = t.pair.connections[i].view;
                const who = view.local(t.pair.connections[0].client.world.area.you);
                assert(t.pair.windows[i].display.windows.bubbles.over(who.value) == "Hej på dig");
            }
            t.run(300);                                     // 1 s and three half ones for the speaker, 2 s and three times 0.75 for the other
            foreach (i; 0 .. 2)
                assert(!t.pair.windows[i].display.windows.bubbles.over(t.pair.connections[i].view.local(t.pair.connections[0].client.world.area.you).value).length);
            t.writes(1, "/y RUN");
            assert(t.reads(0, "Second yells: RUN"));
            t.writes(1, "/dance");
            assert(t.reads(1, "There is no such command.") && !t.chat(0).all.canFind!(line => line.canFind("dance")));
        }
}

unittest // From asking to ignoring, with the window for it. A new login knows the same.
{
    foreach (slow; [false, true])
    {
        auto t = new Talkers(slow, Yard.lived);
        t.writes(0, "/friend second");
        assert(t.reads(0, "You have asked Second to be your friend.") && t.reads(1, "First wants to be your friend. Write /friend First to accept."));
        t.pair.windows[1].display.togglePeople();
        t.run(2);
        t.presses(1, "Accept");
        assert(t.kind(0, "Second") == RelationKind.friend && t.kind(1, "First") == RelationKind.friend && t.reads(0, "Second added to friends."));

        t.presses(1, "Whisper");
        assert(t.chat(1).writing.isOpen && t.chat(1).writing.to == "First");
        t.tap(1, Key.a, "ses?");
        t.tap(1, Key.enter);
        t.run(60);
        assert(t.reads(0, "Second whispers: ses?") && t.reads(1, "To First: ses?"));
        t.writes(0, "/r ja");
        assert(t.reads(1, "First whispers: ja"));

        t.writes(1, "/ignore first");
        assert(t.reads(1, "First is now being ignored.") && t.kind(1, "First") == RelationKind.ignored && t.kind(0, "Second") == RelationKind.none);
        t.writes(0, "/s hallå");
        t.writes(0, "/w second hallå");
        assert(t.reads(0, "First says: hallå") && t.reads(0, "Second is ignoring you."));
        assert(!t.chat(1).all.canFind!(line => line.canFind("hallå")));

        t.pair.reconnect(1);
        t.fit(1);
        t.run(60);
        assert(t.kind(1, "First") == RelationKind.ignored);
        t.pair.windows[1].display.togglePeople();
        t.run(2);
        t.presses(1, "Allow");
        t.writes(0, "/s igen");
        assert(t.reads(1, "First says: igen"));
    }
}

unittest // Add friend asks the player who is the target, as WoW's button does. Without one, or for a friend, it begins the command
{
    auto t = new Talkers(false, Yard.lived);
    auto one = t.pair.windows[0], view = t.pair.connections[0].view;
    one.display.togglePeople();
    t.run(2);
    t.presses(0, "Add friend");
    assert(t.chat(0).writing.field.text == "/friend " && t.kind(0, "Second") == RelationKind.none);
    t.tap(0, Key.escape);
    one.play.targeting.select(view.local(t.pair.connections[1].client.world.area.you));
    t.run(2);
    t.presses(0, "Add friend");
    assert(!t.chat(0).writing.isOpen && t.kind(0, "Second") == RelationKind.asked && t.reads(1, "First wants to be your friend. Write /friend First to accept."));
    t.writes(1, "/friend first");
    t.presses(0, "Add friend");
    assert(t.kind(0, "Second") == RelationKind.friend && t.chat(0).writing.field.text == "/friend ");
}

unittest // A friend who is here can be visited with a button, which does what /visit does. Nobody is invited who is in the party already, and both read that somebody joined
{
    auto t = new Talkers(false, Yard.lived);
    t.writes(0, "/friend second");
    t.writes(1, "/friend first");
    t.pair.windows[0].display.togglePeople();
    t.run(2);
    float[2] at(string label) { t.run(2); return t.pair.windows[0].display.middleOf(label); }
    assert(at("Visit")[0] > 0 && at("Invite")[0] > 0);
    t.writes(0, "/invite second");
    t.pair.connections[1].send(AnswerQuestion(t.pair.connections[1].client.together.latest, true));
    t.run(60);
    assert(at("Visit")[0] > 0 && at("Invite")[0] < 0);
    assert(t.reads(0, "Second joins the party.") && t.reads(1, "Second joins the party."), text(t.chat(1).all));
    t.presses(0, "Visit");
    t.run(60);
    assert(t.pair.windows[0].display.errorShown == "This world is not open to you", t.pair.windows[0].display.errorShown);      // the same answer as to /visit
}

unittest // 255 letters without a space make a bubble no wider than any other, one letter has room for its tail, and the screen for keys keeps its letters
{
    import engine.apps.studio.test.keys : toKeys;
    import std.array : replicate;

    auto t = new Talkers(false, Yard.lived);
    auto display = t.pair.windows[0].display;
    const who = t.pair.connections[0].view.local(t.pair.connections[1].client.world.area.you).value;
    float widthOf(string line)
    {
        t.writes(1, line);
        return display.windows.bubbles.widthOf(who);
    }
    const some = widthOf("i"), widest = widthOf("W".replicate(255));
    assert(some >= 36 && widest > some && widest < 300, text(some, " ", widest));

    t.tap(0, Key.enter);
    t.tap(0, Key.x, "x");
    display.openMenu();
    t.run(2);
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: toKeys[0], y: toKeys[1]};
        t.pair.windows[0].handle(event);
    }
    t.run(2);
    t.tap(0, Key.k, "k");
    assert(t.chat(0).writing.isOpen && t.chat(0).writing.field.text == "x");
}
