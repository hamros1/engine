/// The server. All roles in one process, reachable from this machine only.
module engine.apps.server.main;

import core.sys.posix.signal : SIGINT, signal, SIGTERM;
import core.thread : Thread;
import core.time : usecs;
import engine.apps.server.house : House;
import engine.core.time : ticksPerSecond;
import engine.net : developmentIdentity;
import engine.platform.clock : Clock;
import std.conv : ConvException, to;
import std.random : unpredictableSeed;
import std.stdio : stderr, stdout, writefln;

private enum ushort usualPort = 7400;
private shared bool ends;

private extern (C) void end(int) nothrow @nogc
{
    import core.atomic : atomicStore;

    atomicStore(ends, true);
}

int main(string[] arguments)
{
    import core.atomic : atomicLoad;

    const trial = arguments.length > 2 && arguments[2] == "--trial";
    const count = arguments.length - trial;
    ushort port = usualPort;
    try
    {
        if (count < 2 || count > 3 || arguments[1] != "--all")
            throw new ConvException("");
        if (count == 3)
            port = arguments[$ - 1].to!ushort;
    }
    catch (ConvException)
    {
        stderr.writeln("From the repository: server --all [--trial] [PORT]\nIt listens on this machine only. Control and C ends it.");
        return 2;
    }

    auto house = new House(".", port, developmentIdentity("local/server"), unpredictableSeed!ulong, trial);
    signal(SIGINT, &end);
    signal(SIGTERM, &end);
    writefln("listening on 127.0.0.1:%s; the certificate's fingerprint is in local/server/fingerprint.txt", house.port);

    const clock = Clock.started;
    ulong steps;
    size_t connections, running;
    double worst = 0;
    double until = double.infinity;
    while (clock.seconds < until)
    {
        if (until == double.infinity && atomicLoad(ends))
        {
            house.close();
            until = clock.seconds + 0.2;
        }
        const begun = clock.seconds;
        // after a long pause it goes on from now, and does not hurry to catch up
        if (begun - double(steps) / ticksPerSecond > 0.25)
            steps = cast(ulong)(begun * ticksPerSecond);
        house.step(begun);
        steps++;
        worst = worst > clock.seconds - begun ? worst : clock.seconds - begun;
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
    return 0;
}
