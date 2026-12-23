/// The same stream and server frame limit, with queues in place of sockets.
module engine.net.memory;

import engine.net.connection;
import engine.net.framing;
import std.container.dlist : DList;

struct MemoryPair
{
    Connection client;
    ServerConnection server;
}

MemoryPair memoryPair()
{
    auto toClient = new Pipe;
    auto toServer = new Pipe;
    return MemoryPair(new MemoryConnection(toClient, toServer),
        new MemoryServer(toServer, toClient));
}

private final class Pipe
{
    DList!(immutable(ubyte)[]) frames;
    size_t bytes, available;
    bool closed;
}

private class MemoryConnection : Connection, AbortableConnection
{
    private Pipe incoming, outgoing;
    private Framer framer;
    private LinkStatistics counts;
    private size_t pendingBytes, pendingPackets;

    this(Pipe incoming, Pipe outgoing)
    {
        this.incoming = incoming;
        this.outgoing = outgoing;
    }

    override void send(Channel channel, ushort op, scope const(ubyte)[] body_)
    {
        if (incoming.closed || outgoing.closed)
            return;
        const size = body_.length + 4;
        if (body_.length > largestBody || size > maxQueuedBytes - outgoing.bytes)
        {
            abort();
            return;
        }
        outgoing.frames.insertBack(frame(op, body_));
        outgoing.bytes += size;
        pendingBytes += size;
        ++pendingPackets;
    }

    override void flush()
    {
        if (outgoing.closed)
            return;
        outgoing.available += pendingPackets;
        counts.sentBytes += pendingBytes;
        counts.sentPackets += pendingPackets;
        pendingBytes = pendingPackets = 0;
    }

    override bool receive(out Packet packet)
    {
        flush();
        if (incoming.available == 0)
            return false;
        const(ubyte)[] bytes = incoming.frames.front;
        incoming.frames.removeFront();
        --incoming.available;
        incoming.bytes -= bytes.length;
        if (framer.read(bytes, packet) != FrameRead.complete)
        {
            abort();
            return false;
        }
        countReceived(counts, packet);
        return true;
    }

    override LinkState state() const
    {
        return incoming.closed && incoming.available == 0 ? LinkState.closed : LinkState.open;
    }

    override LinkStatistics statistics() const { return counts; }

    override void close()
    {
        flush();
        abort();
    }

    override void abort()
    {
        // The peer keeps frames already made available. Only the private tail is discarded.
        if (!outgoing.closed)
        {
            foreach (_; 0 .. pendingPackets)
                outgoing.frames.removeBack();
            outgoing.bytes -= pendingBytes;
        }
        pendingBytes = pendingPackets = 0;
        incoming.frames.clear();
        incoming.bytes = incoming.available = 0;
        incoming.closed = outgoing.closed = true;
    }
}

private final class MemoryServer : MemoryConnection, ServerConnection
{
    this(Pipe incoming, Pipe outgoing)
    {
        super(incoming, outgoing);
        framer.limit = initialFrameLimit;
    }

    override void accept() { framer.limit = ushort.max; }
    override string address() const { return ""; }
}
