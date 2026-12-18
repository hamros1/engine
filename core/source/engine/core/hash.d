/// A stable hash: the same on every machine, in every build and at compile time. Not for security.
module engine.core.hash;

/// FNV-1a, 64 bits. Pass an earlier result as the seed to continue it.
ulong stableHash(scope const(char)[] text, ulong seed = 0xcbf2_9ce4_8422_2325) pure nothrow @nogc @safe
{
    ulong hash = seed;
    foreach (char c; text)
        hash = (hash ^ c) * 0x100_0000_01b3;
    return hash;
}

unittest // published test values
{
    assert(stableHash("") == 0xcbf2_9ce4_8422_2325);
    assert(stableHash("a") == 0xaf63_dc4c_8601_ec8c);
    assert(stableHash("foobar") == 0x8594_4171_f739_67e8);
    assert(stableHash("bar", stableHash("foo")) == stableHash("foobar"));
    static assert(stableHash("a") == 0xaf63_dc4c_8601_ec8c);
}
