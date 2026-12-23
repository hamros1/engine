/// One connection to PostgreSQL. Every call waits, but never for longer than our own limits, so it belongs on the thread of a Store. Only one thread at a
/// time may use it.
module engine.store.database;

import core.time : Duration, MonoTime, msecs;
import engine.platform.sockets : awaitSocket;
import engine.store.libpq;
import std.algorithm : startsWith;
import std.conv : text, to;
import std.string : fromStringz, strip, toStringz;

/// What to do about an error.
enum Trouble
{
    lost,       /// the connection is gone, and nobody knows whether the last statement was done: connect again and ask again
    busy,       /// nothing was done, because of a lock, a limit or a full machine: ask again later
    refused,    /// nothing was done, and asking again would not help: a fault of ours
    over,       /// another server has this database now
}

class StoreException : Exception
{
    const Trouble trouble;

    this(Trouble trouble, string message)
    {
        super(message);
        this.trouble = trouble;
    }
}

/// Which database. Where is what stands in a setting: the name of one, or libpq's "host=... dbname=...". A name takes the place of the one that is in it.
struct Address
{
    string where, name;
}

/// For tests: hears of each statement before it is sent and after it is done, and may break something then.
alias Tap = void delegate(string sql, bool done);

/// What a statement gave.
struct Rows
{
    private string[][] cells;       /// null is null
    size_t changed;                 /// rows that it wrote or gave

    size_t length() const
    {
        return cells.length;
    }

    T get(T = string)(size_t row, size_t column) const
    {
        return cells[row][column].to!T;
    }
}

/// The limits of a connection. Agreed in docs/PLANS.md, section 31.
package enum statementMs = 5000, lockMs = 2000, transactionMs = 10_000;

/// Ours, for a line that has gone silent, on which PostgreSQL's limits say nothing: to connect, and to hear the whole answer to what was sent. The second is
/// longer than statementMs, so that PostgreSQL speaks first when the line is well.
enum connectMs = 5000, answerMs = 7000;

final class Database
{
    private PGconn* link;
    private Tap tap;

    this(const Address address, Tap tap = null)
    {
        this.tap = tap;
        // PostgreSQL 16 has no limit for a whole transaction, only for one in which nothing happens
        const options = text("-c statement_timeout=", statementMs, " -c lock_timeout=", lockMs, " -c idle_in_transaction_session_timeout=", transactionMs,
            " -c client_min_messages=warning");
        const(char)*[5] names = ["dbname", "options", "client_encoding", "dbname", null];
        const(char)*[5] values = [address.where.toStringz, options.toStringz, "UTF8", address.name.length ? address.name.toStringz : null, null];     // null leaves out
        const until = MonoTime.currTime + connectMs.msecs;
        link = PQconnectStartParams(names.ptr, values.ptr, 1);
        int next = link && PQstatus(link) != connectionBad ? pollWriting : 0;
        while (next == pollReading || next == pollWriting)
        {
            await(next == pollReading, next == pollWriting, until, "no connection");
            next = PQconnectPoll(link);
        }
        // from here on not even its end waits for the line
        if (next != pollOk || PQsetnonblocking(link, 1) != 0)
        {
            const why = link ? PQerrorMessage(link).fromStringz.strip.idup : "no memory";
            close();
            throw new StoreException(Trouble.lost, why);
        }
    }

    /// Whoever made it closes it. It lets go of its lock.
    void close()
    {
        if (link)
            PQfinish(link);
        link = null;
    }

    /// The number of the process that serves this connection.
    int process() const
    {
        return PQbackendPID(link);
    }

    /// One statement. The values are $1, $2 and so on in it, and never part of its text.
    Rows run(Args...)(string sql, const Args args)
    {
        string[Args.length] values;
        foreach (i, ref arg; args)
            values[i] = text(arg);
        return send(sql, values[]);
    }

    /// Several statements at once, without values.
    void script(string sql)
    {
        about(sql, false);
        taken(answer(PQsendQuery(link, sql.toStringz)));
        about(sql, true);
    }

    /// All of it or nothing. Whoever hears of no error can say that it is saved.
    void transaction(scope void delegate() body_)
    {
        run("begin");
        try
            body_();
        catch (Exception problem)
        {
            if (PQstatus(link) == connectionOk)
                try
                    PQclear(answer(PQsendQuery(link, "rollback")));
                catch (StoreException) {}       // the line is closed now, and PostgreSQL rolls back by itself
            throw problem;
        }
        const sql = "commit";
        about(sql, false);
        auto result = answer(PQsendQuery(link, sql.toStringz));
        const did = result ? PQcmdStatus(result).fromStringz.idup : "";
        taken(result);
        if (did != "COMMIT")
            throw new StoreException(Trouble.refused, "the transaction had failed before its end");
        about(sql, true);
    }

    /// Throws when the connection is gone. No Tap hears of it.
    void ping()
    {
        taken(answer(PQsendQuery(link, "select 1")));
    }

    /// For as long as this connection lives nobody else gets the lock of this name in this database.
    bool lock(string name)
    {
        return run("select pg_try_advisory_lock(hashtextextended($1, 0))", name).get(0, 0) == "t";
    }

    private Rows send(string sql, const string[] values)
    {
        import std.algorithm : canFind, map;
        import std.array : array;

        foreach (value; values)
            if (value.canFind('\0'))
                throw new StoreException(Trouble.refused, "a value has a zero in it, which PostgreSQL cannot keep");
        about(sql, false);
        const pointers = values.map!(value => value.toStringz).array;
        auto rows = taken(answer(PQsendQueryParams(link, sql.toStringz, cast(int) values.length, null, pointers.ptr, null, null, 0)));
        about(sql, true);
        return rows;
    }

    /// To what was just sent: the first error, or else the last result. Null when nothing could be sent.
    private PGresult* answer(int sent)
    {
        if (!sent)
            return null;
        const until = MonoTime.currTime + answerMs.msecs;
        PGresult* result;
        scope (failure)
            PQclear(result);
        while (PQflush(link) == 1)
        {
            await(true, true, until, "no answer");
            if (!PQconsumeInput(link))
                break;
        }
        for (;;)
        {
            while (PQisBusy(link))
            {
                await(true, false, until, "no answer");
                if (!PQconsumeInput(link))
                    break;                      // the next result says what is wrong
            }
            auto next = PQgetResult(link);
            if (!next)
                return result;
            const isFirstError = result && PQresultStatus(result) != commandOk && PQresultStatus(result) != tuplesOk;
            PQclear(isFirstError ? next : result);
            if (!isFirstError)
                result = next;
        }
    }

    /// Closes the connection when nothing comes until then.
    private void await(bool toRead, bool toWrite, MonoTime until, string what)
    {
        const left = until - MonoTime.currTime;
        if (left > Duration.zero && awaitSocket(PQsocket(link), toRead, toWrite, left))
            return;
        close();
        throw new StoreException(Trouble.lost, text(what, " in time"));
    }

    /// Copies what is in it, frees it, and throws what went wrong.
    private Rows taken(PGresult* result)
    {
        scope (exit)
            PQclear(result);
        const status = result ? PQresultStatus(result) : -1;
        if (status != commandOk && status != tuplesOk)
        {
            const why = (result ? PQresultErrorMessage(result) : PQerrorMessage(link)).fromStringz.strip.idup;
            const state = result ? PQresultErrorField(result, sqlState).fromStringz.idup : "";
            throw new StoreException(troubleOf(state, PQstatus(link) == connectionOk), state.length ? text(why, " (", state, ")") : why);
        }
        Rows rows;
        foreach (row; 0 .. PQntuples(result))
        {
            string[] cells;
            foreach (column; 0 .. PQnfields(result))
                cells ~= PQgetisnull(result, row, column) ? null : PQgetvalue(result, row, column)[0 .. PQgetlength(result, row, column)].idup;
            rows.cells ~= cells;
        }
        const changed = PQcmdTuples(result).fromStringz;
        rows.changed = changed.length ? changed.to!size_t : 0;
        return rows;
    }

    private void about(string sql, bool done)
    {
        if (tap)
            tap(sql, done);
    }
}

/// By PostgreSQL's code for the error (documentation, appendix A). The first two letters are its class.
private Trouble troubleOf(string state, bool isConnected) pure @safe
{
    if (!isConnected)
        return Trouble.lost;
    if (state == "57014")               // the limit of a statement
        return Trouble.busy;
    foreach (class_; ["08", "57", "25P03"])     // the connection, somebody stops the database, a transaction that stood still
        if (state.startsWith(class_))
            return Trouble.lost;
    foreach (class_; ["40", "55", "53", "58"])  // two at once, a lock, no room or memory, the disk
        if (state.startsWith(class_))
            return Trouble.busy;
    return Trouble.refused;
}

@safe pure unittest
{
    assert(troubleOf("", false) == Trouble.lost && troubleOf("23505", false) == Trouble.lost);
    assert(troubleOf("57P01", true) == Trouble.lost && troubleOf("08006", true) == Trouble.lost);
    assert(troubleOf("57014", true) == Trouble.busy && troubleOf("40P01", true) == Trouble.busy && troubleOf("55P03", true) == Trouble.busy && troubleOf("53100", true) == Trouble.busy);
    assert(troubleOf("23505", true) == Trouble.refused && troubleOf("42601", true) == Trouble.refused && troubleOf("", true) == Trouble.refused);
}
