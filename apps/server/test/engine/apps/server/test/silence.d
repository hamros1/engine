/// The line to the database goes silent, and nobody closes it. On a real server, in real time.
module engine.apps.server.test.silence;

import core.thread : Thread;
import core.time : MonoTime, msecs;
import engine.apps.server.house : House;
import engine.apps.server.test.line : Line;
import engine.apps.server.test.booth : Booth;
import engine.apps.server.test.playing : curseMelee, Player;
import engine.assets.content : Content;
import engine.core.log : Log, LogLine, Severity;
import engine.net;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.characters.tables : Tables;
import engine.store;
import engine.store.testing : TestDatabase;
import std.algorithm : max;
import std.conv : text;

private double secondsSince(MonoTime from)
{
    return (MonoTime.currTime - from).total!"usecs" / 1e6;
}

/// How long it takes until the line counts as lost.
private double untilLost(scope void delegate() what)
{
    const from = MonoTime.currTime;
    try
        what();
    catch (StoreException problem)
    {
        assert(problem.trouble == Trouble.lost, problem.msg);
        return secondsSince(from);
    }
    assert(0, "it was answered");
}

unittest // On a local socket, which knows no limits of TCP: 7 s for an answer and 5 for a connection. It closes without waiting, and afterwards all is well
{
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto folder = TemporaryDirectory.create;
    auto line = new Line(made, folder.path);
    scope (exit)
        line.close();
    auto database = new Database(line.address);
    assert(database.run("select 1").get(0, 0) == "1");
    line.freeze(true);
    const answer = untilLost({ database.transaction({ database.run("select 1"); }); });
    assert(answer >= 7 && answer < 8, text(answer));
    assert(untilLost({ database.run("select 1"); }) < 0.1);
    database.close();
    const connection = untilLost({ new Database(line.address); });
    assert(connection >= 5 && connection < 6, text(connection));
    line.freeze(false);
    auto next = new Database(line.address);
    assert(next.run("select 1").get(0, 0) == "1");
    next.close();
}

unittest // Over TCP, with a server on it. No step waits, whoever is there plays on, who comes is told in time, and afterwards everything goes on, though PostgreSQL
{        // still thinks that the old connection lives and has the lock
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto line = new Line(made);
    scope (exit)
        line.close();
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const pin = certificateFingerprint(identity.certificatePem);
    const booth = Booth.opened;
    LogLine[] lines;
    auto tables = new Tables(line.address, Log.init);
    scope (exit)
        tables.close();
    auto house = new House(Endpoint("127.0.0.1", 0), identity, 1, Content.named("../..", "free"), tables, booth.checker, Log((const LogLine line) { lines ~= line; }, "server"));
    const start = MonoTime.currTime;
    double worst = 0, pinged = 0;
    auto erna = Player(house.port, pin, booth.ticket(1), "Erna", curseMelee);
    void pass(Player* more = null)
    {
        const from = MonoTime.currTime;
        house.step(secondsSince(start));
        worst = max(worst, secondsSince(from));
        erna.read();
        if (more)
            more.read();
        if (secondsSince(start) > pinged + 1)
        {
            pinged = secondsSince(start);
            if (erna.got(Opcode.welcome))
                erna.send(Ping(1, 0));
            if (more && more.got(Opcode.welcome) && more.link.state == LinkState.open)
                more.send(Ping(1, 0));
        }
        Thread.sleep(5.msecs);
    }
    while (!erna.got(Opcode.snapshot))
    {
        pass();
        assert(secondsSince(start) < 30);
    }

    line.freeze(true);
    worst = 0;
    const silent = MonoTime.currTime;
    /// Seconds until somebody new is told that the server cannot save.
    double turnedAway()
    {
        const from = MonoTime.currTime;
        auto bo = Player(house.port, pin, booth.ticket(2), "Bo", curseMelee);
        while (!bo.got(Opcode.goodbye))
        {
            pass(&bo);
            assert(secondsSince(from) < 12);
        }
        assert(decode!Goodbye(bo.last.body_).reason == GoodbyeReason.noStorage && bo.got(Opcode.welcome) && !bo.got(Opcode.characters));
        return secondsSince(from);
    }
    const first = turnedAway();
    assert(first > 9.5 && first < 11, text(first));             // awayMs
    while (secondsSince(silent) < 12)
        pass();
    const second = turnedAway();
    assert(second < 1, text(second));
    const heard = erna.got(Opcode.snapshot);
    pass();
    foreach (_; 0 .. 100)
        pass();
    assert(erna.got(Opcode.snapshot) > heard && !erna.got(Opcode.goodbye));

    // the longest is a try to connect that has just begun, 5 s, and the longest rest between two, 5 s
    line.freeze(false);
    const again = MonoTime.currTime;
    for (bool isThere; !isThere;)
    {
        auto bo = Player(house.port, pin, booth.ticket(2), "Bo", curseMelee);
        while (!bo.got(Opcode.snapshot) && !bo.got(Opcode.goodbye))
        {
            pass(&bo);
            assert(secondsSince(again) < 15);
        }
        isThere = bo.got(Opcode.snapshot) > 0;
        if (!isThere)
            bo.link.close();        // twenty lines from one address are all that it may have, also of those who are only being told
    }
    assert(worst < 0.5, text("a step took ", worst));
    house.close();
    while (!house.isOver)
        pass();
    assert(!house.hasFailed && lines[$ - 1].severity == Severity.info, lines[$ - 1].message);
}
