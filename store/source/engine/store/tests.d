module engine.store.tests;

version (unittest):

import core.sync.semaphore : Semaphore;
import core.time : msecs;
import engine.core.log : Log;
import engine.store;
import engine.store.testing : TestDatabase;
import std.algorithm : canFind;
import std.conv : text;

private void withDatabase(scope void delegate(TestDatabase) test)
{
    auto made = TestDatabase.made("..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    test(made);
}

private StoreException thrown(scope void delegate() what)
{
    try
        what();
    catch (StoreException problem)
        return problem;
    assert(0, "nothing was thrown");
}

unittest // Values are values, errors have their kinds, a transaction is all or nothing, and the limits are set
{
    withDatabase((TestDatabase made) {
        auto one = new Database(made.address), other = new Database(made.address);
        scope (exit)
        {
            one.close();
            other.close();
        }
        assert(one.run("show statement_timeout").get(0, 0) == "5s" && one.run("show lock_timeout").get(0, 0) == "2s");
        assert(one.run("show idle_in_transaction_session_timeout").get(0, 0) == "10s" && one.run("show synchronous_commit").get(0, 0) == "on");
        one.run("create table names (name text primary key, number bigint)");
        const nasty = "blå'); drop table names; --";
        assert(one.run("insert into names values ($1, $2)", nasty, long.min).changed == 1);
        one.run("insert into names values ($1, null)", "");
        auto rows = one.run("select name, number from names order by name");
        assert(rows.length == 2 && rows.get(0, 0) == "" && rows.get(1, 0) == nasty && rows.get!long(1, 1) == long.min);
        assert(one.run("update names set number = 1 where name = $1", "nobody").changed == 0);

        assert(thrown({ one.run("insert into names values ($1, 1)", nasty); }).trouble == Trouble.refused);
        assert(thrown({ one.run("no sql"); }).trouble == Trouble.refused);
        assert(thrown({ one.run("select $1", "a\0b"); }).trouble == Trouble.refused);
        assert(thrown({
            one.transaction({
                one.run("insert into names values ('half', 1)");
                one.run("insert into names values ('half', 2)");
            });
        }).trouble == Trouble.refused);
        assert(!one.run("select 1 from names where name = 'half'").length);
        one.transaction({ one.run("insert into names values ('whole', 1)"); });
        assert(other.run("select 1 from names where name = 'whole'").length == 1);

        // a lock that somebody else has: 2 s, and nothing is done
        one.run("begin");
        one.run("update names set number = 2 where name = 'whole'");
        assert(thrown({ other.run("update names set number = 3 where name = 'whole'"); }).trouble == Trouble.busy);
        one.run("rollback");

        assert(one.lock("a") && !other.lock("a") && other.lock("b"));
        made.cut(one.process);
        assert(thrown({ one.run("select 1"); }).trouble == Trouble.lost);
        assert(other.lock("a"));
        assert(thrown({ new Database(Address(made.address.where, "engine_test_none")); }).trouble == Trouble.lost);
    });
}

unittest // Steps run once, a broken one leaves nothing, and a database that does not fit is refused
{
    withDatabase((TestDatabase made) {
        auto database = new Database(made.address);
        scope (exit)
            database.close();
        const first = SchemaStep(1, "create table a (i integer); insert into a values (1);"), second = SchemaStep(2, "create table b (i integer);");
        size_t steps() { return database.run("select 1 from schema_steps").length; }

        assert(thrown({ bringUp(database, [first, SchemaStep(2, "create table b (i integer); insert into nowhere values (1);")]); }).trouble == Trouble.refused);
        assert(steps == 1 && database.run("select to_regclass('b')::text is null").get(0, 0) == "t");
        foreach (_; 0 .. 2)
        {
            bringUp(database, [first, second]);
            assert(steps == 2 && database.run("select 1 from a").length == 1 && !database.run("select 1 from b").length);
        }
        assert(thrown({ bringUp(database, [first]); }).msg.canFind("newer than this program"));
        assert(thrown({ bringUp(database, [first, SchemaStep(2, second.sql ~ " ")]); }).msg.canFind("step 2 of the schema was changed"));
        assert(steps == 2);
    });
}

unittest // The connection is cut before the third of five jobs: a new one is prepared, and all are done in their order. An error that is ours comes out
{
    withDatabase((TestDatabase made) {
        int prepared, tries, serving;
        auto store = new Store!(int, string)(made.address, (Database database) {
            prepared++;
            serving = database.process;
        }, (Database database, int number) {
            tries++;
            if (number == 3 && prepared == 1)
                made.cut(serving);
            return number == 6 ? database.run("nothing").get(0, 0) : database.run("select $1::integer * 2", number).get(0, 0);
        }, Log.init);
        assert(prepared == 1);
        foreach (i; 1 .. 7)
            store.give(i);
        auto rest = new Semaphore;
        string done;
        string await()
        {
            foreach (_; 0 .. 10_000)
            {
                if (store.take(done))
                    return done;
                rest.wait(1.msecs);
            }
            assert(0, "no result in 10 s");
        }
        foreach (i; 1 .. 6)
            assert(await == text(i * 2));
        assert(prepared == 2 && tries >= 6);
        assert(thrown({ await(); }).trouble == Trouble.refused);
        assert(store.close());
    });
}
