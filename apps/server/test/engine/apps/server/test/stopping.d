/// The server ends: nobody new comes, and it goes on until everything is saved, but not for ever. With the real row for saving.
module engine.apps.server.test.stopping;

import engine.apps.server.house : House;
import engine.apps.server.test.playing : Player;
import engine.assets.content : Content;
import engine.core.log : Log, LogLine, Severity;
import engine.net;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.characters : Answer, Records, Request;
import engine.server.characters.memory : Memory;
import std.algorithm : canFind, count, filter, map;
import std.array : array;

/// Memory that can go away. What it was asked before that is lost for whoever asked, unless it comes back.
private final class Leaving : Records
{
    private Memory memory;
    bool gone;
    size_t asked;

    this() { memory = new Memory; }

    void ask(const Request request)
    {
        asked++;
        memory.ask(request);
    }

    bool next(out Answer answer)
    {
        return !gone && memory.next(answer);
    }
}

private final class Ending
{
    House house;
    Leaving records;
    LogLine[] lines;
    Player guest;
    double now = 0;

    /// Somebody has asked to log in as Erna, and the answer is on its way.
    static Ending begun()
    {
        import core.thread : Thread;
        import core.time : msecs;

        auto ending = new Ending;
        auto folder = TemporaryDirectory.create;
        const identity = developmentIdentity(folder.path);
        ending.records = new Leaving;
        ending.house = new House(0, identity, 1, Content.named("../..", "free"), ending.records, Log((const LogLine line) { ending.lines ~= line; }, "server"));
        ending.guest = Player(ending.house.port, certificateFingerprint(identity.certificatePem), "Erna/curse_melee");
        ending.step();
        ending.records.gone = true;                 // it knows its run already
        foreach (_; 0 .. 5000)
        {
            if (ending.records.asked == 2)
                return ending;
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
        return lines.filter!(line => line.severity == Severity.error && line.message.canFind("not saved")).map!(line => line.message).array;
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

unittest // The database does not answer: 30 s, and the log says what was not saved. It is slow after 2 s and away after 10
{
    auto ending = Ending.begun;
    const took = ending.close();
    assert(took > 29.99 && took < 30.05);
    assert(ending.losses == ["not saved: the name Erna"]);
    assert(ending.lines.map!(line => line.severity).array == [Severity.warning, Severity.error, Severity.error]);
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
