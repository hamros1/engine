/// The streaming frame header. Opcodes and bodies are opaque here.
module engine.net.framing;

import engine.core.bytes : ByteReader;
import engine.net.connection : Packet;
import std.exception : assumeUnique;

package enum initialFrameLimit = 512;
package enum largestBody = ushort.max - ushort.sizeof;
package enum maxQueuedBytes = 1_048_576;     // Ours. Close on overflow to bound the pending stream.

package immutable(ubyte)[] frame(ushort op, scope const(ubyte)[] body_) pure @safe
{
    if (body_.length > largestBody)
        return null;
    auto bytes = new ubyte[4 + body_.length];
    const length = body_.length + 2;
    bytes[0] = cast(ubyte) length;
    bytes[1] = cast(ubyte)(length >> 8);
    bytes[2] = cast(ubyte) op;
    bytes[3] = cast(ubyte)(op >> 8);
    bytes[4 .. $] = body_;
    // The new buffer has never escaped.
    return (() @trusted => assumeUnique(bytes))();
}

package enum FrameRead { partial, complete, invalid }

package struct Framer
{
    ushort limit = ushort.max;
    private ubyte[4] header;
    private size_t headerLength, bodyLength;
    private ubyte[] body_;
    private bool invalid;

    /// Consumes at most one frame, leaving the remainder for the next poll.
    FrameRead read(ref const(ubyte)[] bytes, out Packet packet) pure @safe
    {
        if (invalid)
            return FrameRead.invalid;
        if (headerLength < header.length)
        {
            const count = smaller(bytes.length, header.length - headerLength);
            header[headerLength .. headerLength + count] = bytes[0 .. count];
            headerLength += count;
            bytes = bytes[count .. $];
            if (headerLength >= 2)
            {
                auto reader = ByteReader(header[]);
                const length = reader.get!ushort;
                if (length < 2 || length > limit)
                {
                    invalid = true;
                    return FrameRead.invalid;
                }
                if (headerLength == header.length)
                    body_ = new ubyte[length - 2];
            }
            if (headerLength < header.length)
                return FrameRead.partial;
        }

        const count = smaller(bytes.length, body_.length - bodyLength);
        body_[bodyLength .. bodyLength + count] = bytes[0 .. count];
        bodyLength += count;
        bytes = bytes[count .. $];
        if (bodyLength < body_.length)
            return FrameRead.partial;

        auto op = ByteReader(header[2 .. $]);
        // Only this framer has held the body. The transfer clears its reference.
        packet = Packet(op.get!ushort, (() @trusted => assumeUnique(body_))());
        headerLength = bodyLength = 0;
        return FrameRead.complete;
    }
}

private size_t smaller(size_t a, size_t b) pure nothrow @nogc @safe { return a < b ? a : b; }
