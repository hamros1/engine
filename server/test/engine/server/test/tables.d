/// Records in PostgreSQL: the shared tests, lines that are cut, a second server, and a database that does not answer.
module engine.server.test.tables;

import core.sync.semaphore : Semaphore;
import core.time : MonoTime, msecs;
import engine.core.log : Log, LogLine, Severity;
import engine.server.characters;
import engine.server.characters.tables : Tables;
import engine.server.test.ends : endOf;
import engine.server.test.records;
import engine.server.test.support : mage, rogue, savingRow;
import engine.store;
import engine.store.testing : TestDatabase;
import std.algorithm : canFind, count, map, max;
import std.array : array;
import std.conv : text;

/// A database that starts with nothing in it.
private final class InTables : Shelf
{
    TestDatabase made;
    Tap tap;
    private Tables tables;
    private Semaphore rest;

    this(TestDatabase made)
    {
        this.made = made;
        rest = new Semaphore;
    }

    Tables open()
    {
        if (tables)
            assert(tables.close());
        return tables = new Tables(made.address, Log.init, tap);
    }

    void pass()
    {
        rest.wait(1.msecs);
    }

    void drop()
    {
        if (tables)
            tables.close();
        made.drop();
    }
}

private void withTables(scope void delegate(InTables) test)
{
    auto made = TestDatabase.made("..");
    if (!made)
        return;
    auto shelf = new InTables(made);
    scope (exit)
        shelf.drop();
    test(shelf);
}

unittest // The same as in memory
{
    InTables[] all;
    scope (exit)
        foreach (shelf; all)
            shelf.drop();
    withTables((InTables _) {
        checkRecords({
            all ~= new InTables(TestDatabase.made(".."));
            return all[$ - 1];
        });
    });
}

unittest // The line is cut before each statement of each request, and once more when it is saved but the answer has not come. Everything is there once
{
    withTables((InTables shelf) {
        int serving;
        size_t seen, cutAt;
        bool afterCommit;
        size_t cuts;
        shelf.tap = (string sql, bool done) {
            if (!cutAt || done != afterCommit || afterCommit && sql != "commit")
                return;
            if (++seen < cutAt)
                return;
            cutAt = 0;
            cuts++;
            shelf.made.cut(serving);
            if (afterCommit)
                throw new StoreException(Trouble.lost, "the answer is lost");
        };
        // which process it is, from a second connection: the only other one in this database
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        void look()
        {
            serving = other.run("select pid from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid()").get!int(0, 0);
        }
        auto asker = Asker(shelf);
        uint run = asker.run;
        const bo = asker.account("Bo");
        asker.character(bo, mage);
        uint matches, names;
        size_t[4] statements;
        foreach (kind; 0 .. 4)
            foreach (after; [false, true])
                foreach (at; 1 .. 100)
                {
                    if (kind == 0)
                        asker = Asker(shelf);       // a server asks for its number once
                    look();
                    seen = 0;
                    afterCommit = after;
                    cutAt = at;
                    const before = cuts;
                    final switch (kind)
                    {
                    case 0:
                        const next = asker.run;
                        assert(next > run);
                        run = next;
                        break;
                    case 1:
                        const name = text("Erna", ++names);
                        const account = asker.account(name);
                        assert(account && asker.account(name) == account);
                        assert(other.run("select 1 from players p join characters c using (account) where p.development_name = $1 and c.name = $1", name).length == 1);
                        break;
                    case 2:
                        const class_ = at % 2 ? rogue : mage;
                        const character = asker.character(bo, class_);
                        assert(character.name == "Bo" && character.class_ == class_ && character.played == matches);
                        break;
                    case 3:
                        const answer = asker.ended(endOf(run, ++matches, [bo, 1]));
                        assert(answer.played.length == 2 && answer.played[0] == matches);
                        assert(answer.result == (after && cuts > before ? Result.already : Result.done));
                        break;
                    }
                    cutAt = 0;
                    if (cuts == before)
                        break;              // it has no more statements than that
                    if (!after)
                        statements[kind]++;
                }
        // begin, commit and what is between. A new name: the run, look for it, two rows, and the same name again
        // without the rows: 6 and 4. The end: the run, and two for each of the two
        assert(statements == [3, 10, 4, 7], text(statements));
        assert(other.run("select matches_played from characters where account = $1", bo).get!uint(0, 0) == matches);
        assert(other.run("select count(*) from receipts where account = $1", bo).get!uint(0, 0) == matches);
        assert(other.run("select count(*) from players").get!uint(0, 0) == other.run("select count(*) from characters").get!uint(0, 0));
        assert(other.run("select count(*) from players").get!uint(0, 0) == names + 1);
    });
}

private StoreException thrown(scope void delegate() what)
{
    try
        what();
    catch (StoreException problem)
        return problem;
    assert(0, "nothing was thrown");
}

unittest // A second server says so and does not start. When the first has lost its line and another has begun, the first is refused
{
    withTables((InTables shelf) {
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account("Erna");
        const problem = thrown({ new Tables(shelf.made.address, Log.init); });
        assert(problem.trouble == Trouble.over && problem.msg == "another server is running on this database");
        assert(asker.character(erna, mage).name == "Erna");

        auto other = new Database(shelf.made.address);
        const serving = other.run("select pid from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid()").get!int(0, 0);
        other.close();
        shelf.made.cut(serving);
        auto second = new Tables(shelf.made.address, Log.init);
        scope (exit)
            second.close();
        second.ask(Request(Request.Kind.run, 1));
        Answer answer;
        while (!second.next(answer))
            shelf.pass();
        assert(answer.run > run);
        assert(thrown({ asker.ended(endOf(run, 1, [erna])); }).msg == "another server has taken this database over");

        // and the first one is refused also when nobody is there any more
        assert(second.close());
        auto late = new Database(shelf.made.address);
        assert(!late.run("select 1 from receipts").length);
        late.close();
    });
}

unittest // Nobody answers for 3 s, since somebody else has a lock on the tables. No step waits for it, and then everything is saved once
{
    withTables((InTables shelf) {
        auto characters = new Characters(shelf.open, 80, savingRow);
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        const start = MonoTime.currTime;
        double now() { return (MonoTime.currTime - start).total!"usecs" / 1e6; }
        ulong erna;
        while (!erna)
        {
            shelf.pass();
            characters.step(now);
            erna = characters.accountOf("Erna");
        }
        characters.plays(erna, mage);
        characters.load(erna);
        while (characters.step(now) != [erna])
            shelf.pass();

        other.run("begin");
        other.run("lock table characters in access exclusive mode");
        const from = now;
        double worst = 0;
        uint area;
        while (now - from < 3)
        {
            const before = now;
            characters.step(before);
            if (area < 100)
                characters.ended(endOf(characters.run, ++area, [erna]));
            worst = max(worst, now - before);
            shelf.pass();
        }
        // a statement would have waited for 2 s
        assert(worst < 0.5 && characters.storage == Storage.slow && characters.played(erna) == 0, text(worst));
        other.run("rollback");
        while (!characters.open.empty)
        {
            characters.step(now);
            shelf.pass();
            assert(now - from < 20);
        }
        assert(area == 100 && characters.played(erna) == 100 && characters.storage == Storage.well);
    });
}

unittest // What the database refuses is a fault of ours: it stands in the log in full, whoever waits for it is told, and those behind it go on
{
    withTables((InTables shelf) {
        LogLine[] lines;
        auto characters = new Characters(shelf.open, 80, savingRow, Log((const LogLine line) { lines ~= line; }, "server"));
        while (!characters.run)
        {
            characters.step(0);
            shelf.pass();
        }
        characters.load(99);
        characters.ended(endOf(characters.run, 1, [99]));
        ulong[] away;
        while (!characters.accountOf("Erna") || !characters.open.empty)
        {
            assert(characters.step(0) == []);
            away ~= characters.turnedAway;
            shelf.pass();
        }
        assert(away == [99UL]);
        assert(lines.length == 2 && lines.count!(line => line.severity == Severity.error && line.message.canFind("99")) == 2, text(lines));
        assert(lines[1].message.canFind("receipts_account_fkey"));
    });
}
