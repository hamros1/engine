/// The server. All roles in one process. Where it can be reached stands in local/address.txt, and without that it is this computer only.
module engine.apps.server.main;

import core.sys.posix.signal : SIGINT, signal, SIGTERM;
import core.thread : Thread;
import core.time : usecs;
import engine.apps.server.house : House;
import engine.auth.tickets : TicketChecker;
import engine.assets.content : Content;
import engine.core.log : Log, LogLine;
import engine.core.time : ticksPerSecond;
import engine.net : CannotListen, developmentIdentity, Endpoint;
import engine.platform.address : serverAddress;
import engine.platform.clock : Clock, unixMs;
import engine.platform.memory : Collecting;
import engine.platform.evening : Evening;
import engine.platform.files : localSetting;
import engine.platform.securefiles : readPrivateText;
import engine.server.characters.tables : Tables;
import engine.store : Address, StoreException;
import std.conv : text;
import std.random : unpredictableSeed;
import std.stdio : stderr, stdout, writefln;

private enum ushort port = 7400;

/// For local/server/evening.txt. Milliseconds, and counted since the start.
private struct ServerLine
{
    float longestDelayMs;
    ulong sentAgain, lostLines;
    float slowestStepMs;
}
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
    if (arguments.length != 2 || arguments[1] != "--all")
    {
        stderr.writeln("From the repository: server --all\nIt is there for this computer, or for the private network of local/address.txt. Control and C ends it.");
        return 2;
    }

    const where = localSetting(".", "server/database");
    if (!where.length)
    {
        stderr.writeln("local/server/database.txt is missing. It says in which PostgreSQL database the players are kept: one line with its name, such as\n    engine\n"
            ~ "To make that database: createdb engine");
        return 1;
    }
    const ticketKey = readPrivateText("local/server/ticket.pub");
    if (!ticketKey.length)
    {
        stderr.writeln("local/server/ticket.pub is missing. The program auth makes it when it starts for the first time: start that first");
        return 1;
    }
    const log = Log(line => writeLine(line), "server");
    string ip;
    try
        ip = serverAddress(".");
    catch (Exception problem)
    {
        stderr.writeln(problem.msg);
        return 1;
    }
    try
    {
        const at = Endpoint(ip, port);
        return serve(at, new Tables(Address(where), log.named("store")), new TicketChecker(ticketKey, text(at.ip, ":", port), unixMs), log);
    }
    catch (StoreException problem)      // it cannot begin
        log.error!"the server ends: %s"(problem.msg);
    catch (CannotListen problem)
        log.error!"the server ends: %s"(problem.msg);
    return 1;
}

private int serve(Endpoint at, Tables tables, TicketChecker tickets, const Log log)
{
    import core.atomic : atomicLoad;

    scope (exit)
        if (!tables.close())
            log.error!"the database did not end in time what it was at. Nobody knows whether that is saved"();
    auto house = new House(at, developmentIdentity("local/server"), unpredictableSeed!ulong, Content.chosen("."), tables, tickets, log);
    signal(SIGINT, &end);
    signal(SIGTERM, &end);
    writefln("listening on %s:%s; the certificate's fingerprint is in local/server/fingerprint.txt", at.ip, house.port);
    stdout.flush();

    auto evening = new Evening!ServerLine(".", "server/evening", "The server: longest delay of all lines, packets sent again and lost lines since the start, slowest step of these ten seconds.");
    scope (exit)
        evening.close();
    auto memory = Collecting.begun;
    const clock = Clock.started;
    double told = 0, slowest = 0;
    ulong steps;
    size_t connections, running;
    double worst = 0;
    bool closed;
    while (!house.isOver)
    {
        if (!closed && atomicLoad(ends))
        {
            house.close();
            closed = true;
        }
        const begun = clock.seconds;
        // after a long pause it goes on from now, and does not hurry to catch up
        if (begun - double(steps) / ticksPerSecond > 0.25)
            steps = cast(ulong)(begun * ticksPerSecond);
        house.step(begun);
        memory.look(!house.running);
        steps++;
        const took = clock.seconds - begun;
        worst = worst > took ? worst : took;
        slowest = slowest > took ? slowest : took;
        if (house.connections && evening.isDue(begun - told))
        {
            const lines = house.lines;
            evening.write(ServerLine(lines.longestDelayMs, lines.resent, lines.lost, slowest * 1000));
            slowest = 0;
        }
        told = begun;
        if (house.connections != connections || house.running != running)
        {
            connections = house.connections;
            running = house.running;
            writefln("%s connected, %s matches; the slowest step took %.1f ms", connections, running, worst * 1000);
            stdout.flush();
            worst = 0;
        }
        const rest = double(steps) / ticksPerSecond - clock.seconds;
        if (rest > 0)
            Thread.sleep((cast(long)(rest * 1e6)).usecs);
    }
    return house.hasFailed ? 1 : 0;
}
