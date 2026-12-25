/// The process of a server is killed while it saves. What it had said is saved, and nothing is there twice.
module engine.apps.server.test.killing;

import core.sys.posix.signal : kill, SIGKILL;
import core.sys.posix.sys.wait : waitpid;
import core.sys.posix.unistd : _exit, close, fork, pipe, read, write;
import core.thread : Thread;
import core.time : msecs;
import engine.core.log : Log;
import engine.game.defs : ClassId;
import engine.server.arearows : AreaEntry;
import engine.server.characters;
import engine.server.characters.tables : Tables;
import engine.store;
import engine.store.testing : TestDatabase;
import std.conv : text;

/// Two accounts play one match after the other, as fast as they are saved. After each answer it says how many there are now.
private void serve(const Address address, int out_)
{
    auto characters = new Characters(new Tables(address, Log.init), 80);
    static immutable ulong[2] accounts = [1, 2];
    size_t here;
    foreach (account; accounts)
        characters.load(account);
    while (here < 2)
    {
        foreach (account; characters.step(0))
            if (characters.of(account).number)
                here++;
            else
                characters.create(account, account == 1 ? "Erna" : "Bo", ClassId(3));
        here += characters.made.length;
    }
    uint area, said = uint.max;
    for (;;)
    {
        characters.step(0);
        const now = characters.of(accounts[0]).played;
        if (now != said)
        {
            said = now;
            write(out_, &said, said.sizeof);
        }
        // three are always on their way
        while (area < characters.played(accounts[0]) + 3)
        {
            const AreaEnd end = {area: RunArea(characters.run, ++area), entry: AreaEntry.queue, winner: 0,
                parts: [AreaEnd.Part(accounts[0], 0, ClassId(3)), AreaEnd.Part(accounts[1], 1, ClassId(3))]};
            characters.ended(end);
        }
    }
}

unittest
{
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    uint last;
    foreach (round; 0 .. 12)
    {
        int[2] ends;
        assert(pipe(ends) == 0);
        const child = fork();
        assert(child >= 0);
        if (!child)
        {
            try
                serve(made.address, ends[1]);
            catch (Throwable) {}
            _exit(1);
        }
        close(ends[1]);
        uint said;
        // it has begun to save, and then dies at some moment
        foreach (_; 0 .. 5)
            assert(read(ends[0], &said, said.sizeof) == said.sizeof, "the server did not come up");
        Thread.sleep((round * 7).msecs);
        kill(child, SIGKILL);
        int how;
        waitpid(child, &how, 0);
        while (read(ends[0], &said, said.sizeof) == said.sizeof) {}
        close(ends[0]);

        auto database = new Database(made.address);
        scope (exit)
            database.close();
        // PostgreSQL ends what was under way when it sees that nobody is there
        while (database.run("select 1 from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid()").length)
            Thread.sleep(1.msecs);
        const rows = database.run("select matches_played, (select count(*) from receipts r where r.account = c.account) from characters c order by account");
        const saved = rows.get!uint(0, 0);
        assert(rows.length == 2 && rows.get!uint(1, 0) == saved);                               // both or nobody
        assert(rows.get!uint(0, 1) == saved && rows.get!uint(1, 1) == saved);                   // the count and its receipt
        assert(saved >= said && saved <= said + 3 && said > last, text(round, ": ", last, " ", said, " ", saved));
        last = saved;
    }
}
