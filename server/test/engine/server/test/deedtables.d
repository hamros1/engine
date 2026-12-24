/// Deeds in PostgreSQL: two who are first at the same moment, and two who are the fastest.
module engine.server.test.deedtables;

import engine.core.log : Log;
import engine.game.deeds : FormStanding;
import engine.server.characters;
import engine.server.characters.deedtables : DeedTables;
import engine.server.test.deedrecords : asking, fought, kindsOf;
import engine.server.test.records : Asker;
import engine.server.test.tables : InTables, withTables;
import engine.store;
import std.exception : assertThrown;
import std.format : format;

/// Writes down what it is told.
private final class Told : ItemsWithin
{
    string[] log;
    bool dies;                              /// at the first piece

    Result change(ulong account, const ItemChange change)
    {
        if (dies)
            throw new Exception("the server is gone");
        log ~= format!"%s gets %s"(account, change.cause);
        return Result.done;
    }

    Result take(ulong account, const Taking what)
    {
        if (what.type)
            log ~= format!"%s loses %s"(account, what.type.value);
        return what.type ? Result.done : Result.already;
    }

    const(GoodsOf)[] finish() { return null; }
}

/// Both have done everything but saved it, or as much as they can before the other has. Then the first saves, or fails.
private void together(InTables shelf, const DeedRequest first, const DeedRequest second, bool saves, out DeedAnswer[2] answers, out string[][2] items)
{
    ulong nobody;
    auto told = [new Told, new Told];
    auto one = new Database(shelf.made.address), watching = new Database(shelf.made.address);
    auto two = new Store!(const DeedRequest, DeedAnswer)(shelf.made.address, (Database) {}, (Database database, const DeedRequest asked) {
        ulong none;
        auto answer = new DeedAnswer;       // not on the stack: dmd 2.114 spoils a struct that is both returned and used by a delegate
        told[1].log = null;                 // it may be asked again
        database.transaction({ *answer = settle(new DeedTables(database, 1), told[1], 0, 1, asked, none); });
        return *answer;
    }, Log.init);
    scope (exit)
    {
        two.close();
        one.close();
        watching.close();
    }
    one.run("begin");
    answers[0] = settle(new DeedTables(one, 1), told[0], 0, 1, first, nobody);
    two.give(second);
    while (!watching.run("select 1 from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'").length)
        shelf.pass();
    one.run(saves ? "commit" : "rollback");
    while (!two.take(answers[1]))
        shelf.pass();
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

unittest // The server dies after the deed is written and before its first piece. Then there is neither, and the same news brings both once
{
    withTables((InTables shelf) {
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(1, "Erna");
        const fight = fought(RunArea(run, 1), [FightPart(erna, 4, [80])]);
        auto told = new Told;
        told.dies = true;
        ulong nobody;
        auto line = new Database(shelf.made.address);
        line.run("begin");
        assertThrown(settle(new DeedTables(line, run), told, 0, 1, fight, nobody));
        assert(line.run("select 1 from forms_won").length == 1 && line.run("select 1 from titles_known").length == 1 && line.run("select 1 from deed_items").length == 1);
        line.close();
        assert(asker.look(erna).deeds == DeedBook.init && !asker.look(erna).done.length && !asker.look(erna).goods.items.length);
        foreach (_; 0 .. 2)
        {
            assert(asker.answer(asking(0, fight)).deed.fought[0].items == [5, 7]);
            assert(asker.look(erna).deeds.items == [5, 7] && kindsOf(asker.look(erna).goods) == [7, 5]);
        }
    });
}
