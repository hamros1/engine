/// A database on a thread of its own, which connects again by itself.
module engine.store.store;

import core.time : Duration, msecs, seconds;
import engine.core.log : Log;
import engine.platform.worker : Worker;
import engine.store.database;
import std.algorithm : min;

/// Does jobs in their order. When the connection is lost it is made again, and the job that was under way is done again from its beginning, and then those
/// behind it. So a job must be harmless when it is done twice.
final class Store(Job, Done)
{
    private const Address address;
    private Tap tap;
    private void delegate(Database) prepare;
    private Done delegate(Database, Job) job;
    private Log log;                /// also from the other thread
    private Database database;      /// belongs to the other thread from the first job on, until that has ended
    private Worker!(Job, Done) worker;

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
        worker = new Worker!(Job, Done)(&work);
    }

    void give(Job job)
    {
        worker.give(job);
    }

    bool take(out Done done)
    {
        return worker.take(done);
    }

    /// Jobs that are not done are dropped. Waits for the one under way, but no longer than one statement may take, and says whether it is over.
    bool close()
    {
        if (!worker.end(statementMs.msecs))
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
        bool failed;
        for (;;)
            try
            {
                if (!database)
                    connect();
                auto done = job(database, one);
                if (failed)
                    log.info!"the database answers again"();
                return done;
            }
            catch (StoreException problem)
            {
                if (problem.trouble == Trouble.lost)
                    disconnect();
                else if (problem.trouble != Trouble.busy)
                    throw problem;
                if (!failed)
                    log.warning!"the database: %s"(problem.msg);
                failed = true;
                if (!worker.pause(backoff.next))
                    throw problem;              // the server ends
            }
    }
}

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
