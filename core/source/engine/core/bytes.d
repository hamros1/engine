/// Little-endian reading and writing. Every byte read is untrusted.
module engine.core.bytes;

import std.array : Appender;
import std.bitmanip : littleEndianToNative, nativeToLittleEndian;
import std.traits : EnumMembers, isFloatingPoint, isIntegral, OriginalType;

/// Malformed input. Only the boundary that accepted the bytes catches it.
final class WireException : Exception
{
    import std.exception : basicExceptionCtors;

    mixin basicExceptionCtors;
}

/// Types with one fixed encoding: integers, floats, bool, and enums of integers.
enum isWireScalar(T) = isIntegral!T || isFloatingPoint!T && T.sizeof <= 8 || is(T == bool);

struct ByteReader
{
    private const(ubyte)[] rest;

    this(const(ubyte)[] bytes) pure nothrow @nogc @safe
    {
        rest = bytes;
    }

    bool empty() const pure nothrow @nogc @safe
    {
        return rest.length == 0;
    }

    size_t remaining() const pure nothrow @nogc @safe
    {
        return rest.length;
    }

    const(ubyte)[] take(size_t n) pure @safe
    {
        if (n > rest.length)
            throw new WireException("unexpected end of data");
        const taken = rest[0 .. n];
        rest = rest[n .. $];
        return taken;
    }

    /// An enum must hold one of its members, and a bool must be 0 or 1. Floats may be NaN or infinite.
    T get(T)() pure @safe
    if (isWireScalar!T)
    {
        static if (is(T == enum))
        {
            const raw = get!(OriginalType!T);
            foreach (member; EnumMembers!T)
                if (raw == member)
                    return member;
            throw new WireException("unknown value for " ~ T.stringof);
        }
        else static if (is(T == bool))
        {
            const raw = get!ubyte;
            if (raw > 1)
                throw new WireException("a bool that is neither 0 nor 1");
            return raw == 1;
        }
        else
        {
            const ubyte[T.sizeof] raw = take(T.sizeof);
            return littleEndianToNative!T(raw);
        }
    }

    /// Reads an element count. Refuses more than the limit, or more than the remaining bytes could hold, so
    /// that the caller can allocate safely.
    size_t count(Length = uint)(size_t limit, size_t bytesPerElement) pure @safe
    {
        const n = get!Length;
        if (n > limit)
            throw new WireException("count over the limit");
        if (bytesPerElement != 0 && n > rest.length / bytesPerElement)
            throw new WireException("count larger than the data");
        return cast(size_t) n;
    }

    /// Reads a length and that many bytes of valid UTF-8.
    string text(Length = uint)(size_t limit) pure @safe
    {
        import std.utf : UTFException, validate;

        const characters = cast(const(char)[]) take(count!Length(limit, 1));
        try
            validate(characters);
        catch (UTFException)
            throw new WireException("text is not valid UTF-8");
        return characters.idup;
    }

    /// Call when done: bytes left over mean that writer and reader disagree.
    void finish() const pure @safe
    {
        if (!empty)
            throw new WireException("unexpected bytes after the end");
    }
}

struct ByteWriter
{
    private Appender!(ubyte[]) buffer;

    @disable this(this);

    void put(T)(T value) pure @safe
    if (isWireScalar!T)
    {
        static if (is(T == enum))
            put(cast(OriginalType!T) value);
        else static if (is(T == bool))
            buffer.put(cast(ubyte) value);
        else
            foreach (b; nativeToLittleEndian(value))
                buffer.put(b);
    }

    void raw(scope const(ubyte)[] bytes) pure @safe
    {
        foreach (b; bytes)
            buffer.put(b);
    }

    void count(Length = uint)(size_t n) pure @safe
    {
        if (n > Length.max)
            throw new WireException("count does not fit its length field");
        put(cast(Length) n);
    }

    void text(Length = uint)(scope const(char)[] characters) pure @safe
    {
        count!Length(characters.length);
        raw(cast(const(ubyte)[]) characters);
    }

    /// Valid until the next write or clear.
    const(ubyte)[] bytes() const pure nothrow @safe
    {
        return buffer[];
    }

    /// Forgets the content and keeps the memory.
    void clear() pure @safe
    {
        buffer.clear();
    }
}

version (unittest)
{
    import std.exception : assertThrown;

    private enum Fruit : ushort { apple = 1, pear = 7 }

    private void writeSample(ref ByteWriter w) pure @safe
    {
        w.put(ubyte(200));
        w.put(-5);
        w.put(0x0102_0304_0506_0708UL);
        w.put(1.5f);
        w.put(true);
        w.put(Fruit.pear);
        w.text!ushort("blåbär");
    }

    private void readSample(ref ByteReader r) pure @safe
    {
        assert(r.get!ubyte == 200);
        assert(r.get!int == -5);
        assert(r.get!ulong == 0x0102_0304_0506_0708UL);
        assert(r.get!float == 1.5f);
        assert(r.get!bool);
        assert(r.get!Fruit == Fruit.pear);
        assert(r.text!ushort(16) == "blåbär");
        r.finish();
    }
}

@safe pure unittest // round trip
{
    ByteWriter w;
    writeSample(w);
    auto r = ByteReader(w.bytes);
    readSample(r);
}

@safe pure unittest // the byte order is fixed, whatever the machine
{
    ByteWriter w;
    w.put(0x1122_3344);
    assert(w.bytes == [0x44, 0x33, 0x22, 0x11]);
}

@safe pure unittest // every truncated prefix and one extra byte are refused
{
    ByteWriter w;
    writeSample(w);
    const whole = w.bytes.idup;
    foreach (length; 0 .. whole.length)
    {
        auto r = ByteReader(whole[0 .. length]);
        assertThrown!WireException(readSample(r));
    }
    auto longer = ByteReader(whole ~ ubyte(0));
    assertThrown!WireException(readSample(longer));
}

@safe pure unittest // values outside their type
{
    auto badEnum = ByteReader([2, 0]);
    assertThrown!WireException(badEnum.get!Fruit);
    auto badBool = ByteReader([2]);
    assertThrown!WireException(badBool.get!bool);
    auto badText = ByteReader([1, 0xFF]);
    assertThrown!WireException(badText.text!ubyte(8));
}

@safe pure unittest // counts are checked before anyone allocates
{
    auto overLimit = ByteReader([5, 0, 0, 0, 1, 1, 1, 1, 1]);
    assertThrown!WireException(overLimit.count(4, 1));
    auto overData = ByteReader([0xFF, 0xFF, 0xFF, 0xFF]);
    assertThrown!WireException(overData.count(size_t.max, 4));
    auto fits = ByteReader([2, 0, 0, 0, 1, 1, 1, 1]);
    assert(fits.count(2, 2) == 2);

    ByteWriter w;
    assertThrown!WireException(w.count!ubyte(256));
}

@safe pure unittest // random bytes either decode or throw WireException
{
    import engine.core.random : Random;

    auto random = Random(1);
    foreach (attempt; 0 .. 5_000)
    {
        auto noise = new ubyte[random.below(64)];
        foreach (ref b; noise)
            b = cast(ubyte) random.next;
        auto r = ByteReader(noise);
        try
        {
            r.get!Fruit;
            r.text(32);
            r.get!double;
            r.finish();
        }
        catch (WireException)
        {
        }
    }
}

@safe pure unittest // a cleared writer starts again
{
    ByteWriter w;
    w.put(1);
    w.clear();
    w.put(ubyte(9));
    assert(w.bytes == [9]);
}
