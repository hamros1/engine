/// Levels in PostgreSQL: the shared tests, two ends at the same moment, a line that is cut, and a crash between the fight and its receipt.
module engine.server.test.leveltables;

import engine.core.log : Log;
import engine.server.characters;
import engine.server.characters.deedtables : DeedTables;
import engine.server.characters.leveltables : LevelTables;
import engine.server.test.deedrecords : asking, fought;
import engine.server.test.ends : endOf;
import engine.server.test.levelrecords;
import engine.server.test.records : Asker;
import engine.server.test.support : mage;
import engine.server.test.tables : InTables, withTables;
import engine.store;
import engine.store.testing : TestDatabase;
import std.conv : text;

unittest // The same as in memory
{
    InTables[] all;
    scope (exit)
        foreach (shelf; all)
            shelf.drop();
    withTables((InTables shelf) {
        checkLevels({
            all ~= new InTables(TestDatabase.made(".."));
            return all[$ - 1];
        });
        auto asker = Asker(shelf);
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        checkRest(asker, (uint hours) { other.run("update class_levels set at = at - make_interval(hours => $1::integer)", hours); });

        // A day ago is a day ago: ten matches of yesterday count for nothing
        const run = asker.run, bo = asker.account(2, "Bo"), ulla = asker.account(3, "Ulla");
        uint area;
        uint base() { return asker.answer(asked(over(RunArea(run, ++area), [bo, ulla]))).earned.earned[0].base; }
        foreach (_; 0 .. 10)
            assert(base == 400);
        assert(base == 100);
        uint mission() { return asker.answer(asked(over(RunArea(run, ++area), [bo], "narai_first_form"))).earned.earned[0].base; }
        foreach (_; 0 .. 3)
            assert(mission == 500);
        assert(mission == 250);
        other.run("update experience_gained set at = at - interval '23 hours'");
        assert(base == 100 && mission == 250);
        other.run("update experience_gained set at = at - interval '2 hours'");
        assert(base == 400 && mission == 500);
    });
}

unittest // Two areas end at the same moment for the same two, who win one each. The second waits for the first, or takes its place if that fails. Nothing gets lost
{
    foreach (saves; [true, false])
        withTables((InTables shelf) {
            auto asker = Asker(shelf);
            const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
            auto one = new Database(shelf.made.address), watching = new Database(shelf.made.address);
            auto two = new Store!(const Happened, LevelAnswer)(shelf.made.address, (Database) {}, (Database database, const Happened what) {
                ulong none;
                auto answer = new LevelAnswer;
                database.transaction({ *answer = earn(new LevelTables(database), what, none); });
                return *answer;
            }, Log.init);
            scope (exit)
            {
                two.close();
                one.close();
                watching.close();
            }
            ulong none;
            one.run("begin");
            const first = earn(new LevelTables(one), over(RunArea(run, 1), [erna, bo]), none);
            two.give(over(RunArea(run, 2), [bo, erna]));            // in the other order, and neither waits for ever
            while (!watching.run("select 1 from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'").length)
                shelf.pass();
            one.run(saves ? "commit" : "rollback");
            LevelAnswer second;
            while (!two.take(second))
                shelf.pass();
            assert(first.earned[0].after == 400);
            // Bo lost the first, so the second is worth 440 to him: 320 + 440 = 760. Erna has 400 + 320
            const hers = saves ? 720 : 320, his = saves ? 760 : 400;
            assert(second.earned[0].after == his && second.earned[1].after == hers, text(second));
            assert(asker.look(erna).levels == [ClassLevel(mage, hers)] && asker.look(bo).levels == [ClassLevel(mage, his)]);
        });
}

unittest // The server dies after the deed and the experience are written and before the end of the transaction. Then there is neither, and the same news brings both once
{
    withTables((InTables shelf) {
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(1, "Erna");
        Request request = asking(0, fought(RunArea(run, 1), [FightPart(erna, 4)]));
        request.earned = over(RunArea(run, 1), [erna], "narai_last_form");
        auto line = new Database(shelf.made.address);
        ulong none;
        line.run("begin");
        earn(new LevelTables(line), request.earned, none);
        assert(line.run("select 1 from class_levels").length == 1 && line.run("select 1 from experience_gained").length == 1);
        line.close();
        assert(!asker.look(erna).levels.length && !asker.look(erna).deeds.forms.length);
        foreach (_; 0 .. 2)
        {
            const answer = asker.answer(request);
            assert(answer.earned.earned[0].after == 700 && answer.deed.fought[0].gain.marks == 4);
            assert(asker.look(erna).levels == [ClassLevel(mage, 700)] && asker.look(erna).deeds.forms.length == 1);
        }
    });
}

unittest // The line is cut before each statement of a match with its experience, and once more when it is saved but the answer has not come. It counts once
{
    withTables((InTables shelf) {
        int serving;
        size_t seen, cutAt, cuts;
        bool afterCommit;
        shelf.tap = (string sql, bool done) {
            if (!cutAt || done != afterCommit || afterCommit && sql != "commit" || ++seen < cutAt)
                return;
            cutAt = 0;
            cuts++;
            shelf.made.cut(serving);
            if (afterCommit)
                throw new StoreException(Trouble.lost, "the answer is lost");
        };
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        uint area, statements;
        foreach (after; [false, true])
            foreach (at; 1 .. 100)
            {
                serving = other.run("select pid from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid() and backend_type = 'client backend'").get!int(0, 0);
                seen = 0;
                afterCommit = after;
                cutAt = at;
                const before = cuts;
                Request match = {kind: Request.Kind.matchEnded, end: endOf(run, ++area, [erna, bo]), earned: over(RunArea(run, area), [erna, bo])};
                const answer = asker.answer(match);
                cutAt = 0;
                assert(!answer.fault.length && answer.played == [area, area]);
                // ten times 400, and then 100
                const all = area <= 10 ? 400 * area : 4000 + 100 * (area - 10);
                assert(answer.earned.earned[0].after == all && asker.look(erna).levels[0].experience == all, text(area, ": ", answer.earned));
                assert(other.run("select 1 from experience_gained").length == 2 * area && other.run("select 1 from receipts").length == 2 * area);
                if (cuts == before)
                    break;
                statements += !after;
            }
        // begin, the run and commit; the match, and for each of the two the receipt, their place in it and their count; of each of the two: who they are, their levels, the receipt, whom they met, the level, the new receipt, and their levels now
        assert(statements == 3 + 1 + 2 * 3 + 2 * 7, text(statements));
    });
}
