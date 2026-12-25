/// Logs people in. Where it can be reached stands in local/address.txt, and without that it is this computer only.
module engine.apps.auth.main;

import core.sys.posix.signal : SIGINT, signal, SIGTERM;
import core.thread : Thread;
import core.time : msecs;
import engine.apps.auth.post : Post;
import engine.apps.auth.rows : AuthTables, commonPasswords;
import engine.assets.content : Content;
import engine.auth;
import engine.core.log : Log, LogLine;
import engine.net : CannotListen, developmentIdentity, Endpoint;
import engine.platform.address : serverAddress;
import engine.platform.clock : Clock;
import engine.platform.files : localSetting;
import engine.platform.securefiles : readPrivateText, writePrivateText;
import engine.store : Address, StoreException;
import std.conv : text;
import std.stdio : stderr, stdout, writeln;

private enum ushort port = 7401, gatePort = 7400;
private shared bool ends;

private extern (C) void end(int) nothrow @nogc
{
    import core.atomic : atomicStore;

    atomicStore(ends, true);
}

private void writeLine(const LogLine line) @trusted
{
    import std.datetime.systime : Clock;

    stderr.writefln("%s %s, %s: %s", Clock.currTime.toISOExtString(0), line.severity, line.source, line.message);
}

int main(string[] arguments)
{
    if (arguments.length > 1)
    {
        stderr.writeln("From the repository: auth\nIt logs people in, for this computer or for the private network of local/address.txt. Control and C ends it.");
        return 2;
    }
    const where = localSetting(".", "auth/database");
    if (!where.length)
    {
        stderr.writeln("local/auth/database.txt is missing. It says in which PostgreSQL database the accounts are kept: one line with its name, such as\n    engine_auth\n"
            ~ "To make that database: createdb engine_auth");
        return 1;
    }
    string ip;
    try
        ip = serverAddress(".");
    catch (Exception problem)
    {
        stderr.writeln(problem.msg);
        return 1;
    }
    const log = Log(line => writeLine(line), "auth");
    Desk desk;
    scope (exit)
        if (desk)
            desk.close();
    try
    {
        const gate = text(ip, ":", gatePort);       // the gate that the tickets are for, as clients reach it
        auto post = new Post("local/auth/mail");
        desk = new Desk(Address(where), Content.chosen(".").load!AuthTables.limits[0], commonPasswords, ticketKey, gate, &post.send, log);
        auto door = new Door(Endpoint(ip, port), developmentIdentity("local/auth"), desk);
        scope (exit)
            door.close();
        signal(SIGINT, &end);
        signal(SIGTERM, &end);
        writeln("listening on ", ip, ":", door.port, "\nNobody sends mail yet: each one is a file in local/auth/mail");
        stdout.flush();
        run(door);
        return 0;
    }
    catch (StoreException problem)
        log.error!"auth ends: %s"(problem.msg);
    catch (CannotListen problem)
        log.error!"auth ends: %s"(problem.msg);
    return 1;
}

private void run(Door door)
{
    import core.atomic : atomicLoad;

    const clock = Clock.started;
    while (!atomicLoad(ends))
    {
        door.step(clock.seconds);
        Thread.sleep(5.msecs);
    }
}

/// Made at the first start. The gate gets the half with which it can check tickets, but make none.
private string ticketKey()
{
    enum secret = "local/auth/ticket.key", open = "local/server/ticket.pub";
    auto key = readPrivateText(secret);
    if (!key.length)
        writePrivateText(secret, key = newTicketKey);
    if (readPrivateText(open) != publicHalf(key))
        writePrivateText(open, publicHalf(key));
    return key;
}
