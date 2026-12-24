/// Deeds in PostgreSQL: two who are first at the same moment, and two who are the fastest.
module engine.server.test.deedtables;

import core.thread : Thread;
import engine.game.deeds : FormStanding;
import engine.server.characters;
import engine.server.characters.deedtables : DeedTables;
import engine.server.test.deedrecords : fought;
import engine.server.test.records : Asker;
import engine.server.test.tables : InTables, withTables;
import engine.store;
import std.format : format;

/// Writes down what it is told.
private final class Told : DeedItems
{
    string[] log;

    void give(ulong account, uint item) { log ~= format!"%s gets %s"(account, item); }
    void take(ulong account, uint item) { log ~= format!"%s loses %s"(account, item); }
}

/// Both have done everything but saved it, or as much as they can before the other has. Then the first saves, or fails.
private void together(InTables shelf, const DeedRequest first, const DeedRequest second, bool saves, out DeedAnswer[2] answers, out string[][2] items)
{
    auto one = new Database(shelf.made.address), two = new Database(shelf.made.address), watching = new Database(shelf.made.address);
    scope (exit)
        foreach (each; [one, two, watching])
            each.close();
    ulong nobody;
    auto told = [new Told, new Told];
    one.run("begin");
    answers[0] = settle(new DeedTables(one, 1), told[0], 0, 1, first, nobody);
    DeedAnswer later;
    auto thread = new Thread({
        two.transaction({
            ulong none;
            later = settle(new DeedTables(two, 1), told[1], 0, 1, second, none);
        });
    });
    thread.start();
    while (!watching.run("select 1 from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'").length)
        shelf.pass();
    one.run(saves ? "commit" : "rollback");
    thread.join();
    answers[1] = later;
    foreach (i, each; told)
        items[i] = each.log;
}

unittest // Whoever saves first is the first. If that fails it is the other one, and never both
{
    foreach (saves; [true, false])
        withTables((InTables shelf) {
            auto asker = Asker(shelf);
            const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo"), ulla = asker.account(3, "Ulla");
            DeedAnswer[2] answers;
            string[][2] items;
            together(shelf, fought(RunArea(run, 1), [FightPart(erna, 4), FightPart(ulla, 4)]), fought(RunArea(run, 2), [FightPart(bo, 4)], 0), saves, answers, items);
            assert(answers[1].fought[0].isFirst == !saves);
            const string[] names = saves ? ["Erna", "Ulla"] : ["Bo"];
            assert(answers[1].records.length == 1 && answers[1].records[0].first == names);
            assert(asker.look(erna).deeds.forms.length == saves && asker.look(bo).deeds.forms.length == 1);
        });
}

unittest // The piece has one owner, whichever of the two is saved first: 300 s before 250 s changes hands, 250 s before 300 s does not
{
    foreach (isLater; [true, false])
        withTables((InTables shelf) {
            auto asker = Asker(shelf);
            const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
            DeedAnswer[2] answers;
            string[][2] items;
            together(shelf, fought(RunArea(run, 1), [FightPart(erna, 4)], isLater ? 300_000 : 250_000), fought(RunArea(run, 2), [FightPart(bo, 4)], isLater ? 250_000 : 300_000),
                true, answers, items);
            const string[] second = isLater ? ["2 gets 7", "1 loses 5", "2 gets 5"] : ["2 gets 7"];
            assert(items[0] == ["1 gets 7", "1 gets 5"] && items[1] == second, format!"%s"(items));
            assert(answers[1].records[0].holder == (isLater ? bo : erna) && answers[1].records[0].holderMs == 250_000);
            assert(asker.look(isLater ? erna : bo).deeds.items == [7] && asker.look(isLater ? bo : erna).deeds.items == [5, 7]);
        });
}
