/// Random numbers for rules: the same seed gives the same numbers everywhere.
module engine.core.random;

/// The PCG32 generator (pcg-random.org). Plain data, so saving it saves the future rolls. Pass it by ref:
/// a copy repeats the same numbers. Predictable, so never use it for secrets.
struct Random
{
    private ulong state;
    private ulong increment = 1;

    /// Streams with the same seed but another number are independent.
    this(ulong seed, ulong stream = 0) pure nothrow @nogc @safe
    {
        increment = stream << 1 | 1;
        next();
        state += seed;
        next();
    }

    uint next() pure nothrow @nogc @safe
    {
        const old = state;
        state = old * 6_364_136_223_846_793_005 + increment;
        const mixed = cast(uint)((old >> 18 ^ old) >> 27);
        const rotation = cast(uint)(old >> 59);
        return mixed >> rotation | mixed << (-rotation & 31);
    }

    /// 0 up to but not including the bound, all equally likely.
    uint below(uint bound) pure nothrow @nogc @safe
    in (bound > 0)
    {
        const unfair = -bound % bound; // 2^32 modulo bound: this many low values would come up too often
        uint value = next();
        while (value < unfair)
            value = next();
        return value % bound;
    }

    /// Both ends included.
    int between(int low, int high) pure nothrow @nogc @safe
    in (low <= high)
    {
        const span = cast(uint) high - cast(uint) low + 1;
        return cast(int)(cast(uint) low + (span == 0 ? next() : below(span)));
    }

    /// True this many times in a hundred, in steps of 0.01.
    bool percent(float chance) pure nothrow @nogc @safe
    {
        return below(10_000) < chance * 100;
    }
}

@safe pure nothrow @nogc unittest // the reference implementation's own demo output
{
    auto random = Random(42, 54);
    static immutable uint[6] expected =
        [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e];
    foreach (value; expected)
        assert(random.next == value);
}

@safe pure nothrow @nogc unittest
{
    auto random = Random(7);
    uint[6] seen;
    foreach (i; 0 .. 60_000)
        seen[random.between(1, 6) - 1]++;
    foreach (count; seen)
        assert(count > 9_500 && count < 10_500);

    assert(random.between(-3, -3) == -3);
    random.between(int.min, int.max);

    foreach (i; 0 .. 1_000)
    {
        assert(!random.percent(0));
        assert(random.percent(100));
    }
}

@safe pure nothrow @nogc unittest // a saved generator continues where it was
{
    auto first = Random(1);
    first.next();
    auto saved = first;
    assert(first.next == saved.next);
    assert(Random(1, 0).next != Random(1, 1).next);
}
