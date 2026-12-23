/// Records in PostgreSQL. Each change is one transaction, on the thread of its store.
module engine.server.characters.tables;

import engine.core.log : Log;
import engine.game.defs : ClassId;
import engine.server.characters.records;
import engine.store;
import std.conv : text;
import std.uni : toLower;

private immutable SchemaStep[] schema = [SchemaStep(1, import("0001_first.sql"))];

final class Tables : Records
{
    private Store!(const Request, Answer) store;
    private ulong asked, given, upTo;       /// requests, answers, and the requests that may be answered in this taking
    private bool taking;
    // on the other thread, or before there is one
    private bool begun;
    private uint run;
    private int serving;                /// the process at the other end of the last connection that had the lock, and when that began
    private string servingSince;

    /// Throws when there is no such database, when it does not fit this program, or when another server has it.
    this(const Address address, const Log log, Tap tap = null)
    {
        store = new Store!(const Request, Answer)(address, &prepare, &answered, log, tap);
    }

    void ask(const Request request)
    {
        asked++;
        store.give(request);
    }

    /// Throws when another server has taken the database over, also when nothing was asked.
    bool next(out Answer answer)
    {
        if (!taking)
        {
            taking = true;
            upTo = asked;
        }
        if (given == upTo)
        {
            taking = false;
            store.check();
            return false;
        }
        if (!store.take(answer))
            return taking = false;
        given++;
        return true;
    }

    /// The last thing that is done with it. False if the database did not let go in time.
    bool close()
    {
        return store.close();
    }

    private void prepare(Database database)
    {
        if (!database.lock("engine server"))
        {
            if (!begun)
                throw new StoreException(Trouble.over, "another server is running on this database");
            checkNewest(database);
            // On a line that went silent PostgreSQL may not know for hours that nobody is there. Its number alone could be somebody else's by now
            database.run("select pg_terminate_backend(pid) from pg_stat_activity where pid = $1 and backend_start::text = $2", serving, servingSince);
            throw new StoreException(Trouble.lost, "the old connection still has the lock");
        }
        serving = database.process;
        servingSince = database.run("select backend_start::text from pg_stat_activity where pid = pg_backend_pid()").get(0, 0);
        bringUp(database, schema);
        checkNewest(database);
        begun = true;
    }

    private void checkNewest(Database database)
    {
        if (run && database.run("select max(run) from server_runs").get!uint(0, 0) != run)
            throw new StoreException(Trouble.over, "another server has taken this database over");
    }

    private Answer answered(Database database, const Request request)
    {
        Answer answer = {request: request};
        try
            database.transaction({
                checkNewest(database);
                final switch (request.kind)
                {
                case Request.Kind.run:
                    answer.run = database.run("insert into server_runs default values returning run").get!uint(0, 0);
                    break;
                case Request.Kind.account:
                    answer.account = accountOf(database, request.name);
                    break;
                case Request.Kind.character:
                    answer.account = request.account;
                    answer.character = characterOf(database, request);
                    break;
                case Request.Kind.matchEnded:
                    count(database, request.end, answer);
                    break;
                }
            });
        catch (StoreException problem)
        {
            if (problem.trouble != Trouble.refused)
                throw problem;
            Answer refused = {request: request, fault: problem.msg};
            return refused;
        }
        if (request.kind == Request.Kind.run)
            run = answer.run;
        return answer;
    }
}

private ulong accountOf(Database database, string name)
{
    const key = name.toLower;
    const known = database.run("select account from characters where name_key = $1", key);
    if (known.length)
        return known.get!ulong(0, 0);
    const account = database.run("insert into players (development_name) values ($1) returning account", name).get!ulong(0, 0);
    database.run("insert into characters (account, name, name_key, class) values ($1, $2, $3, 0)", account, name, key);
    return account;
}

private Character characterOf(Database database, const Request request)
{
    const rows = database.run("update characters set class = $2, last_seen_at = now() where account = $1 returning name, id, matches_played",
        request.account, request.class_.value);
    if (!rows.length)
        throw new StoreException(Trouble.refused, text("there is no account ", request.account));
    return Character(rows.get(0, 0), request.class_, 0, rows.get!ulong(0, 1), rows.get!uint(0, 2));
}

private void count(Database database, const AreaEnd end, ref Answer answer)
{
    answer.result = Result.already;
    answer.played = null;
    foreach (ref part; end.parts)
    {
        const isNew = database.run("insert into receipts (run, area, account) values ($1, $2, $3) on conflict do nothing", end.area.run, end.area.area, part.account).changed;
        if (isNew)
            answer.result = Result.done;
        const rows = isNew ? database.run("update characters set matches_played = matches_played + 1 where account = $1 returning matches_played", part.account)
            : database.run("select matches_played from characters where account = $1", part.account);
        if (!rows.length)
            throw new StoreException(Trouble.refused, text("there is no account ", part.account));
        answer.played ~= rows.get!uint(0, 0);
    }
}
