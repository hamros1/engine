/// Many like pieces of work at once, for whoever cannot go on without them all.
module engine.platform.crew;

import core.atomic : atomicFetchAdd, atomicLoad, atomicStore;
import core.thread : Thread;
import std.algorithm : max, min;

/// So many work at once at most, with the one who asks. Ours: with more of them they wait for each other's memory, and the computer has other things to do.
private enum size_t most = 8;

/// Does the work for every number from 0 to before count, on this thread and on others, in any order, and comes back when all of it is done. One piece may not
/// touch what another one changes. What one throws is thrown here, and what has not begun by then is left undone.
void together(size_t count, scope void delegate(size_t) work)
{
    import std.parallelism : totalCPUs;

    shared size_t next;
    shared bool failed;
    void run()
    {
        scope (failure)
            atomicStore(failed, true);
        while (!atomicLoad(failed))
        {
            const number = atomicFetchAdd(next, 1);
            if (number >= count)
                return;
            work(number);
        }
    }

    // two threads of one core share what this needs, so half of them are enough
    Thread[] others;
    foreach (_; 1 .. min(count, max(totalCPUs / 2, 1), most))
        others ~= new Thread(&run).start();
    Throwable first;
    try
        run();
    catch (Throwable thrown)
        first = thrown;
    foreach (other; others)             // each of them: they look at what is on the stack of this one
        if (auto thrown = other.join(false))
            first = first ? first : thrown;
    if (first)
        throw first;
}

unittest // each number is done once, and all are done when it comes back
{
    foreach (count; [0, 1, 2, 7, 1000])
    {
        auto done = new int[count];
        together(count, (i) { done[i] += cast(int) i + 1; });
        foreach (i, one; done)
            assert(one == i + 1);
    }
}

unittest // more than one thread helps: two pieces that wait for each other both come to their end
{
    import core.time : msecs, MonoTime, seconds;
    import std.parallelism : totalCPUs;

    if (totalCPUs < 4)
        return;
    shared int here;
    const until = MonoTime.currTime + 10.seconds;
    together(2, (i) {
        atomicFetchAdd(here, 1);
        while (atomicLoad(here) < 2)
        {
            assert(MonoTime.currTime < until);
            Thread.sleep(1.msecs);
        }
    });
}

unittest // what one piece throws comes out here, after everybody has stopped
{
    import std.exception : collectExceptionMsg;

    shared int working;
    assert(collectExceptionMsg(together(200, (i) {
        atomicFetchAdd(working, 1);
        scope (exit)
            atomicFetchAdd(working, -1);
        if (i == 20)
            throw new Exception("twenty");
    })) == "twenty");
    assert(atomicLoad(working) == 0);
}
