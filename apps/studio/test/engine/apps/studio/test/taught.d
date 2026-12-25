/// Two friends win the forms of Narai together: the real rows, the gate, the windows and a PostgreSQL of its own. Everything is chosen, answered and put on with clicks.
/// Only the way to the places and the last blow are done by hand on the server.
module engine.apps.studio.test.taught;

import core.sync.semaphore : Semaphore;
import core.time : msecs;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.talking : everyBody, everyShadow;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.client.hud : Spot;
import engine.client.online : Online;
import engine.client.view.fighter : Side;
import engine.client.view.shadows : ShadowBody;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.log : Log;
import engine.core.math : Vec3;
import engine.game.defs : ClassId;
import engine.game.world : World;
import engine.protocol : ChooseOption, PartyAct, PartyWish, Talk;
import engine.scene.frame : AssetId, Frame;
import engine.server.characters : Characters;
import engine.server.characters.tables : Tables;
import engine.store : Address, Database;
import engine.store.testing : TestDatabase;
import engine.uimodel.views : ShowView;
import std.algorithm : canFind, count, countUntil, filter, map;
import std.array : array;
import std.conv : text;

private enum ClassId[2] roster = [ClassId(3), ClassId(4)];
private enum ulong[2] accounts = ['A', 'B'];
package enum village = 3, sealsFrom = 3;            // three places lie on the sheet, and the seals are counted after them

/// They are in the database before the first server that they see.
package void born(const Address address, Semaphore rest)
{
    auto saved = new Tables(address, Log.init);
    auto characters = new Characters(saved, 80);
    foreach (account; accounts)
        characters.load(account);
    size_t loaded, made;
    while (made < accounts.length)
    {
        foreach (account; characters.step(0))
            if (++loaded <= accounts.length)
                characters.create(account, account == accounts[0] ? "First" : "Second", roster[account - accounts[0]]);
        made += characters.made.length;
        rest.wait(1.msecs);
    }
    assert(saved.close());
}

/// One start of the server, with both windows.
package class Evening
{
    Pair pair;
    private Tables saved;
    private Semaphore rest;
    private const LookTables looks;
    private ShadowBody[] shadows;

    this(const Address address, const Content content, Side[] bodies, Semaphore rest)
    {
        this.rest = rest;
        looks = cast(const) content.load!LookTables;
        shadows = everyShadow(content, looks);
        saved = new Tables(address, Log.init);
        pair = new Pair(false, roster[0], roster[1], 10, "free", bodies, yard: Yard.gated, owns: true, saved: saved);
        fit(0);
        fit(1);
        until({ return pair.connections[].count!(one => one.hasArea && one.ready) == 2; }, "both are there");
        run(60);
    }

    void close()
    {
        foreach (one; pair.connections)
            one.close();
        run(5);
        assert(saved.close());
    }

    void fit(size_t who)
    {
        pair.windows[who].display.resize(1600, 900, testFonts(cast() looks));
        pair.windows[who].play.shadows.bodies = shadows;
    }

    /// The last pictures of both. PostgreSQL answers in its own time, for which the server waits a little.
    Frame[2] run(int steps)
    {
        Frame[2] frames;
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            if (pair.characters.open.length)
                rest.wait(2.msecs);
            foreach (i, window; pair.windows)
            {
                window.show(frames[i], null, 16f / 9);
                window.over(frames[i].camera.projection(16f / 9));
            }
        }
        return frames;
    }

    void until(scope bool delegate() isSo, string what)
    {
        foreach (_; 0 .. 60 * 30)
        {
            if (isSo())
                return;
            run(1);
        }
        assert(0, "it never happened: " ~ what);
    }

    Online line(size_t who) { return pair.connections[who]; }
    auto screen(size_t who) { return pair.windows[who].screen; }
    World world() { return cast(World) pair.matches.stateOf(line(0).client.welcome.session); }

    void press(size_t who, float[2] at, MouseButton button = MouseButton.left)
    {
        foreach (kind; [InputEvent.Kind.pointer, InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: kind == InputEvent.Kind.pointer ? MouseButton.none : button, x: at[0], y: at[1]};
            pair.windows[who].handle(event);
        }
        run(20);
    }

    /// On what has this number there, found as the mouse finds it.
    void click(size_t who, Spot.Kind kind, size_t number, MouseButton button = MouseButton.left)
    {
        for (float y = 3; y < 900; y += 6)
            for (float x = 3; x < 1600; x += 6)
                if (pair.windows[who].display.spotAt(x, y) == Spot(kind, number))
                    return press(who, [x + 5, y + 5], button);
        assert(0, text("there is no ", kind, " ", number, " for ", who));
    }

    void tap(size_t who, Key key)
    {
        pair.key(who, key);
        pair.key(who, key, false);
        run(5);
    }

    /// Both, by their classes: nobody in the village has these.
    void put(Vec3 at)
    {
        foreach (ref unit; world.units)
            foreach (i, class_; roster)
                if (unit.class_ == class_)
                    unit.body_.position = at + Vec3(0, i * 1.5f, 0.05f);
        run(60);
    }

    /// Said yes to, and through the gate with the friend, who reads which form it is.
    void go(ubyte form)
    {
        const names = line(0).client.world.units.byKeyValue.map!(one => one.value.name == "Genta" ? one.key : 0).array;
        const genta = cast(ushort) (names[names.countUntil!(one => one != 0)]);
        put(line(0).view.world.unit(line(0).view.local(genta)).body_.position + Vec3(-2, 0, 0));
        line(0).send(Talk(genta));
        run(30);
        foreach (answer; 0 .. 2)                            // what about the book, and then yes
        {
            const page = line(0).client.world.talk;
            line(0).send(ChooseOption(genta, page.talk, page.options[0]));
            run(30);
        }
        put(Vec3(-52, 0, 0));
        until({ return screen(0).paper.places.length == 3; }, "the sheet");
        run(5);
        const seals = screen(0).paper.places[2].seals;
        assert(seals.length == 3 && seals[form - 1].open && (form == 3 || seals[form].open == seals[form - 1].won), text(seals));
        if (form == 1)
        {
            click(0, Spot.Kind.paper, sealsFrom + 1);           // shut: nothing happens
            assert(pair.windows[0].display.windows.paper.isOpen);
        }
        click(0, Spot.Kind.paper, sealsFrom + form - 1);
        until({ return screen(1).question.words.length > 0; }, "the question");
        const name = ["First Form", "True Form", "Last Form"][form - 1];
        assert(screen(1).question.words.canFind(name), screen(1).question.words);
        run(40);
        click(1, Spot.Kind.question, 0);
        until({ return line(0).client.world.mission.form == form && line(1).client.world.mission.form == form; }, "both are there");
        run(30);
        put(Vec3(0, 3, 0));
        until({ return world.units.length > 2; }, "Narai");
        run(30);
        assert(screen(1).boss.form == name, text(screen(1).boss));
        // his words stand over him, as those of everybody who speaks up
        const his = line(0).client.world.units.byKeyValue.filter!(one => one.value.name == "Narai").front.key;
        const words = pair.windows[0].display.windows.bubbles.over(line(0).view.local(his).value);
        assert(words == "I have seen that blow before. Show me another.", words);
    }

    /// He falls. Then the line of the second is lost, if it is, in the very next step.
    void fell(bool isLost, bool dressed)
    {
        foreach (ref unit; world.units)
            if (unit.side == 1)
            {
                unit.health = 0;
                unit.alive = false;
            }
        run(1);
        if (isLost)
            line(1).close();
        end(isLost, dressed);
    }

    /// What the first sees from the last blow until both are home.
    void end(bool isLost, bool dressed)
    {
        const told = line(0).client.world.area.matchId;
        until({ return pair.windows[0].play.finish.runs; }, "the finish");
        assert(!screen(0).talk.name.length, text(screen(0).talk));          // nobody speaks on who has fallen
        const collars = run(40)[0].instances.count!(one => one.model == AssetId.of("shrine_collar.mesh"));
        assert(!dressed ? !collars : isLost ? collars >= 1 : collars == 2, text(collars));      // they stand there in what they wear
        bool isTold() { return pair.windows[0].display.spotAt(800, 190).kind == Spot.Kind.gains; }
        until({ return pair.windows[0].display.banner.isShown; }, "the words of the mission");
        assert(pair.windows[0].display.banner.shown == "MISSION DONE");
        run(5);
        assert(!isTold);                                    // what it gave is said after them, in the same place
        until({ return line(0).client.world.area.map == village && line(0).client.world.area.matchId != told; }, "home");
        until({ return isTold; }, "what it gave");
        run(60);
    }

    void comeBack()
    {
        pair.reconnect(1);
        fit(1);
        until({ return line(1).ready; }, "the second is back");
        run(60);
    }

    size_t has(size_t who, string title)
    {
        return screen(who).goods.things.count!((ref const one) => one.title == title);
    }

    /// From the bags, with the right button.
    void wear(size_t who, string title)
    {
        if (!pair.windows[who].display.windows.goods.bags.isOpen)
            tap(who, Key.b);
        const all = screen(who).goods.things, i = all.countUntil!((ref const one) => one.title == title);
        assert(i >= 0, text(title, " is not there: ", all.map!((ref const one) => one.title)));
        const cell = pair.windows[who].display.windows.goods.bags.cells.countUntil!(cell => cell.box == all[i].box && cell.slot == all[i].slot);
        click(who, Spot.Kind.bags, cell, MouseButton.right);
        until({ return screen(who).goods.things.canFind!((ref const one) => one.title == title && one.box == 1); }, "it is on");
        tap(who, Key.b);
    }
}

unittest // First Form opens True Form, and that Last Form. One line is lost just after the blow, twice. Nothing is missing at the next login, and a second win gives nothing twice
{
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto rest = new Semaphore;
    born(made.address, rest);
    const content = Content.named("../..", "free");
    auto bodies = everyBody(content, content.load!LookTables);
    static immutable pieces = ["Shrine Collar", "Shed Shell", "The Coat That Learned"];

    {
        auto t = new Evening(made.address, content, bodies, rest);
        t.line(0).send(PartyWish(PartyAct.invite, "Second"));
        t.run(60);
        t.click(1, Spot.Kind.question, 0);
        assert(t.screen(0).friends.length == 1);
        foreach (ubyte form; 1 .. 4)
        {
            t.go(form);
            t.fell(form > 1, form > 1);
            const gains = t.line(0).client.deeds.own.all[form - 1];
            assert(gains.isWon && gains.friends == 1 && !gains.bestMs, text(gains));
            if (form > 1)
                t.comeBack();
            foreach (who; 0 .. 2)
            {
                t.until({ return t.has(who, pieces[form - 1]) == 1; }, "the piece");
                t.wear(who, pieces[form - 1]);
                assert(t.line(who).client.deeds.own.all[form - 1].isWon);
                // phases begin at 100 and 50, and 25, or 20 and 5 percent: 2, 3 and 4 marks, and two more for a friend who had never won it
                assert(t.line(who).client.deeds.own.all[form - 1].marks == form + 3, text(t.line(who).client.deeds.own));
            }
        }
        foreach (who; 0 .. 2)
        {
            const shows = t.screen(who).shows;
            assert(shows.map!((ref const one) => one.title).array == ["Taught by Narai", "Shadow of Narai", "Ring of Narai"], text(shows));
            t.tap(who, Key.escape);
            t.click(who, Spot.Kind.option, 6);                          // the seventh line of the menu: What I show
            foreach (line; 0 .. 3)
                t.click(who, Spot.Kind.shows, line);
            t.until({ return t.screen(who).shows.count!((ref const one) => one.chosen) == 3; }, "all three are shown");
            t.run(200);                                                 // the server has said so, or it would be taken back
            assert(t.screen(who).shows.count!((ref const one) => one.chosen) == 3);
            t.tap(who, Key.escape);
        }
        t.close();
    }

    // Another day: a new server, and nothing in anybody's memory
    auto t = new Evening(made.address, content, bodies, rest);
    scope (exit)
        t.close();
    void looks(string when)
    {
        t.put(Vec3(-40, 0, 0));
        auto frames = t.run(60 * 10);                                   // the shadow rises after 8 s
        foreach (who; 0 .. 2)
        {
            foreach (i, piece; pieces)
                assert(t.has(who, piece) == 1, text(when, ": ", piece));
            assert(t.screen(who).shows.count!((ref const one) => one.chosen) == 3 && t.screen(who).shows.length == 3, text(when, t.screen(who).shows));
            const other = t.screen(who).names.countUntil!((ref const one) => one.name == (who ? "First" : "Second"));
            assert(other >= 0 && t.screen(who).names[other].title == "Taught by Narai" && !t.screen(who).names[other].golden, text(when, t.screen(who).names));
            foreach (mesh; ["shrine_collar.mesh", "shed_shell.mesh", "coat_that_learned.mesh"])
                assert(frames[who].instances.count!(one => one.model == AssetId.of(mesh)) == 2, text(when, ": ", mesh));
            assert(frames[who].instances.count!(one => one.model == AssetId.of("narai.mesh") && one.shade.w > 0) == 2, when);
        }
    }
    looks("the next login");

    t.line(0).send(PartyWish(PartyAct.invite, "Second"));
    t.run(60);
    t.click(1, Spot.Kind.question, 0);
    foreach (ubyte form; 2 .. 4)
    {
        t.go(form);
        t.fell(form == 3, true);
        if (form == 3)
            t.comeBack();
        foreach (who; 0 .. 2)
            assert(t.line(who).client.deeds.own.all[form - 1].marks == (form + 3) + (form + 1), text(t.line(who).client.deeds.own));      // nobody was helped
    }
    looks("after the second win");

    auto database = new Database(made.address);
    scope (exit)
        database.close();
    uint number(string sql) { return database.run(sql).get!uint(0, 0); }
    foreach (item; [13, 14, 15])
    {
        assert(number(text("select count(*) from items where item = ", item)) == 2 && number(text("select count(*) from deed_items where item = ", item)) == 2, text(item));
        assert(number(text("select count(*) from item_lines where count_before = 0 and item = ", item)) == 2, text(item));
    }
    assert(number("select count(*) from titles_known") == 2 && number("select count(*) from title_vows") == 0);
    assert(number("select count(*) from form_fights") == 10 && number("select count(*) from form_fights where is_new") == 6);
    assert(number("select count(*) from first_winners") == 6 && number("select count(*) from sole_holders") == 0);
    assert(number("select count(*) from missions_done") == 10);         // one row for each win of each: three forms and then two again
}
