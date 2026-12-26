/// When memory that nobody uses any more is collected. That stops the whole program, for longer than a picture may take: so it waits until nothing moves.
module engine.platform.memory;

import core.memory : GC;

/// While there is one, nothing is collected but by it. What counts is all that the program holds in the collected memory, of every thread.
struct Collecting
{
    enum ulong worth = 64 << 20;        /// ours, bytes: with less than this to win it is not worth the pause, not even in a quiet moment
    enum ulong most = 1024 << 20;       /// ours, bytes in all: from there it no longer waits for one. With what the game holds elsewhere it stays under 1.5 GB
    private enum asks = 64;             /// ours: after so many looks it asks again how much there is, which takes a tenth of a millisecond

    private ulong left;                 /// after the last time
    private ulong held, counted;        /// when it last asked, and what this thread had taken by then
    private uint looks;
    private bool holds;

    @disable this(this);

    static Collecting begun()
    {
        Collecting all;
        GC.disable();
        all.holds = true;
        all.collect();
        return all;
    }

    ~this()
    {
        if (holds)
            GC.enable();
    }

    /// Once in each picture, or in each step of a server.
    void look(bool quiet)
    {
        // What this thread takes is known at once, but not what a list takes that grows where it lies, nor what other threads take
        if (++looks % asks == 0)
            ask();
        if (isTime(held + (GC.allocatedInCurrentThread - counted), left, quiet))
            collect();
    }

    private void ask()
    {
        held = GC.stats.usedSize;
        counted = GC.allocatedInCurrentThread;
    }

    private void collect()
    {
        GC.collect();
        ask();
        left = held;
    }

    private static bool isTime(ulong now, ulong left, bool quiet) pure nothrow @nogc @safe
    {
        return now >= left + worth && (quiet || now >= most);
    }
}

@safe pure nothrow @nogc unittest // With 100 MB left the last time, 164 MB wait for a quiet moment and the most for nothing. What is all in use is not looked through again and again
{
    enum ulong mb = 1024 * 1024;
    assert(!Collecting.isTime(164 * mb - 1, 100 * mb, true) && Collecting.isTime(164 * mb, 100 * mb, true));
    assert(!Collecting.isTime(Collecting.most - 1, 100 * mb, false) && Collecting.isTime(Collecting.most, 100 * mb, false));
    assert(!Collecting.isTime(Collecting.most + 63 * mb, Collecting.most, false) && Collecting.isTime(Collecting.most + 64 * mb, Collecting.most, false));
}

unittest // In a fight 200 MB are taken and nothing is collected; the first quiet moment does it, and only once
{
    static size_t times() { return GC.profileStats.numCollections; }

    {
        auto memory = Collecting.begun;
        const before = times;
        foreach (i; 0 .. 200)
        {
            auto taken = new ubyte[1024 * 1024];
            taken[i] = 1;
            memory.look(false);
        }
        assert(times == before);
        memory.look(true);
        assert(times == before + 1);
        memory.look(true);
        assert(times == before + 1);
    }
    const after = times;
    GC.collect();
    assert(times == after + 1);
}

unittest // A list that grows where it lies is counted too: 200 lists of 0.1 MB, each grown to 1 MB, are 200 MB
{
    auto memory = Collecting.begun;
    const start = memory.held;
    foreach (_; 0 .. 200)
    {
        auto list = new ubyte[100_000];
        foreach (_2; 0 .. 9)
            list.length += 100_000;
    }
    memory.ask();
    assert(memory.held - start >= 200 * 900_000);
}
