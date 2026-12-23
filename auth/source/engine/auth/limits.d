/// How often somebody may try. The numbers are rows, in data/auth.
module engine.auth.limits;

import engine.core.table : Key, Table;

/// One row.
@Table("limits") struct LimitsDef
{
    @Key uint id;
    uint shortest, longest;         /// letters of a password
    uint passes, memoryKiB;         /// what one try costs whoever has stolen the database: Argon2id
    uint freeMistakes;              /// wrong passwords for one address of mail before anybody has to wait
    uint firstWaitMs, longestWaitMs;    /// after the next one, doubling
    uint codeMs, codeTries;         /// how long a code from a mail is good, and how many wrong ones it bears
    uint mailsPerHour, mailsPerDay; /// to one address of mail
    uint sessionHours, stayHours;   /// logged in, and with "stay logged in"
    uint loginsPerMinute, accountsPerDay;       /// from one place in the network. Each time that a new account is asked for counts
    uint keepDays;                  /// a line of the audit log, with the place in the network in it
}

/// After so many mistakes in a row.
uint waitAfter(const LimitsDef limits, uint mistakes) pure nothrow @nogc @safe
{
    import std.algorithm : min;

    if (mistakes <= limits.freeMistakes)
        return 0;
    const doubled = min(mistakes - limits.freeMistakes - 1, 20);
    return cast(uint) min(ulong(limits.firstWaitMs) << doubled, limits.longestWaitMs);
}

@safe pure unittest // 5 are free, then 2 s, 4 s and so on, up to 15 minutes
{
    const LimitsDef limits = {freeMistakes: 5, firstWaitMs: 2000, longestWaitMs: 900_000};
    foreach (i, ms; [0, 0, 0, 0, 0, 0, 2000, 4000, 8000, 16_000, 32_000, 64_000, 128_000, 256_000, 512_000, 900_000, 900_000])
        assert(waitAfter(limits, cast(uint) i) == ms);
    assert(waitAfter(limits, uint.max) == 900_000);
}

/// How often something came from each place within so long. In memory: a new start forgets it.
struct Counted
{
    private double[][string] times;
    private const double within;        /// seconds
    private const size_t most;

    this(double within, size_t most) @safe
    {
        this.within = within;
        this.most = most;
    }

    /// Once more, and 0, unless it was too often: then how many seconds until it is not.
    double wait(string place, double now) @safe
    {
        import std.algorithm : filter;
        import std.array : array;

        const from = now - within;
        auto recent = times.get(place, null).filter!(time => time > from).array;
        const good = recent.length < most;
        if (good)
            recent ~= now;
        times[place] = recent;
        return good ? 0 : recent[0] + within - now;
    }

    void forget(double now) @safe
    {
        foreach (place; times.keys)
            if (times[place].length == 0 || times[place][$ - 1] <= now - within)
                times.remove(place);
    }
}

/// Whoever has an IPv6 address has 2^64 of them, so those count as one.
string placeOf(string address) pure @safe
{
    import std.algorithm : canFind, count, findSplit;
    import std.array : join, replicate, split;

    if (!address.canFind(':'))
        return address;
    const halves = address.findSplit("::");
    auto groups = halves[0].split(":");
    if (halves[1].length)
    {
        const after = halves[2].length ? halves[2].split(":") : null;
        const missing = groups.length + after.length < 8 ? 8 - groups.length - after.length : 0;
        foreach (_; 0 .. missing)
            groups ~= "0";
        groups ~= after;
    }
    return groups[0 .. groups.length < 4 ? $ : 4].join(":");
}

@safe unittest
{
    auto counted = Counted(60, 2);
    assert(counted.wait("a", 0) == 0 && counted.wait("a", 1) == 0 && counted.wait("a", 59) == 1 && counted.wait("b", 59) == 0);
    assert(counted.wait("a", 60.5) == 0 && counted.wait("a", 60.75) == 0.25 && counted.wait("a", 61.25) == 0);
    counted.forget(120);
    assert(counted.times.length == 1);
    assert(placeOf("10.0.0.7") == "10.0.0.7" && placeOf("2001:db8:1:2:3:4:5:6") == "2001:db8:1:2" && placeOf("2001:db8::9") == "2001:db8:0:0" && placeOf("::1") == "0:0:0:0");
}
