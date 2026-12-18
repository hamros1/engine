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
    size_t bytes;
    bool closed;
}

private class MemoryConnection : Connection
{
    private Pipe incoming, outgoing;
    private Framer framer;
    private LinkStatistics counts;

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
            close();
            return;
        }
        outgoing.frames.insertBack(frame(op, body_));
        outgoing.bytes += size;
        countSent(counts, size);
    }

    override bool receive(out Packet packet)
    {
        if (incoming.frames.empty)
            return false;
        const(ubyte)[] bytes = incoming.frames.front;
        incoming.frames.removeFront();
        incoming.bytes -= bytes.length;
        if (framer.read(bytes, packet) != FrameRead.complete)
        {
            close();
            return false;
        }
        countReceived(counts, packet);
        return true;
    }

    override LinkState state() const
    {
        return incoming.closed && incoming.frames.empty ? LinkState.closed : LinkState.open;
    }

    override LinkStatistics statistics() const { return counts; }

    override void close()
    {
        incoming.frames.clear();
        incoming.bytes = 0;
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
}
