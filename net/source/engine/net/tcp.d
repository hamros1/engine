/// Non-blocking TLS over one TCP stream. Frames are batched before encryption.
module engine.net.tcp;

import engine.net.connection;
import engine.net.framing;
import engine.net.tls;
import engine.platform.clock : Clock;
import engine.platform.sockets;
import std.container.dlist : DList;
import std.conv : text;
import std.exception : enforce;

public import engine.platform.sockets : Endpoint;

Connection connectTls(Endpoint remote, const TlsTrust trust, string alpn)
{
    auto context = TlsContext.client(trust, alpn);
    return new TcpConnection(TcpSocket.connect(remote), context);
}

/// Its message is for whoever started the server.
final class CannotListen : Exception
{
    this(string message, string file = __FILE__, size_t line = __LINE__) pure nothrow @safe
    {
        super(message, file, line);
    }
}

final class TlsListener
{
    private TcpListener listener;
    private TlsContext context;

    this(Endpoint local, TlsIdentity identity, string alpn)
    {
        context = TlsContext.server(identity, alpn);
        listener = TcpListener.listen(local);
        enforce!CannotListen(listener !is null, text("cannot listen on ", local.ip, " at port ", local.port,
            ". Either another program has it, or this computer does not have that address now: then start the private network first."));
    }

    version (unittest)
    {
        package this(Endpoint local, TlsContext context)
        {
            this.context = context;
            listener = TcpListener.listen(local);
            enforce(listener !is null, "cannot listen for TLS connections");
        }
    }

    /// Returns null when no sockets are ready. The returned connection polls its handshake.
    ServerConnection receive()
    {
        auto socket = listener.receive();
        if (socket is null)
            return null;
        try
            return new TcpServer(socket, context);
        catch (Exception)
        {
            socket.close();
            return null;
        }
    }

    ushort port() const { return listener.port; }
    void close() { listener.close(); }
}

private class TcpConnection : Connection, AbortableConnection
{
    private TcpSocket socket;
    private TlsSession tls;
    private LinkState status = LinkState.connecting;
    private Framer framer;
    private LinkStatistics counts;
    private Clock clock;
    private double lastKeyUpdate;
    private bool updatingKey, retryWrite, peerEnded;

    private DList!(immutable(ubyte)[]) outgoing;
    private size_t queued, sentOffset;
    private ubyte[] batch, plain, wireOut;     // apart from this object, or each collection of memory would go through all 100 kB of every line
    private size_t batchLength, wireAt, wireLength, plainAt, plainLength;

    version (unittest)
        private size_t socketWriteCalls;

    this(TcpSocket socket, TlsContext context)
    {
        this.socket = socket;
        if (socket is null || socket.state == SocketState.closed)
            status = LinkState.closed;
        else
        {
            scope (failure) socket.close();
            tls = new TlsSession(context);
            batch = new ubyte[tlsPlaintextLimit];
            plain = new ubyte[tlsPlaintextLimit];
            wireOut = new ubyte[4 * tlsCiphertextLimit];
            clock = Clock.started();
        }
    }

    override void send(Channel channel, ushort op, scope const(ubyte)[] body_)
    {
        if (status == LinkState.closed)
            return;
        if (body_.length > largestBody || body_.length + 4 > maxQueuedBytes - queued)
        {
            abort();
            return;
        }
        outgoing.insertBack(frame(op, body_));
        queued += body_.length + 4;
    }

    override void flush()
    {
        if (status == LinkState.closed)
            return;
        const ready = socket.poll();
        if (socket.state == SocketState.closed)
            abort();
        else if (socket.state == SocketState.connected)
            writeAvailable(ready.write);
    }

    override bool receive(out Packet packet)
    {
        if (status == LinkState.closed)
            return false;
        auto ready = socket.poll();
        if (socket.state == SocketState.closed)
        {
            abort();
            return false;
        }
        if (socket.state == SocketState.connecting)
            return false;

        // A busy peer cannot take the whole caller's poll. Pending bytes stay in the socket or BIO.
        foreach (_; 0 .. 64)
        {
            bool moved;
            if (ready.read && !peerEnded)
                moved = readWire(ready.read);
            if (status == LinkState.closed)
                return false;
            moved = writeAvailable(ready.write) || moved;
            if (status == LinkState.closed)
                return false;

            // OpenSSL may require a pending write to be retried before application reads.
            if (status == LinkState.connecting || updatingKey || retryWrite)
            {
                if (!moved)
                    return false;
                continue;
            }

            if (plainAt == plainLength)
            {
                const result = tls.read(plain[], plainLength);
                plainAt = 0;
                if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
                {
                    abort();
                    return false;
                }
                moved = moved || plainLength != 0;
            }

            if (plainAt < plainLength)
            {
                const(ubyte)[] bytes = plain[plainAt .. plainLength];
                const parsed = framer.read(bytes, packet);
                plainAt = plainLength - bytes.length;
                if (parsed == FrameRead.invalid)
                {
                    abort();
                    return false;
                }
                if (parsed == FrameRead.complete)
                {
                    countReceived(counts, packet);
                    return true;
                }
            }

            // Reading can produce TLS control output, for example a key update reply.
            if (!drainWire() && !moved)
                return false;
        }
        return false;
    }

    private bool readWire(ref bool ready)
    {
        ubyte[16_384] encrypted = void;
        const space = tls.inputSpace();
        const capacity = space < encrypted.length ? space : encrypted.length;
        if (!capacity)
            return false;
        const count = socket.read(encrypted[0 .. capacity]);
        if (count <= 0)
        {
            ready = false;
            peerEnded = count < 0;
            return false;
        }
        if (!tls.feed(encrypted[0 .. count]))
            abort();
        return true;
    }

    private bool writeAvailable(bool ready, bool shutdown = false)
    {
        bool moved;
        while (status != LinkState.closed)
        {
            // Keep the unsent ciphertext in place after a short socket write.
            if (wireAt == 0)
                moved = (shutdown ? drainWire() : stageWire()) || moved;
            if (status == LinkState.closed || !ready || wireLength == 0)
                break;

            version (unittest)
                ++socketWriteCalls;
            const count = socket.write(wireOut[wireAt .. wireLength]);
            if (count < 0)
                abort();
            if (count <= 0)
                break;
            moved = true;
            wireAt += count;
            if (wireAt == wireLength)
                wireAt = wireLength = 0;
        }
        return moved;
    }

    private bool stageWire()
    {
        bool moved;
        for (;;)
        {
            moved = drainWire() || moved;
            if (wireOut.length - wireLength < tlsCiphertextLimit)
                return moved;

            if (status == LinkState.connecting || updatingKey)
            {
                const result = tls.handshake();
                if (result == TlsProgress.done)
                {
                    status = LinkState.open;
                    updatingKey = false;
                    lastKeyUpdate = clock.seconds;
                }
                else
                {
                    if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
                    {
                        // The other side is told why, as far as the socket takes it at once.
                        if (drainWire() || wireLength > wireAt)
                            socket.write(wireOut[wireAt .. wireLength]);
                        abort();
                    }
                    return status != LinkState.closed && (drainWire() || moved);
                }
            }
            else if (!retryWrite && !peerEnded && clock.seconds - lastKeyUpdate >= 3_600)
            {
                if (!tls.updateKey())
                {
                    abort();
                    return false;
                }
                updatingKey = true;
            }
            else if (!outgoing.empty)
            {
                if (!writePlain())
                    return status != LinkState.closed && (drainWire() || moved);
            }
            else
                return moved;
            moved = true;
        }
    }

    private bool drainWire()
    {
        if (wireLength == wireOut.length)
            return false;
        const count = tls.drain(wireOut[wireLength .. $]);
        wireLength += count;
        return count != 0;
    }

    private bool writePlain()
    {
        // A TLS retry must use the same bytes and length, even if send has queued more frames.
        if (batchLength == 0)
        {
            size_t offset = sentOffset;
            foreach (bytes; outgoing[])
            {
                const tail = bytes[offset .. $];
                const space = batch.length - batchLength;
                const count = tail.length < space ? tail.length : space;
                batch[batchLength .. batchLength + count] = tail[0 .. count];
                batchLength += count;
                if (batchLength == batch.length)
                    break;
                offset = 0;
            }
        }

        size_t written;
        const result = tls.write(batch[0 .. batchLength], written);
        retryWrite = result == TlsProgress.wantWrite || result == TlsProgress.wantRead;
        if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
            abort();
        if (result != TlsProgress.done)
            return false;
        batchLength = 0;

        while (written != 0)
        {
            const size = outgoing.front.length;
            const remaining = size - sentOffset;
            if (written < remaining)
            {
                sentOffset += written;
                break;
            }
            written -= remaining;
            queued -= size;
            countSent(counts, size);
            outgoing.removeFront();
            sentOffset = 0;
        }
        return true;
    }

    override LinkState state() const { return status; }

    override LinkStatistics statistics() const
    {
        LinkStatistics result = counts;
        if (status != LinkState.closed)
        {
            const tcp = socket.statistics();
            result.resent = tcp.resent;
            result.roundTripMs = tcp.roundTripUs / 1_000.0f;
        }
        return result;
    }

    override void close()
    {
        flush();
        if (status == LinkState.open && outgoing.empty && !updatingKey && wireLength == 0)
        {
            tls.notifyClose();
            writeAvailable(socket.poll().write, true);
        }
        abort();
    }

    override void abort()
    {
        if (status == LinkState.closed)
            return;
        counts = statistics();
        status = LinkState.closed;
        counts.fault = tls.fault;
        tls.close();
        socket.close();
        outgoing.clear();
    }
}

private final class TcpServer : TcpConnection, ServerConnection
{
    private const string from;

    this(TcpSocket socket, TlsContext context)
    {
        from = socket.address;
        super(socket, context);
        framer.limit = initialFrameLimit;
    }

    override void accept() { framer.limit = ushort.max; }
    override string address() const { return from; }
}

version (unittest)
{
    package size_t socketWrites(Connection connection)
    {
        return (cast(TcpConnection) connection).socketWriteCalls;
    }

    package void queuePartialFrame(Connection connection, immutable(ubyte)[] bytes)
    {
        auto tcp = cast(TcpConnection) connection;
        tcp.outgoing.insertBack(bytes);
        tcp.queued += bytes.length;
    }

    package void expireTrafficKey(Connection connection)
    {
        auto tcp = cast(TcpConnection) connection;
        tcp.lastKeyUpdate = tcp.clock.seconds - 3_601;
    }

    package bool updatedTrafficKey(Connection connection)
    {
        auto tcp = cast(TcpConnection) connection;
        return tcp.lastKeyUpdate >= 0 && !tcp.updatingKey;
    }
}
