/// One Studio window, one ordered connection. The app supplies elapsed local steps.
module engine.apps.studio.online;

import engine.client.view.matchview : MatchView;
import engine.client.state : ClientState;
import engine.core.bytes : ByteWriter;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.rules : Rules;
import engine.net : Connection, connectTls, Endpoint, gateAlpn, LinkSimulation, LinkState, NetChannel = Channel, Packet, simulate, TlsTrust;
import engine.protocol;
import std.conv : text;

Connection localServer(ushort port, bool loss, string ticket)
{
    import engine.core.hash : stableHash;
    import engine.platform.files : readTextFile;
    import std.string : strip;

    const trust = TlsTrust.pin(readTextFile("local/server/fingerprint.txt").strip);
    auto link = connectTls(Endpoint("127.0.0.1", port), trust, gateAlpn);
    // The same delayed line and retry time as the Step 2 rehearsals, independently seeded per player.
    return loss ? simulate(link, LinkSimulation(100, 0, 2, 100), stableHash(ticket)) : link;
}

final class Online
{
    private Connection link;
    private ulong nextPing;
    private uint sequence;
    ClientState client;
    MatchView view;
    bool entered;
    string stopped;

    this(Connection link, string ticket, const Rules rules, const CollisionMap map)
    {
        this.link = link;
        client = ClientState(map, rules.movement);
        view = new MatchView(rules, map);
        send(Hello(protocolHash, 1, (cast(const(ubyte)[]) ticket).dup));
        link.flush();
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        link.send(cast(NetChannel) info.channel, info.op, writer.bytes);
    }

    bool ready() const
    {
        return !stopped.length && client.world.own !is null;
    }

    bool playing() const
    {
        return ready && client.world.match.phase != MatchPhase.over;
    }

    /// The simulated transport can consume a packet without delivering one yet.
    void read(ulong step)
    {
        client.beginStep(step);
        while (!client.closed)
        {
            Packet packet;
            const before = link.statistics.receivedPackets;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            const reply = client.read(packet.op, packet.body_);
            if (reply.matchId)
            {
                send(reply);
                entered = true;
            }
        }
        if (client.closed || link.state == LinkState.closed)
        {
            stopped = client.refusal.reason ? text("refused: ", cast(RefusedReason) client.refusal.reason)
                : client.closed ? text("goodbye: ", client.goodbye.reason) : "connection closed";
            return;
        }
        if (client.isLost)
        {
            stopped = "the server does not answer";
            link.close();
            return;
        }
        if (client.welcome.session && step >= nextPing)
        {
            send(Ping(++sequence, cast(uint) client.nowMs));
            nextPing = step + ticksPerSecond;
        }
        link.flush();
    }

    void flush() { link.flush(); }

    void close()
    {
        if (!client.closed && link.state == LinkState.open)
            send(Goodbye(GoodbyeReason.leaving));
        link.close();
    }

    ulong retries() const { return link.statistics.resent; }
}
