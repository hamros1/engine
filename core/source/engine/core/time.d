/// Simulation time. It is counted in steps, and never read from a clock.
module engine.core.time;

import engine.core.ids : plainHash;

/// The simulation step is the same everywhere; see SERVER.md, "Areas".
enum ticksPerSecond = 60;

/// A length of time.
struct Ticks
{
    long count;

    Ticks opBinary(string op)(Ticks other) const pure nothrow @nogc @safe
    if (op == "+" || op == "-")
    {
        return Ticks(mixin("count " ~ op ~ " other.count"));
    }

    bool opEquals(const Ticks other) const pure nothrow @nogc @safe
    {
        return count == other.count;
    }

    size_t toHash() const pure nothrow @nogc @safe
    {
        return plainHash(count);
    }

    int opCmp(const Ticks other) const pure nothrow @nogc @safe
    {
        return (count > other.count) - (count < other.count);
    }
}

/// A moment: steps since the simulation began.
struct Tick
{
    long number;

    Tick opBinary(string op)(Ticks length) const pure nothrow @nogc @safe
    if (op == "+" || op == "-")
    {
        return Tick(mixin("number " ~ op ~ " length.count"));
    }

    Ticks opBinary(string op : "-")(Tick earlier) const pure nothrow @nogc @safe
    {
        return Ticks(number - earlier.number);
    }

    bool opEquals(const Tick other) const pure nothrow @nogc @safe
    {
        return number == other.number;
    }

    size_t toHash() const pure nothrow @nogc @safe
    {
        return plainHash(number);
    }

    int opCmp(const Tick other) const pure nothrow @nogc @safe
    {
        return (number > other.number) - (number < other.number);
    }
}

/// Converts data, which is written in milliseconds. Rounds up: nothing ends before its stated time.
Ticks fromMs(uint ms) pure nothrow @nogc @safe
{
    return Ticks((long(ms) * ticksPerSecond + 999) / 1000);
}

/// Whole milliseconds, rounded down, so that fromMs gives the same steps again. Nothing below 0, and no more than fits.
uint toMs(Ticks length) pure nothrow @nogc @safe
{
    if (length.count <= 0)
        return 0;
    const ms = length.count >= long.max / 1000 ? long.max : length.count * 1000 / ticksPerSecond;
    return ms > uint.max ? uint.max : cast(uint) ms;
}

@safe pure nothrow @nogc unittest
{
    assert(fromMs(0) == Ticks(0));
    assert(fromMs(1) == Ticks(1));
    assert(fromMs(1500) == Ticks(90));
    assert(fromMs(1501) == Ticks(91));
    assert(fromMs(uint.max).count == 257_698_038);

    assert(toMs(Ticks(90)) == 1500 && toMs(Ticks(1)) == 16 && toMs(Ticks(-5)) == 0 && toMs(Ticks(long.max)) == uint.max);
    foreach (count; 0 .. 1000)
        assert(fromMs(toMs(Ticks(count))) == Ticks(count));

    const start = Tick(100);
    const end = start + fromMs(1000);
    assert(end == Tick(160) && end > start);
    assert(end - start == Ticks(60));
    assert(end - Ticks(60) == start);
    assert(Ticks(2) + Ticks(3) == Ticks(5) && Ticks(2) < Ticks(3));
}
