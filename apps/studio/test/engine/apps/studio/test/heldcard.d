/// What tells a player that they are held: the card alone, which opens with a flash. On the real rows, through the windows of two players and in three sizes of window.
module engine.apps.studio.test.heldcard;

import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.longcontrol : all, prison, sleep, swallow;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.core.math : Mat4, Vec3;
import engine.game.defs : SpellId;
import engine.game.launch : trigger;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList, FlatVertex;
import engine.scene.frame : Frame;
import engine.uimodel.views : HeldView, QuestionView, ScreenView;
import std.algorithm : any, filter, map, max, maxElement, minElement;
import std.array : array;
import std.conv : text;

private enum breakFree = SpellId(93);

/// How strong the white is that lies over the card, 0 for none.
private float whiteIn(const DrawList list)
{
    float most = 0;
    foreach (ref corner; list.triangles)
        if (corner.colour.x == 1 && corner.colour.y == 1 && corner.colour.z == 1)
            most = max(most, corner.colour.w);
    return most;
}

/// The one who is held sits in the second window, a caster who knows Break Free.
private struct Seat
{
    Table table;
    World server;
    uint flashes, lit;              /// how often the card began to flash, and in how many pictures one saw it
    bool[string] said, others;      /// what swept over the screen of the one who is held, and of the one who did it
    private float before = 0;

    this(bool delayed)
    {
        table = new Table(delayed, 12, turned: true);
        const rows = Content.named("../..", "free").load!LookTables;
        table.pair.windows[1].display.resize(1600, 900, testFonts(rows));
        server = cast(World) table.pair.matches.stateOf(table.pair.connections[0].client.welcome.session);
        run(30);
        flashes = lit = 0;
    }

    void put(SpellId spell, UnitId by = UnitId(1), UnitId whom = UnitId(2)) { trigger(server, server.unit(by), spell, whom); }

    HeldView card() { return table.pair.windows[1].screen.held; }

    void run(uint steps)
    {
        foreach (_; 0 .. steps)
        {
            table.pair.run(1);
            auto window = table.pair.windows[1];
            Frame frame;
            window.show(frame, null, 16f / 9);
            const white = whiteIn(window.over(Mat4.init));
            flashes += white > before;
            lit += white > 0;
            before = white;
            if (window.display.banner.shown.length)
                said[window.display.banner.shown] = true;
            if (table.pair.windows[0].display.banner.shown.length)
                others[table.pair.windows[0].display.banner.shown] = true;
        }
    }
}

unittest // Each of the four: nothing sweeps over the screen of whoever is held, the card flashes once, for 0.3 s or 18 pictures, and whoever did it reads the name as before
{
    foreach (delayed; [false, true])
        foreach (i, spell; all)
        {
            auto seat = Seat(delayed);
            seat.put(spell);
            seat.run(120);
            const name = ["Sleep", "Swallow", "Blackout", "Stone Prison"][i];
            assert(seat.card.title == name && !seat.said.length, text(name, seat.said));
            assert(seat.flashes == 1 && seat.lit >= 17 && seat.lit <= 19, text(name, delayed, " ", seat.flashes, " ", seat.lit));
            assert(seat.others.keys == [name], text(seat.others));
        }
}

unittest // One after the other, also twice the same: each opens with its own flash. A shorter one beside the first changes nothing on the card
{
    auto seat = Seat(false);
    seat.put(sleep);
    seat.run(600);                          // 8 s and 2 more
    assert(!seat.card.title.length && seat.flashes == 1);
    seat.put(sleep);                        // half as long
    seat.run(30);
    assert(seat.card.title == "Sleep" && seat.flashes == 2, text(seat.flashes));
    seat.put(prison);                       // a quarter of 5 s
    seat.run(30);
    assert(seat.card.title == "Sleep" && seat.flashes == 2, text(seat.card, seat.flashes));
    seat.run(600);
    assert(!seat.card.title.length && seat.flashes == 2 && !seat.said.length);
}

unittest // A way out ends it: the card goes at once and with it the flash, nothing sweeps over the screen, and whoever did it sees the name break. The next one flashes again
{
    foreach (delayed; [false, true])
    {
        auto seat = Seat(delayed);
        seat.put(prison);
        seat.run(delayed ? 20 : 8);
        assert(seat.card.title == "Stone Prison" && seat.before > 0);
        seat.others = null;
        seat.put(breakFree, UnitId(2));
        seat.run(delayed ? 30 : 8);
        assert(!seat.card.title.length && seat.before == 0 && !seat.said.length, text(seat.card, seat.before, seat.said));
        assert(seat.others.keys == ["Stone Prison"]);
        seat.put(swallow);
        seat.run(60);
        assert(seat.card.title == "Swallow" && seat.flashes == 2 && !seat.said.length, text(seat.flashes));
    }
}

unittest // A question and the card at once: each has its own place in every window, and the question does not make the card flash anew
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    static immutable float[2][3] windows = [[3440, 1440], [1600, 900], [1280, 720]];
    foreach (size; windows)
    {
        float[2][2] reach;
        foreach (asks; [false, true])
        {
            auto hud = hudOf(rows, content);
            hud.resize(size[0], size[1], testFonts(rows));
            ScreenView view;
            hud.show(view, 0);
            const bare = hud.draw(Mat4.init, unit => Vec3.init).triangles.dup;
            if (asks)
                view.question = QuestionView(3, "Somebody with a long name invites you to a group.", 0.5f, ["Accept", "Refuse"]);
            else
                view.held = HeldView("Stone Prison", "A way out or a friend ends it. No damage, no healing.", 300, 1, 5, 40);
            foreach (_; 0 .. 2)             // the places are those of the last layout
            {
                hud.show(view, 0);
                hud.draw(Mat4.init, unit => Vec3.init);
            }
            const own = hud.draw(Mat4.init, unit => Vec3.init).triangles.filter!(corner => !bare.any!(old => old.place == corner.place)).array;
            assert(own.length);
            reach[asks] = [own.map!(corner => corner.place.y).minElement, own.map!(corner => corner.place.y).maxElement];
            assert(own.map!(corner => corner.place.x).minElement > 0 && own.map!(corner => corner.place.x).maxElement < size[0]);
            if (asks)
                continue;
            hud.show(view, 0.1f);           // a third of the flash is over
            assert(whiteIn(hud.draw(Mat4.init, unit => Vec3.init)) > 0.59f && whiteIn(hud.draw(Mat4.init, unit => Vec3.init)) < 0.61f);
            hud.show(view, 0.21f);
            assert(whiteIn(hud.draw(Mat4.init, unit => Vec3.init)) == 0);
            view.question = QuestionView(4, "Leave the mission?", 1, ["Leave", "Stay"]);
            hud.show(view, 0);
            assert(whiteIn(hud.draw(Mat4.init, unit => Vec3.init)) == 0);
        }
        assert(reach[1][1] < 0.5f * size[1] && reach[0][0] > 0.7f * size[1] && reach[0][1] < size[1], text(size, reach));
    }
}
