/// The server ends: nobody new comes, and it goes on until everything is saved, but not for ever. With the real row for saving.
module engine.apps.server.test.stopping;

import engine.apps.server.house : House;
import engine.apps.server.test.booth : Booth;
import engine.apps.server.test.playing : curseMelee, Player, psychicCaster;
import engine.assets.content : Content;
import engine.core.log : Log, LogLine, Severity;
import engine.net;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.characters : Answer, Records, Request;
import engine.server.characters.memory : Memory;
import engine.store : StoreException, Trouble;
import core.thread : Thread;
import core.time : msecs;
import std.algorithm : canFind, count, filter, map;
import std.array : array;

/// Memory that can go away. What it was asked before that is lost for whoever asked, unless it comes back.
private final class Leaving : Records
{
    private Memory memory;
    bool gone;
    size_t asked;
    StoreException problem;         /// what the store ends with
    string refusal;                 /// of everything that is asked

    this() { memory = new Memory; }

    void ask(const Request request)
    {
        asked++;
        memory.ask(request);
    }

    bool next(out Answer answer)
    {
        if (problem)
            throw problem;
        if (gone || !memory.next(answer))
            return false;
        if (refusal.length)
        {
            Answer refused = {request: answer.request, fault: refusal};
            answer = refused;
        }
        return true;
    }
}

private final class Ending
{
    House house;
    Leaving records;
    LogLine[] lines;
    Player guest;
    double now = 0;

    /// Account 5 makes a character, and the answer is on its way.
    static Ending begun()
    {
        auto ending = new Ending;
        auto folder = TemporaryDirectory.create;
        const identity = developmentIdentity(folder.path);
        const booth = Booth.opened;
        ending.records = new Leaving;
        ending.house = new House(Endpoint("127.0.0.1", 0), identity, 1, Content.named("../..", "free"), ending.records, booth.checker, Log((const LogLine line) { ending.lines ~= line; }, "server"));
        ending.guest = Player(ending.house.port, certificateFingerprint(identity.certificatePem), booth.ticket(5), "Erna", curseMelee);
        foreach (_; 0 .. 5000)
        {
            if (ending.records.asked == 3)          // its run, whom they have, and the new one
            {
                ending.records.gone = true;
                return ending;
            }
            // the handshake takes real time, and the server's clock stands
            ending.house.step(ending.now);
            ending.guest.read();
            Thread.sleep(1.msecs);
        }
        assert(0, "nobody came in 5 s");
    }

    void step()
    {
        house.step(now += 1 / 60.0);
        guest.read();
    }

    /// Seconds from close until it is over.
    double close()
    {
        house.close();
        const from = now;
        while (!house.isOver)
        {
            step();
            assert(now - from < 100);
        }
        return now - from;
    }

    string[] losses()
    {
        return lines.filter!(line => line.severity == Severity.error && line.message.canFind("not known to be saved")).map!(line => line.message).array;
    }
}

unittest // Everything is saved: it is over after 0.2 s, in which everybody is told, and there is nothing to say
{
    auto ending = Ending.begun;
    ending.records.gone = false;
    ending.step();
    const took = ending.close();
    assert(took > 0.199 && took < 0.25 && !ending.losses.length);
}

unittest // The database does not answer: 30 s, and the log says what may not be saved. It is slow after 2 s and away after 10
{
    auto ending = Ending.begun;
    const took = ending.close();
    assert(took > 29.99 && took < 30.05);
    assert(ending.losses == ["not known to be saved: the character Erna of account 5"]);
    assert(ending.lines.map!(line => line.severity).array == [Severity.warning, Severity.error, Severity.error]);
}

unittest // Another server has taken the database: everybody is told, the log names what has no answer, and it is over after 0.2 s. It says that it failed
{
    foreach (trouble; [Trouble.over, Trouble.refused])
    {
        auto ending = Ending.begun;
        ending.records.problem = new StoreException(trouble, "somebody else has it");
        const from = ending.now;
        while (!ending.house.isOver)
        {
            ending.step();
            assert(ending.now - from < 1);
        }
        assert(ending.house.hasFailed && ending.now - from > 0.199 && ending.now - from < 0.25);
        assert(ending.losses == ["not known to be saved: the character Erna of account 5"]);
        assert(ending.lines.map!(line => line.message).array.canFind("the server ends: somebody else has it"));
        foreach (_; 0 .. 1000)                      // the last bytes take real time
        {
            ending.guest.read();
            if (ending.guest.got(Opcode.goodbye))
                break;
            Thread.sleep(1.msecs);
        }
        assert(decode!Goodbye(ending.guest.last.body_).reason == GoodbyeReason.closing);
    }
}

unittest // The database refuses a number for this start: the server ends, instead of going on as run 0
{
    auto folder = TemporaryDirectory.create;
    auto records = new Leaving;
    records.refusal = "no";
    LogLine[] lines;
    auto house = new House(Endpoint("127.0.0.1", 0), developmentIdentity(folder.path), 1, Content.named("../..", "free"), records, Booth.opened.checker, Log((const LogLine line) { lines ~= line; }, "server"));
    double now = 0;
    while (!house.isOver)
    {
        house.step(now += 1 / 60.0);
        assert(now < 1);
    }
    assert(house.hasFailed && lines.canFind!(line => line.message == "the server ends: there is no number for this start: no"));
}

unittest // It comes back after 20 s of that: then it is over at once
{
    auto ending = Ending.begun;
    ending.house.close();
    foreach (_; 0 .. 20 * 60)
        ending.step();
    assert(!ending.house.isOver);
    ending.records.gone = false;
    ending.step();
    assert(ending.house.isOver && !ending.losses.length && ending.lines[$ - 1].severity == Severity.info);
}

unittest // On the real thing: somebody logs in, the server stops, starts again, and they are who they were, with the class that they play now
{
    import engine.server.characters.tables : Tables;
    import engine.store : Database;
    import engine.store.testing : TestDatabase;

    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const content = Content.named("../..", "free");
    const booth = Booth.opened;
    foreach (i, class_; [curseMelee, psychicCaster])
    {
        auto tables = new Tables(made.address, Log.init);
        auto house = new House(Endpoint("127.0.0.1", 0), identity, 1, content, tables, booth.checker);
        auto guest = Player(house.port, certificateFingerprint(identity.certificatePem), booth.ticket(5), "Erna", class_);
        double now = 0;
        void step()
        {
            house.step(now += 1 / 60.0);
            guest.read();
            Thread.sleep(1.msecs);
        }
        while (!guest.got(Opcode.snapshot))
        {
            step();
            assert(now < 60);
        }
        house.close();
        while (!house.isOver)
            step();
        assert(now < 65 && tables.close());

        auto database = new Database(made.address);
        scope (exit)
            database.close();
        const rows = database.run("select name, class, auth_account from characters join players using (account)");
        assert(rows.length == 1 && rows.get(0, 0) == "Erna" && rows.get!uint(0, 1) == class_ && rows.get!uint(0, 2) == 5);
        assert(database.run("select max(run) from server_runs").get!size_t(0, 0) == i + 1);
    }
}
