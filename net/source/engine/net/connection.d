/// The polled interfaces, shared by TLS, the in-memory pair and simulated lines.
module engine.net.connection;

enum Channel : ubyte { reliable, unreliable }
enum LinkState { connecting, open, closed }
struct Packet { ushort op; immutable(ubyte)[] body_; }

struct LinkStatistics
{
    ulong sentBytes, receivedBytes;
    ulong sentPackets, receivedPackets;
    ulong resent;
    float roundTripMs = 0;
}

interface Connection
{
    void send(Channel channel, ushort op, scope const(ubyte)[] body_);
    void flush();
    bool receive(out Packet packet);
    LinkState state() const;
    LinkStatistics statistics() const;
    void close();
}

interface ServerConnection : Connection
{
    /// Removes the small receive limit after the server authorizes this client.
    void accept();

    /// Where in the network it comes from, without the port. Empty for a line without one.
    string address() const;
}

/// Used by transport failures and wrappers to bypass an orderly close.
package interface AbortableConnection
{
    void abort();
}

package void countSent(ref LinkStatistics statistics, size_t frameBytes) pure nothrow @safe
{
    statistics.sentBytes += frameBytes;
    ++statistics.sentPackets;
}

package void countReceived(ref LinkStatistics statistics, const ref Packet packet) pure nothrow @safe
{
    statistics.receivedBytes += packet.body_.length + 4;
    ++statistics.receivedPackets;
}
