/// Time that only goes forward.
module engine.platform.clock;

import core.time : MonoTime;

struct Clock
{
    private MonoTime start;

    static Clock started()
    {
        return Clock(MonoTime.currTime);
    }

    double seconds() const
    {
        return (MonoTime.currTime - start).total!"hnsecs" / 1e7;
    }
}

/// Of the calendar, in milliseconds since 1970. It can be set back, so nothing is measured with it.
long unixMs()
{
    import std.datetime.systime : SysClock = Clock, unixTimeToStdTime;

    return (SysClock.currStdTime - unixTimeToStdTime(0)) / 10_000;
}

unittest
{
    const clock = Clock.started;
    const first = clock.seconds;
    assert(first >= 0 && clock.seconds >= first);
}
