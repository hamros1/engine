/// Where clients connect to auth: one request at a time from each, and whoever says nothing is sent away.
module engine.auth.door;

import engine.auth.desk : Desk;
import engine.core.bytes : WireException;
import engine.net : Channel, Endpoint, authAlpn, LinkState, Packet, ServerConnection, TlsIdentity, TlsListener;
import engine.protocol.authmessages;

final class Door
{
    /// Ours. Seconds until the first request, and between two. A screen that waits for its player has no connection.
    private enum firstSeconds = 5.0, silentSeconds = 30.0;
    private enum most = 1000, comingAtOnce = 8;     // of these, so many are taken in one step

    private static struct Visitor
    {
        uint number;
        ServerConnection link;
        double heardAt;
        bool spoke, waits;
    }

    private Desk desk;
    private TlsListener listener;
    private Visitor*[uint] visitors;
    private uint last;

    this(Endpoint local, TlsIdentity identity, Desk desk)
    {
        this.desk = desk;
        listener = new TlsListener(local, identity, authAlpn);
    }

    ushort port() const
    {
        return listener.port;
    }

    size_t count() const
    {
        return visitors.length;
    }

    /// Often, with the time in seconds.
    void step(double now)
    {
        foreach (_; 0 .. comingAtOnce)
        {
            auto link = listener.receive();
            if (!link)
                break;
            if (visitors.length >= most)
            {
                link.close();
                continue;
            }
            link.accept();          // a long password does not fit into the first small frame. Each message has a limit of its own
            visitors[++last] = new Visitor(last, link, now);
        }
        foreach (one; visitors.values)
            read(*one, now);
        foreach (said; desk.step(now))
            if (auto found = said.visitor in visitors)
            {
                auto one = *found;
                if (said.isSession)
                    one.link.send(Channel.reliable, AuthOpcode.session, bodyOf(said.session));
                else
                    one.link.send(Channel.reliable, AuthOpcode.authAnswer, bodyOf(said.answer));
                one.waits = false;
                one.heardAt = now;
            }
        foreach (one; visitors.values)
        {
            one.link.flush();
            if (!one.waits && now - one.heardAt > (one.spoke ? silentSeconds : firstSeconds))
                one.link.close();
            if (one.link.state == LinkState.closed)
                visitors.remove(one.number);
        }
    }

    void close()
    {
        listener.close();
        foreach (one; visitors.values)
            one.link.close();
        visitors = null;
    }

    private void read(ref Visitor one, double now)
    {
        Packet packet;
        if (one.waits || !one.link.receive(packet))
            return;
        one.heardAt = now;
        one.spoke = true;
        try
        {
            if (packet.op < AuthOpcode.register || packet.op > AuthOpcode.logout)
                throw new WireException("no request");
            desk.ask(one.number, one.link.address, cast(AuthOpcode) packet.op, packet.body_, now);
            one.waits = true;
        }
        catch (WireException)
            one.link.close();
    }
}
