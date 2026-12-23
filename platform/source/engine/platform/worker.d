/// Work that may take long, on a thread of its own: a queue in and a queue out.
module engine.platform.worker;

import core.sync.condition : Condition;
import core.sync.mutex : Mutex;
import core.thread : Thread;
import core.time : Duration, MonoTime;

/// Does one job after the other, in the order in which they were given. Whoever gives them never waits for the work, only for the moment in which the
/// other side touches a queue. What lies in a job or a result belongs to the other side from then on: nobody changes it any more.
final class Worker(Job, Done)
{
    private Mutex door;             /// before everything below that both sides touch
    private Condition changed;
    private Job[] jobs;
    private Done[] results;
    private Throwable failure;
    private bool ends, over;
    private Done delegate(Job) work;
    private void delegate() idle;
    private const Duration every;
    private Thread thread;

    /// The work is done on the thread, and may touch nothing that others use. Idle is done there too, each time that no job has come for so long.
    this(Done delegate(Job) work, void delegate() idle = null, Duration every = Duration.max)
    {
        this.work = work;
        this.idle = idle;
        this.every = every;
        door = new Mutex;
        changed = new Condition(door);
        thread = new Thread(&run);
        thread.isDaemon = true;     // work that never comes back cannot keep the program from ending
        thread.start();
    }

    void give(Job job)
    {
        synchronized (door)
        {
            jobs ~= job;
            changed.notifyAll();
        }
    }

    /// The next result, or false if there is none now. If the work threw something, that is thrown here, after the results before it. Nothing is done after it.
    bool take(out Done done)
    {
        synchronized (door)
        {
            if (results.length)
            {
                done = results[0];
                results = results[1 .. $];
                return true;
            }
            if (failure)
                throw failure;
            return false;
        }
    }

    /// Throws what take would throw now, and takes nothing.
    void check()
    {
        synchronized (door)
            if (failure && !results.length)
                throw failure;
    }

    /// For the work itself, between two tries: waits so long, or until the worker is to end. Then it says false.
    bool pause(Duration time)
    {
        const until = MonoTime.currTime + time;
        synchronized (door)
        {
            for (auto left = time; !ends && left > Duration.zero; left = until - MonoTime.currTime)
                changed.wait(left);
            return !ends;
        }
    }

    /// The job that it is at is its last one. Waits for that, but no longer than so long, and says whether it is over. It can be asked again.
    bool end(Duration most)
    {
        const until = MonoTime.currTime + most;
        synchronized (door)
        {
            ends = true;
            changed.notifyAll();
            for (auto left = most; !over && left > Duration.zero; left = until - MonoTime.currTime)
                changed.wait(left);
            if (!over)
                return false;
        }
        thread.join(false);
        return true;
    }

    private void run()
    {
        scope (exit)
            synchronized (door)
            {
                over = true;
                changed.notifyAll();
            }
        for (;;)
        {
            Job[] one;              // a slice, since a job may be const
            synchronized (door)
            {
                while (!ends && !jobs.length)
                    if (!idle)
                        changed.wait();
                    else if (!changed.wait(every))
                        break;
                if (ends)
                    return;
                if (jobs.length)
                {
                    one = jobs[0 .. 1];
                    jobs = jobs[1 .. $];
                }
            }
            try
            {
                if (!one.length)
                {
                    idle();
                    continue;
                }
                auto done = work(one[0]);
                synchronized (door)
                    results ~= done;
            }
            catch (Throwable thrown)        // also an Error: the owner must hear of it, or it would wait for ever
            {
                synchronized (door)
                    failure = thrown;
                return;
            }
        }
    }
}

version (unittest)
{
    import core.sync.semaphore : Semaphore;
    import core.time : msecs, seconds;

    /// Fails instead of waiting for ever.
    private Done await(Job, Done)(Worker!(Job, Done) worker)
    {
        Done done;
        foreach (_; 0 .. 10_000)
        {
            if (worker.take(done))
                return done;
            Thread.sleep(1.msecs);
        }
        assert(0, "no result in 10 s");
    }
}

unittest // Results come in the order of the jobs, from another thread, and an idle worker ends at once
{
    import std.conv : text;

    const here = Thread.getThis.id;
    auto worker = new Worker!(int, string)((int number) {
        assert(Thread.getThis.id != here);
        return text(number * 2);
    });
    foreach (i; 0 .. 1000)
        worker.give(i);
    foreach (i; 0 .. 1000)
        assert(worker.await == text(i * 2));
    string none;
    assert(!worker.take(none) && worker.end(5.seconds) && worker.end(5.seconds));
}

unittest // While the work hangs, giving and taking come back all the same. It ends after the job that it is at, and the others are not begun
{
    auto begun = new Semaphore, goOn = new Semaphore;
    int count;
    auto worker = new Worker!(int, int)((int number) {
        count++;
        begun.notify();
        goOn.wait();
        return number;
    });
    int done;
    foreach (i; 0 .. 1000)
    {
        worker.give(i);
        assert(!worker.take(done));
    }
    begun.wait();
    assert(!worker.end(Duration.zero) && !worker.end(5.msecs));
    goOn.notify();
    assert(worker.end(5.seconds));
    assert(worker.take(done) && done == 0 && !worker.take(done) && count == 1);
}

unittest // What the work throws comes out where the results do, after those before it
{
    import std.exception : collectExceptionMsg;

    auto worker = new Worker!(int, int)((int number) {
        if (number == 2)
            throw new Exception("two");
        return number;
    });
    foreach (i; 1 .. 4)
        worker.give(i);
    int done;
    assert(worker.await == 1);
    assert(collectExceptionMsg(worker.await) == "two" && collectExceptionMsg(worker.take(done)) == "two");
    assert(worker.end(5.seconds));
}

unittest // Without a job it does something else now and then, and what that throws comes out too, without a job
{
    import std.exception : collectExceptionMsg;

    int idle;
    auto worker = new Worker!(int, int)((int number) => number + idle, {
        if (++idle == 3)
            throw new Exception("three");
    }, 20.msecs);
    worker.give(100);
    assert(worker.await >= 100);
    foreach (_; 0 .. 5000)
    {
        if (collectExceptionMsg(worker.check()) == "three")
        {
            assert(idle == 3 && worker.end(5.seconds));
            return;
        }
        Thread.sleep(1.msecs);
    }
    assert(0, "it was never idle");
}

unittest // A pause ends when its time is over, and at once when the worker is to end
{
    Worker!(Duration, bool) worker;
    auto known = new Semaphore, begun = new Semaphore;
    worker = new Worker!(Duration, bool)((Duration time) {
        known.wait();
        begun.notify();
        return worker.pause(time);
    });
    known.notify();
    worker.give(1.msecs);
    assert(worker.await);
    begun.wait();
    worker.give(1000.seconds);
    known.notify();
    begun.wait();
    bool went;
    assert(worker.end(5.seconds) && worker.take(went) && !went);
}
