/// Bodies are encoded from their fields. The opcode and framing travel separately.
module engine.protocol.codec;

import engine.core.bytes : ByteReader, ByteWriter, WireException, isWireScalar;
import engine.core.flags : Flags;
import engine.protocol.schema : arrayLimit, bodySize, Count, flagMask, FlagStorage;
import std.traits : EnumMembers, isDynamicArray, isStaticArray;
import std.utf : UTFException, validate;

/// Appends a body. If encoding throws, discard the partial write.
void encode(T)(ref ByteWriter writer, const ref T message) pure @safe
if (is(T == struct))
{
    static assert(bodySize!T.max <= ushort.max - 2, "body does not fit a frame length");
    writeValue(writer, message);
}

/// Reads one complete body or throws WireException.
T decode(T)(const(ubyte)[] body_) pure @safe
if (is(T == struct))
{
    enum size = bodySize!T;
    static assert(size.max <= ushort.max - 2, "body does not fit a frame length");
    if (body_.length > size.max)
        throw new WireException("body over the message limit");
    if (body_.length < size.min)
        throw new WireException("truncated message body");
    auto reader = ByteReader(body_);
    auto value = readValue!T(reader);
    reader.finish();
    return value;
}

/// Read the frozen prefix before checking the rest against the current Hello layout.
ulong helloProtocol(const(ubyte)[] body_) pure @safe
{
    auto reader = ByteReader(body_);
    return reader.get!ulong;
}

private void writeValue(T, uint limit = uint.max)(ref ByteWriter writer, const ref T value) pure @safe
{
    static if (is(T == Flags!E, E))
    {
        enum known = flagMask!E();
        if (value.bits & ~known)
            throw new WireException("unknown flag bit for " ~ E.stringof);
        writer.put(cast(FlagStorage!E) value.bits);
    }
    else static if (is(T == enum))
    {
        foreach (member; EnumMembers!T)
            if (value == member)
            {
                writer.put!T(value);
                return;
            }
        throw new WireException("unknown value for " ~ T.stringof);
    }
    else static if (isWireScalar!T)
        writer.put!T(value);
    else static if (is(T == string))
    {
        if (value.length > limit)
            throw new WireException("string over the limit");
        try
            validate(value);
        catch (UTFException)
            throw new WireException("text is not valid UTF-8");
        writer.text!(Count!limit)(value);
    }
    else static if (isStaticArray!T)
    {
        foreach (ref element; value)
            writeValue(writer, element);
    }
    else static if (is(T == E[], E))
    {
        if (value.length > limit)
            throw new WireException("array over the limit");
        writer.count!(Count!limit)(value.length);
        foreach (ref element; value)
            writeValue(writer, element);
    }
    else static if (is(T == struct))
    {
        static foreach (i; 0 .. T.tupleof.length)
        {
            static if (isDynamicArray!(typeof(T.tupleof[i])))
                writeValue!(typeof(T.tupleof[i]), arrayLimit!(T.tupleof[i]))(writer, value.tupleof[i]);
            else
                writeValue(writer, value.tupleof[i]);
        }
    }
    else
        static assert(false, T.stringof ~ " cannot be encoded on the wire");
}

private T readValue(T, uint limit = uint.max)(ref ByteReader reader) pure @safe
{
    static if (is(T == Flags!E, E))
    {
        enum known = flagMask!E();
        T value;
        value.bits = reader.get!(FlagStorage!E);
        if (value.bits & ~known)
            throw new WireException("unknown flag bit for " ~ E.stringof);
        return value;
    }
    else static if (isWireScalar!T)
        return reader.get!T;
    else static if (is(T == string))
        return reader.text!(Count!limit)(limit);
    else static if (isStaticArray!T)
    {
        T value;
        foreach (ref element; value)
            element = readValue!(typeof(element))(reader);
        return value;
    }
    else static if (is(T == E[], E))
    {
        const length = reader.count!(Count!limit)(limit, bodySize!E.min);
        auto value = new E[length];
        foreach (ref element; value)
            element = readValue!E(reader);
        return value;
    }
    else static if (is(T == struct))
    {
        T value;
        static foreach (i; 0 .. T.tupleof.length)
        {
            static if (isDynamicArray!(typeof(T.tupleof[i])))
                value.tupleof[i] = readValue!(typeof(T.tupleof[i]), arrayLimit!(T.tupleof[i]))(reader);
            else
                value.tupleof[i] = readValue!(typeof(T.tupleof[i]))(reader);
        }
        return value;
    }
    else
        static assert(false, T.stringof ~ " cannot be decoded from the wire");
}
