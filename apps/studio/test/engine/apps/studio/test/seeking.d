/// The sheet to choose a match. Two windows and two others play one match for a rating: they choose it, say that they are ready, and read what it did to their rating.
module engine.apps.studio.test.seeking;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : click, sayReady, seek, Yard;
import engine.assets.content : Content;
import engine.game.damage : apply, Hit;
import engine.game.defs : ClassId, School, Schools;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.arearows : AreaEntry, AreaTables;
import std.algorithm : any, map;
import std.array : array;
import std.conv : text;

unittest // The sheet offers what the server has, in both sets: a mode and size with words has a match for practice, and one for a rating unless other words say why not
{
    foreach (set; ["wow", "free"])
    {
        const content = Content.named("../..", set);
        const areas = content.load!AreaTables;
        const words = content.load!LookTables.widgets;
        bool says(string name) { return words.any!((ref const row) => row.screen == "seekWindow" && row.name == name); }
        foreach (mode; 1 .. 10)
            foreach (size; 1 .. 11)
                foreach (rated; [false, true])
                {
                    const there = areas.areas.any!((ref const area) => area.mode.value == mode && area.perSide == size
                        && areas.kinds.any!((ref const kind) => kind.id == area.kind && kind.entry == AreaEntry.queue && kind.rated == rated));
                    const name = text("mode", mode, "size", size);
                    assert(there == (says(name) && !(rated && says(name ~ "practiceOnly"))), text(set, name, rated));
                }
        assert(says("mode1size1practiceOnly") && says("mode4size6") && says("mode4size6practiceOnly"));
    }
}

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, others: [ClassId(1), ClassId(2)], yard: Yard.empty);
        void run(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                pair.run(1);
                foreach (one; pair.standing)
                    one.attend();
            }
        }
        run(40);
        auto screen(size_t who) { return pair.windows[who].screen; }
        bool isOpen() { return pair.windows[0].display.windows.seeking.isOpen; }
        void button() { click(pair, 0, 800, 40 * unit); run(2); }
        button();
        assert(isOpen);
        button();
        assert(!isOpen);                        // the same button closes it, and nothing was asked for
        run(30);
        assert(!screen(0).seek.on && !screen(0).seek.ratings.length);

        // one against one has words where the others have a button, and a click there asks for nothing
        seek(pair, 0, 0, true);
        run(30);
        assert(isOpen && !screen(0).seek.on);
        button();
        assert(!isOpen);

        seek(pair, 0, 1, true);
        run(30);
        assert(screen(0).seek.on && !isOpen && screen(0).seek.mode == 1 && screen(0).seek.size == 2 && screen(0).seek.rated && !screen(0).seek.asked);
        button();                               // the same button ends the search
        run(30);
        assert(!screen(0).seek.on && !isOpen);
        seek(pair, 0, 1, true);
        seek(pair, 1, 1, true);
        foreach (one; pair.standing)
            one.send(SeekMatch(true, 1, 2, true));
        run(60);
        sayReady(pair);
        run(20);
        assert(screen(0).seek.ready == 2 && screen(1).seek.asked == 4 && !screen(0).question.words.length);     // they see how many are missing
        foreach (one; pair.standing)
        {
            Question asked;
            float left;
            assert(one.client.together.asks(asked, left) && asked.kind == QuestionKind.match);
            one.send(AnswerQuestion(asked.number, true));
        }
        run(90);
        assert(pair.matches.count == 1, text(slow));

        auto world = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        assert(world.units.length == 4);
        const side = world.unit(UnitId(pair.connections[0].client.world.area.you)).side;
        bool[2] wins;                           // of the windows
        foreach (i, one; pair.connections)
            wins[i] = world.unit(UnitId(one.client.world.area.you)).side != side;
        foreach (id; world.units.map!((ref unit) => unit.id).array)
            if (world.unit(id).side == side)
            {
                Hit hit = {source: id, target: id, amount: 1_000_000, schools: Schools(School.nature)};
                apply(world, hit);
            }
        run(250);
        foreach (i, window; pair.windows)
        {
            assert(window.display.recap.isOpen);
            assert(window.display.recap.rating == (wins[i] ? "Your rating, 2 against 2: 1500 to 1662" : "Your rating, 2 against 2: 1500 to 1338"), window.display.recap.rating);
        }
        run(12 * 60);                           // back in the village
        assert(pair.matches.count == 0 && screen(0).seek.there);
        foreach (i; 0 .. 2)
        {
            const ratings = screen(i).seek.ratings;
            assert(ratings.length == 1 && ratings[0].size == 2 && ratings[0].rating == (wins[i] ? 1662 : 1338));
        }
    }
}

unittest // The last row of the sheet is the point: words instead of a match for a rating, the button says what one seeks, and the same button ends it
{
    auto pair = new Pair(false, ClassId(3), ClassId(4), 32, "free", yard: Yard.held);
    auto windows() { return &pair.windows[0].display.windows; }
    auto seeks() { return pair.windows[0].screen.seek; }
    pair.run(40);
    seek(pair, 0, 4, true);
    pair.run(30);
    assert(windows.seeking.isOpen && !seeks.on);
    click(pair, 0, 800, 40 * unit);
    pair.run(2);
    seek(pair, 0, 4);
    pair.run(30);
    const view = seeks;
    assert(view.on && !windows.seeking.isOpen && view.mode == 4 && view.size == 6 && !view.rated && !view.asked, text(view));
    assert(windows.seeking.wordsFor(view) == "Hold the point, 6 against 6, Practice", windows.seeking.wordsFor(view));
    click(pair, 0, 800, 40 * unit);
    pair.run(30);
    assert(!seeks.on);
}
