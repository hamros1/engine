/// When memory that nobody uses any more is collected. That stops the whole program, for longer than a picture may take: so it waits until nothing moves.
module engine.platform.memory;

import core.memory : GC;

/// While there is one, nothing is collected but by it. For the thread that takes nearly all: what other threads take is collected along with the rest,
/// but does not count.
struct Collecting
{
    enum ulong worth = 64 << 20;        /// ours, bytes: with less than this to win it is not worth the pause, not even in a quiet moment
    enum ulong most = 1 << 30;          /// ours, bytes: after so much it no longer waits for one, so that the memory cannot grow without end

    private ulong before;               /// taken until the last time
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
        if (isTime(GC.allocatedInCurrentThread - before, quiet))
            collect();
    }

    private void collect()
    {
        GC.collect();
        before = GC.allocatedInCurrentThread;
    }

    private static bool isTime(ulong taken, bool quiet) pure nothrow @nogc @safe
    {
        return taken >= (quiet ? worth : most);
    }
}

@safe pure nothrow @nogc unittest // 64 MB wait for a quiet moment, 1024 MB for nothing
{
    enum ulong mb = 1024 * 1024;
    assert(!Collecting.isTime(64 * mb - 1, true) && Collecting.isTime(64 * mb, true));
    assert(!Collecting.isTime(1024 * mb - 1, false) && Collecting.isTime(1024 * mb, false));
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
