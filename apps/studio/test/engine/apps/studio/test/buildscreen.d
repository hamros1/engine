/// The windows of the tool on the real rows, with a mouse and keys: what is there at first, blueprints, guests, and being called away. And two who build and talk.
module engine.apps.studio.test.buildscreen;

import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.clicks : says;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.builder : Builder;
import engine.client.builder.drawing : Draws;
import engine.client.builder.rows : BuildRows;
import engine.client.builder.served : BuildWish, ServedSite;
import engine.client.hud : Hud;
import engine.client.input.bindings : Chord;
import engine.client.worldnews : WorldNews;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Quat, Vec3;
import engine.core.placing : NumberedPiece, Piece, placingOf, positionOf;
import engine.game.mapdata : buildCollision, MapTables;
import engine.protocol.worlds;
import engine.scene.frame : Camera;
import std.algorithm : canFind;
import std.conv : text;
import std.math : PI;

package Builder builderOn(Hud hud, ServedSite site)
{
    const place = Content.named("../..", "free").at("inner_world");
    const rows = place.load!BuildRows;
    site.makeRoom(rows.rules[0].blueprints);
    return new Builder(hud.building, rows, site, buildCollision(place.load!MapTables), &hud.colour, (key) => key.mouse.length ? key.mouse : hud.bindings.label(Chord(key.key)));
}

private struct Desk
{
    BuildWish[]* sent;
    ServedSite site;
    Builder builder;

    /// In a world of one's own with two walls in it, and Akari may build there.
    static Desk open()
    {
        auto sent = (new BuildWish[][1]).ptr;
        const content = Content.named("../..", "free");
        const looks = content.load!LookTables;
        auto hud = hudOf(looks, content);
        hud.resize(1600, 900, testFonts(looks));
        auto site = new ServedSite((wish) { *sent ~= wish; });
        Desk desk = {sent, site, builderOn(hud, site)};
        desk.enter();
        desk.builder.advance(0.01f, [1600, 900]);
        desk.builder.open(Camera(Vec3(0, -14, 9), 1.57f, -0.55f), Vec3(0, -14, 9));
        desk.show();
        return desk;
    }

    void enter()
    {
        site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.own, 1, 2, 1500)));
        site.hear(WorldNews(WorldPieces(true, [NumberedPiece(1, Piece(6)), NumberedPiece(2, Piece(6))])));
        site.hear(WorldNews(WorldRights(WorldRight.own, WhoVisits.friends, [NamedRight("Akari", WorldRight.build)], [GuestName("Akari")])));
    }

    void show()
    {
        builder.advance(0.01f, [1600, 900]);
        builder.draw();
    }

    void key(Key key, bool down = true)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        builder.takes(event);
    }

    void click(string what, size_t cell = 0)
    {
        const at = builder.window.middleOf(what, cell);
        foreach (kind; [InputEvent.Kind.pointer, InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: MouseButton.left, x: at[0], y: at[1]};
            builder.takes(event);
            show();
        }
    }

    void type(string line)
    {
        foreach (dchar letter; line)
        {
            InputEvent event = {kind: InputEvent.Kind.text, letter: letter};
            builder.takes(event);
        }
        show();
    }

    /// As the server would answer.
    void keeps(ubyte place, const Piece[] pieces) { site.hear(WorldNews(Blueprints(place, "Gate", pieces.dup))); }
}

unittest // At first one line says what to do, and the tools for chosen things are not there. With a thing in the hand the line is another one, and after placing it is chosen
{
    auto desk = Desk.open;
    assert(desk.builder.window.advised == "Pick a thing, or click one that stands there", desk.builder.window.advised);
    assert(!desk.builder.window.covers(desk.builder.window.middleOf("copy")) && desk.builder.window.covers(desk.builder.window.middleOf("undo")));
    desk.click("cell", 3);
    assert(desk.builder.tool.holds && desk.builder.window.advised != "Pick a thing, or click one that stands there");
    foreach (kind; [InputEvent.Kind.pointer, InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: 700, y: 500};
        desk.builder.takes(event);
        desk.show();
    }
    assert(!desk.builder.tool.holds && desk.builder.tool.chosen.length == 1 && desk.site.pieces.length == 3);
    assert(desk.builder.window.covers(desk.builder.window.middleOf("copy")));
}

unittest // The button Line, a wall from the window, and a stroke: pale things and their number beside the pointer, and one wish when the hand lets go. Control and the wheel move no view
{
    auto desk = Desk.open;
    void mouse(InputEvent.Kind kind, float x, float y, float wheel = 0)
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: x, y: kind == InputEvent.Kind.wheel ? wheel : y};
        desk.builder.takes(event);
        desk.show();
    }
    desk.click("line");
    assert(desk.builder.window.noted is null);
    const rows = Content.named("../..", "free").at("inner_world").load!BuildRows;
    foreach (ref look; rows.thingLooks)
        if (look.title == "Wall")
            desk.builder.drawing.picks(look.thing.value);
    desk.show();
    assert(desk.builder.window.advised == "A row along your stroke", desk.builder.window.advised);     // the hand is still on the button
    mouse(InputEvent.Kind.pointer, 500, 640);
    assert(desk.builder.window.advised == "Draw where they shall stand. Let go, and they rise", desk.builder.window.advised);
    mouse(InputEvent.Kind.buttonDown, 500, 640);
    foreach (i; 0 .. 20)
        mouse(InputEvent.Kind.pointer, 500 + i * 40, 640);
    const many = desk.builder.drawing.pale.length;
    // The ground is 13.5 yards away there, and the picture 19.4 wide: 760 of 1600 are 9.2 yards, two walls of 4. A post more than walls
    assert(many == 5 && many % 2 == 1 && desk.builder.window.noted == text(many / 2, " walls, ", many / 2 + 1, " posts"), desk.builder.window.noted);
    const at = desk.builder.camera.position;
    mouse(InputEvent.Kind.wheel, 0, 0, -4);
    assert(desk.builder.camera.position == at && desk.builder.drawing.pale.length < many && !desk.sent.length);
    mouse(InputEvent.Kind.wheel, 0, 0, 4);
    mouse(InputEvent.Kind.buttonUp, 1260, 640);
    assert(desk.sent.length == 1 && desk.site.pieces.length == 2 + many && desk.builder.window.noted is null);
    desk.key(Key.escape);
    desk.key(Key.escape);
    assert(desk.builder.isOpen && desk.builder.drawing.draws == Draws.place);
}

unittest // A click on a kept blueprint takes it although something is chosen. It goes only after two clicks on its cross, and an empty place takes what is chosen
{
    auto desk = Desk.open;
    desk.click("blueprints");
    desk.keeps(1, [Piece(6), Piece(7)]);
    desk.builder.tool.choose([1]);
    desk.show();
    desk.click("cell", 0);
    InputEvent away = {kind: InputEvent.Kind.pointer, x: 700, y: 500};
    desk.builder.takes(away);                               // from the window into the world
    desk.show();
    assert(!desk.sent.length && desk.builder.tool.holds && desk.builder.tool.ghosts.length == 2, text(*desk.sent));
    desk.key(Key.escape);
    desk.builder.tool.choose([1]);
    desk.click("cell", 1);
    assert(*desk.sent == [BuildWish(SaveBlueprint(2, "2", [1]))], text(*desk.sent));
    desk.click("away", 0);
    desk.click("cell", 5);                                  // something else in between: it is not asked any more
    desk.click("away", 0);
    assert(desk.sent.length == 2);
    desk.click("away", 0);
    assert((*desk.sent)[2] == BuildWish(SaveBlueprint(1, "", null)));
}

unittest // The owner writes a friend in small letters, and undoes what they did
{
    auto desk = Desk.open;
    desk.click("world");
    desk.click("guest");
    desk.type("akari");
    desk.click("undoGuest");
    assert(!desk.sent.length);                              // it asks once
    desk.click("undoGuest");
    desk.click("none");
    assert(*desk.sent == [BuildWish(Undo(1, "Akari")), BuildWish(SetRights(WhoVisits.friends, false, null))], text(*desk.sent));
}

unittest // The key first puts away what is chosen and then ends it. The button says Done and ends it at once
{
    auto desk = Desk.open;
    desk.builder.tool.choose([1]);
    desk.show();
    desk.key(Key.escape);
    assert(desk.builder.isOpen && !desk.builder.tool.chosen.length);
    desk.builder.tool.choose([1]);
    desk.show();
    desk.click("leave");
    assert(!desk.builder.isOpen && !desk.builder.tool.chosen.length);
}

unittest // Called away with a key held and something in the hand. Back again nothing is open, and when it is opened nothing is held and the view stands still
{
    auto desk = Desk.open;
    desk.click("cell", 3);
    desk.key(Key.leftControl);
    desk.key(Key.w);
    desk.show();
    desk.site.leave();
    desk.enter();                                           // before a picture has shown that one was away
    desk.show();
    assert(!desk.builder.isOpen);
    desk.builder.open(Camera(Vec3(0, -14, 9), 1.57f, -0.55f), Vec3(0, -14, 9));
    foreach (_; 0 .. 60)
        desk.show();
    assert(desk.builder.isOpen && !desk.builder.tool.holds && desk.builder.camera.position == Vec3(0, -14, 9));
}

unittest // Two build together with their real windows, over a good line and a bad one: they talk, one asks the other, a guest builds and the owner undoes it. Then the owner is called away
{
    foreach (slow; [false, true])
    {
        auto t = new Talkers(slow, Yard.gated);
        t.writes(0, "/friend Second");
        t.writes(1, "/friend First");
        t.writes(0, "/home");
        t.run(60);
        auto mine = t.pair.connections[0].worlds.site, theirs = t.pair.connections[1].worlds.site;
        mine.setRights(SetRights(WhoVisits.friends, false, [NamedRight("Second", WorldRight.build)]));
        t.run(60);
        t.writes(1, "/visit First");
        t.run(60);
        assert(mine.owns && theirs.mayBuild, text(slow, t.chat(1).all));
        foreach (i, site; [mine, theirs])
        {
            t.pair.windows[i].play.comesTo(builderOn(t.pair.windows[i].display, site));
            t.run(1);
            t.writes(i, "/build");
            assert(t.pair.windows[i].play.presentation.builder.isOpen, text(i, slow, t.chat(i).all, site.mayBuild));
        }
        const at = t.pair.windows[1].play.presentation.builder.camera.position;
        t.writes(1, "/s where shall the wall be?");
        assert(t.reads(0, "Second says: where shall the wall be?"), text(t.chat(0).all));
        assert(t.pair.windows[1].play.presentation.builder.camera.position == at);      // its letters are no keys of the tool
        t.writes(0, "/invite Second");
        assert(t.pair.windows[1].screen.question.words.length);
        foreach (kind; [InputEvent.Kind.pointer, InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: MouseButton.left, x: says(true)[0], y: says(true)[1]};
            t.pair.windows[1].handle(event);
        }
        t.run(60);
        assert(t.reads(0, "Second joins the party."), text(slow, t.chat(0).all));

        theirs.place([Piece(6)]);
        t.run(60);
        assert(mine.pieces.length == 1 && mine.rights.guests == [GuestName("Second")], text(mine.rights.guests));
        mine.undoOf("Second");
        t.run(60);
        assert(!mine.pieces.length && !theirs.pieces.length);

        // As main.d does it for each picture
        void follow() { t.pair.windows[0].play.comesTo(t.pair.connections[0].worlds.isThere ? t.pair.windows[0].play.presentation.builder : null); }
        auto builder = t.pair.windows[0].play.presentation.builder;
        t.pair.windows[0].display.menu.goesHome = true;
        t.run(90);
        follow();
        assert(!builder.isOpen && !t.pair.connections[0].worlds.isThere);
    }
}

unittest // With the back to a wall the view of the player goes through it, and that of the tool does not. The eyes are at 0, 0, 1.9 and look along x, and a wall is 0.25 thick
{
    auto desk = Desk.open;
    const eyes = Vec3(0, 0, 1.9f);
    Vec3 from(float away, float wall, float pitch = 0)
    {
        desk.builder.close();
        desk.site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.own, 1, wall ? 1 : 0, 1500)));
        if (wall)
            desk.site.hear(WorldNews(WorldPieces(true, [NumberedPiece(1, Piece(6, placingOf(Vec3(wall, 0, 0), Quat.around(Vec3(0, 0, 1), PI / 2), 1)))])));
        desk.show();
        Camera camera = {yaw: 0, pitch: pitch};
        camera.position = eyes - camera.forward * away;
        desk.builder.open(camera, eyes);
        assert(desk.builder.camera.yaw == 0 && desk.builder.camera.pitch == pitch);
        return desk.builder.camera.position;
    }
    assert(length(from(20, 0) - Vec3(-20, 0, 1.9f)) < 0.01f, text(from(20, 0)));              // nothing there: where it was
    assert(length(from(5, -8) - Vec3(-5, 0, 1.9f)) < 0.01f, text(from(5, -8)));
    assert(length(from(20, -8) - Vec3(-8 + 0.125f + 0.3f, 0, 1.9f)) < 0.01f, text(from(20, -8)));
    assert(length(from(5, -1) - Vec3(1, 0, 1.9f)) < 0.01f, text(from(5, -1)));      // too near: before the face
}

unittest // What is refused while nobody builds is not said when they build the next time
{
    auto desk = Desk.open;
    desk.builder.close();
    desk.site.hear(WorldNews(BuildRefused(0, BuildRefusal.notOpen)));
    desk.show();
    desk.builder.open(Camera(Vec3(0, -14, 9), 1.57f, -0.55f), Vec3(0, -14, 9));
    desk.show();
    assert(desk.builder.window.advised != "This world is not open to you", desk.builder.window.advised);
}
