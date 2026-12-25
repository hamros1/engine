/// A set of enum members, stored as bits.
module engine.core.flags;

import std.traits : EnumMembers;

struct Flags(E)
if (is(E == enum) && E.min >= 0 && E.max < 32)
{
    uint bits;

pure nothrow @nogc @safe:

    this(E[] members...)
    {
        foreach (member; members)
            bits |= 1u << member;
    }

    bool has(E member) const
    {
        return (bits >> member & 1) != 0;
    }

    bool hasAny(Flags other) const
    {
        return (bits & other.bits) != 0;
    }

    bool hasAll(Flags other) const
    {
        return (bits & other.bits) == other.bits;
    }

    Flags opBinary(string op : "|")(Flags other) const
    {
        other.bits |= bits;
        return other;
    }

    void add(E member)
    {
        bits |= 1u << member;
    }

    void remove(E member)
    {
        bits &= ~(1u << member);
    }

    bool opCast(T : bool)() const
    {
        return bits != 0;
    }
}

@safe pure nothrow @nogc unittest
{
    enum Colour { red, green, blue }
    auto set = Flags!Colour(Colour.red, Colour.blue);
    assert(set && set.has(Colour.red) && !set.has(Colour.green));
    assert(set.hasAny(Flags!Colour(Colour.blue, Colour.green)));
    assert(!set.hasAll(Flags!Colour(Colour.blue, Colour.green)));
    set.add(Colour.green);
    assert(set.hasAll(Flags!Colour(Colour.blue, Colour.green)));
    set.remove(Colour.red);
    assert(set == Flags!Colour(Colour.green, Colour.blue));
    assert(!Flags!Colour.init);
}
