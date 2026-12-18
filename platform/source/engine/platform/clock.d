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

unittest
{
    const clock = Clock.started;
    const first = clock.seconds;
    assert(first >= 0 && clock.seconds >= first);
}
