/// A seeded stream simulation. A loss delays delivery and holds later packets behind it.
module engine.net.simulate;

import engine.core.random : Random;
import engine.net.connection;
import engine.net.framing : largestBody, maxQueuedBytes;
import engine.platform.clock : Clock;
import std.container.dlist : DList;
import std.exception : enforce;
import std.math : isFinite;

struct LinkSimulation
{
    double delayMs = 0;
    double jitterMs = 0;
    uint lossPercent;
    double retryMs = 0;
}

/// The optional monotonic clock returns seconds. Tests can pass a clock they control.
Connection simulate(Connection link, LinkSimulation settings, ulong seed, double delegate() now = null)
{
    return new SimulatedConnection(link, settings, seed, now);
}

ServerConnection simulate(ServerConnection link, LinkSimulation settings, ulong seed, double delegate() now = null)
{
    return new SimulatedServer(link, settings, seed, now);
}

private struct WaitingPacket
{
    Packet packet;
    Channel channel;
    double at;
}

private struct Stream
{
    DList!WaitingPacket queue;
    size_t bytes;
    double lastDelivery = 0;
    Random random;
}

private class SimulatedConnection : Connection, AbortableConnection
{
    private Connection link;
    private LinkSimulation settings;
    private double delegate() now;
    private Stream incoming, outgoing;
    private ulong losses;

    this(Connection link, LinkSimulation settings, ulong seed, double delegate() now)
    {
        enforce(link !is null && isFinite(settings.delayMs) && isFinite(settings.jitterMs) &&
            isFinite(settings.retryMs) && settings.jitterMs >= 0 && settings.delayMs >= settings.jitterMs &&
            settings.retryMs >= 0 && settings.lossPercent <= 100, "invalid line simulation settings");

        this.link = link;
        this.settings = settings;
        if (now is null)
        {
            const clock = Clock.started();
            now = () => clock.seconds;
        }
        this.now = now;
        outgoing.random = Random(seed, 1);
        incoming.random = Random(seed, 2);
    }

    override void send(Channel channel, ushort op, scope const(ubyte)[] body_)
    {
        if (link.state == LinkState.closed)
            return;
        if (body_.length > largestBody || body_.length + 4 > maxQueuedBytes - outgoing.bytes)
        {
            abort();
            return;
        }
        enqueue(outgoing, Packet(op, body_.idup), channel, now());
    }

    override void flush()
    {
        releaseOutgoing(now());
        link.flush();
    }

    override bool receive(out Packet packet)
    {
        const time = now();
        releaseOutgoing(time, 64);
        if (!incoming.queue.empty && incoming.queue.front.at <= time)
        {
            link.flush();
            packet = incoming.queue.front.packet;
            pop(incoming);
            return true;
        }

        Packet received;
        if (!link.receive(received))
            return false;
        if (received.body_.length + 4 > maxQueuedBytes - incoming.bytes)
        {
            abort();
            return false;
        }
        enqueue(incoming, received, Channel.reliable, time);
        if (incoming.queue.front.at > time)
            return false;
        packet = incoming.queue.front.packet;
        pop(incoming);
        return true;
    }

    override LinkState state() const
    {
        if (link.state == LinkState.closed && !incoming.queue.empty)
            return LinkState.open;
        return link.state;
    }

    override LinkStatistics statistics() const
    {
        auto result = link.statistics();
        result.resent += losses;
        result.roundTripMs += cast(float)(2 * (settings.delayMs + settings.lossPercent / 100.0 * settings.retryMs));
        return result;
    }

    override void close()
    {
        releaseOutgoing(double.infinity);
        discard();
        link.close();
    }

    override void abort()
    {
        discard();
        if (auto transport = cast(AbortableConnection) link)
            transport.abort();
        else
            link.close();
    }

    private void discard()
    {
        incoming.queue.clear();
        outgoing.queue.clear();
        incoming.bytes = outgoing.bytes = 0;
    }

    private void enqueue(ref Stream stream, Packet packet, Channel channel, double time)
    {
        const fraction = stream.random.next / 4_294_967_296.0;
        double delay = settings.delayMs + settings.jitterMs * (2 * fraction - 1);
        if (stream.random.below(100) < settings.lossPercent)
        {
            ++losses;
            delay += settings.retryMs;
        }
        const at = time + delay / 1_000;
        if (at > stream.lastDelivery)
            stream.lastDelivery = at;
        stream.queue.insertBack(WaitingPacket(packet, channel, stream.lastDelivery));
        stream.bytes += packet.body_.length + 4;
    }

    private void releaseOutgoing(double time, size_t limit = size_t.max)
    {
        foreach (_; 0 .. limit)
        {
            if (outgoing.queue.empty || outgoing.queue.front.at > time || link.state == LinkState.closed)
                return;
            const item = outgoing.queue.front;
            link.send(item.channel, item.packet.op, item.packet.body_);
            pop(outgoing);
        }
    }

    private static void pop(ref Stream stream)
    {
        stream.bytes -= stream.queue.front.packet.body_.length + 4;
        stream.queue.removeFront();
    }
}

private final class SimulatedServer : SimulatedConnection, ServerConnection
{
    private ServerConnection server;

    this(ServerConnection link, LinkSimulation settings, ulong seed, double delegate() now)
    {
        super(link, settings, seed, now);
        server = link;
    }

    override void accept() { server.accept(); }
    override string address() const { return server.address; }
}
