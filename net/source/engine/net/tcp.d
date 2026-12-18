/// Non-blocking TLS over one TCP stream. Poll receive to advance both ingress and queued sends.
module engine.net.tcp;

import engine.net.connection;
import engine.net.framing;
import engine.net.tls;
import engine.platform.clock : Clock;
import engine.platform.sockets;
import std.container.dlist : DList;
import std.exception : enforce;

public import engine.platform.sockets : Endpoint;

Connection connectTls(Endpoint remote, const TlsTrust trust, string alpn)
{
    auto context = TlsContext.client(trust, alpn);
    return new TcpConnection(TcpSocket.connect(remote), context);
}

final class TlsListener
{
    private TcpListener listener;
    private TlsContext context;

    this(Endpoint local, TlsIdentity identity, string alpn)
    {
        context = TlsContext.server(identity, alpn);
        listener = TcpListener.listen(local);
        enforce(listener !is null, "cannot listen for TLS connections");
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

private class TcpConnection : Connection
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
    private ubyte[16_384] wireOut, plain;
    private size_t wireAt, wireLength, plainAt, plainLength;

    this(TcpSocket socket, TlsContext context)
    {
        this.socket = socket;
        if (socket is null || socket.state == SocketState.closed)
            status = LinkState.closed;
        else
        {
            scope (failure) socket.close();
            tls = new TlsSession(context);
            clock = Clock.started();
        }
    }

    override void send(Channel channel, ushort op, scope const(ubyte)[] body_)
    {
        if (status == LinkState.closed)
            return;
        if (body_.length > largestBody || body_.length + 4 > maxQueuedBytes - queued)
        {
            close();
            return;
        }
        outgoing.insertBack(frame(op, body_));
        queued += body_.length + 4;
    }

    override bool receive(out Packet packet)
    {
        if (status == LinkState.closed)
            return false;
        auto ready = socket.poll();
        if (socket.state == SocketState.closed)
        {
            close();
            return false;
        }
        if (socket.state == SocketState.connecting)
            return false;

        // A busy peer cannot take the whole caller's poll. Pending bytes stay in the socket or BIO.
        foreach (_; 0 .. 64)
        {
            bool moved = flushWire(ready.write);
            if (status == LinkState.closed)
                return false;
            if (ready.read && !peerEnded)
                moved = readWire(ready.read) || moved;
            if (status == LinkState.closed)
                return false;

            if (status == LinkState.connecting || updatingKey)
            {
                const result = tls.handshake();
                if (result == TlsProgress.done)
                {
                    status = LinkState.open;
                    updatingKey = false;
                    lastKeyUpdate = clock.seconds;
                    continue;
                }
                if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
                {
                    close();
                    return false;
                }
                // A TLS attempt can have created output even when it wants more input.
                if (!flushWire(ready.write) && !moved)
                    return false;
                if (status == LinkState.closed)
                    return false;
                continue;
            }

            // Do not start a new TLS write while ciphertext from the previous one is backed up.
            if (retryWrite || (!outgoing.empty && wireLength == 0))
            {
                if (writePlain())
                    moved = true;
                if (status == LinkState.closed)
                    return false;
                if (retryWrite)
                {
                    if (!flushWire(ready.write) && !moved)
                        return false;
                    if (status == LinkState.closed)
                        return false;
                    continue;
                }
            }

            if (clock.seconds - lastKeyUpdate >= 3_600)
            {
                if (!tls.updateKey())
                {
                    close();
                    return false;
                }
                updatingKey = true;
                continue;
            }

            if (plainAt == plainLength)
            {
                const result = tls.read(plain[], plainLength);
                plainAt = 0;
                if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
                {
                    close();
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
                    close();
                    return false;
                }
                if (parsed == FrameRead.complete)
                {
                    countReceived(counts, packet);
                    return true;
                }
            }

            if (!flushWire(ready.write) && !moved)
                return false;
            if (status == LinkState.closed)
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
            close();
        return true;
    }

    private bool flushWire(bool ready)
    {
        if (wireLength == 0)
        {
            wireLength = tls.drain(wireOut[]);
            wireAt = 0;
        }
        if (!ready || wireLength == 0)
            return false;
        const count = socket.write(wireOut[wireAt .. wireLength]);
        if (count < 0)
            close();
        if (count <= 0)
            return false;
        wireAt += count;
        if (wireAt == wireLength)
            wireAt = wireLength = 0;
        return true;
    }

    private bool writePlain()
    {
        const bytes = outgoing.front;
        const remaining = bytes.length - sentOffset;
        const end = sentOffset + (remaining < plain.length ? remaining : plain.length);
        size_t written;
        const result = tls.write(bytes[sentOffset .. end], written);
        retryWrite = result == TlsProgress.wantWrite || result == TlsProgress.wantRead;
        if (result == TlsProgress.closed || (peerEnded && result == TlsProgress.wantRead))
            close();
        if (result != TlsProgress.done)
            return false;

        sentOffset += written;
        if (sentOffset == bytes.length)
        {
            queued -= bytes.length;
            countSent(counts, bytes.length);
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
        if (status == LinkState.closed)
            return;
        counts = statistics();
        status = LinkState.closed;
        tls.close();
        socket.close();
        outgoing.clear();
    }
}

private final class TcpServer : TcpConnection, ServerConnection
{
    this(TcpSocket socket, TlsContext context)
    {
        super(socket, context);
        framer.limit = initialFrameLimit;
    }

    override void accept() { framer.limit = ushort.max; }
}

version (unittest)
{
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
