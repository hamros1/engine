/// A database on a thread of its own, which connects again by itself.
module engine.store.store;

import core.time : Duration, msecs, seconds;
import engine.core.log : Log;
import engine.platform.worker : Worker;
import engine.store.database;
import std.algorithm : min;

/// Does jobs in their order. When the connection is lost it is made again, and the job that was under way is done again from its beginning, and then those
/// behind it. So a job must be harmless when it is done twice. Without a job it asks now and then whether the connection still lives, so that a lock that went
/// with it is taken again, or somebody else is noticed who has it now.
final class Store(Job, Done)
{
    private const Address address;
    private Tap tap;
    private void delegate(Database) prepare;
    private Done delegate(Database, Job) job;
    private Log log;                /// also from the other thread
    private Database database;      /// belongs to the other thread from the first job on, until that has ended
    private Worker!(Job, Done) worker;
    private bool failed;            /// the last try. On the other thread

    /// Connects here and now, and throws if that is not possible. Prepare is called on every new connection, before any job. What it or a job throws is tried
    /// again when the trouble is lost or busy. Anything else ends the store and comes out of take.
    this(const Address address, void delegate(Database) prepare, Done delegate(Database, Job) job, Log log, Tap tap = null)
    {
        this.address = address;
        this.prepare = prepare;
        this.job = job;
        this.log = log;
        this.tap = tap;
        connect();
        worker = new Worker!(Job, Done)(&work, &watch, watchMs.msecs);
    }

    void give(Job job)
    {
        worker.give(job);
    }

    bool take(out Done done)
    {
        return worker.take(done);
    }

    /// Throws what take would throw now, also when there is nothing to take.
    void check()
    {
        worker.check();
    }

    /// Jobs that are not done are dropped. Waits for the one under way, but no longer than one answer may take, and says whether it is over. If not, nobody knows
    /// what became of that job.
    bool close()
    {
        if (!worker.end(answerMs.msecs))
            return false;
        disconnect();
        return true;
    }

    private void connect()
    {
        database = new Database(address, tap);
        scope (failure)
            disconnect();
        prepare(database);
    }

    private void disconnect()
    {
        if (database)
            database.close();
        database = null;
    }

    private Done work(Job one)
    {
        Backoff backoff;
        for (;;)
            try
            {
                if (!database)
                    connect();
                auto done = job(database, one);
                works();
                return done;
            }
            catch (StoreException problem)
            {
                bear(problem);
                if (!worker.pause(backoff.next))
                    throw problem;              // the server ends
            }
    }

    /// Nothing is to be done. One try to connect again, and the next one the next time.
    private void watch()
    {
        try
        {
            if (database)
                try
                {
                    database.ping();
                    return works();
                }
                catch (StoreException problem)
                {
                    bear(problem);
                    if (database)
                        return;                 // busy
                }
            connect();
            works();
        }
        catch (StoreException problem)
            bear(problem);
    }

    private void works()
    {
        if (failed)
            log.info!"the database answers again"();
        failed = false;
    }

    /// Throws it when trying again would not help.
    private void bear(StoreException problem)
    {
        if (problem.trouble == Trouble.lost)
            disconnect();
        else if (problem.trouble != Trouble.busy)
            throw problem;
        if (!failed)
            log.warning!"the database: %s"(problem.msg);
        failed = true;
    }
}

/// So long without a job, and it asks whether the connection lives. Ours.
private enum watchMs = 1000;

/// 0.25 s, doubling to 5 (docs/PLANS.md, section 31).
private struct Backoff
{
    private Duration now = 250.msecs;

    Duration next() pure nothrow @nogc @safe
    {
        const result = now;
        now = min(now * 2, 5.seconds);
        return result;
    }
}

@safe pure unittest
{
    Backoff backoff;
    foreach (ms; [250, 500, 1000, 2000, 4000, 5000, 5000])
        assert(backoff.next == ms.msecs);
}
