/// Asks auth one thing at a time, each on a connection of its own: a screen that waits for its player holds none.
module engine.client.entrance.caller;

import engine.core.bytes : WireException;
import engine.net : Channel, Connection, LinkFault, LinkState, Packet;
import engine.protocol.authmessages;
import engine.protocol.codec : decode;

struct Heard
{
    enum Kind { nothing, answer, session, noLine }

    Kind kind;
    AuthAnswer answer;
    Session session;
    LinkFault fault;                /// with noLine: why it never opened, if one can tell
}

final class Caller
{
    /// Ours. As long as auth itself waits for its database, and a little for the line.
    private enum patience = 8.0;

    private Connection delegate() connect;
    private Connection link;
    private double left;

    /// Connect may throw.
    this(Connection delegate() connect)
    {
        this.connect = connect;
    }

    bool isWaiting() const
    {
        return link !is null;
    }

    void ask(T)(const T message)
    in (!isWaiting)
    {
        left = patience;
        try
            link = connect();
        catch (Exception)
        {
            link = null;
            left = 0;               // the next step says it
            return;
        }
        link.send(Channel.reliable, opcodeOf!T, bodyOf(message));
        link.flush();
    }

    /// Often, with the seconds since the last time.
    Heard step(double seconds)
    {
        if (!link)
        {
            const failed = left == 0;
            left = double.nan;
            return failed ? Heard(Heard.Kind.noLine) : Heard.init;
        }
        Heard heard;
        Packet packet;
        if (link.receive(packet))
            heard = read(packet);
        else if (link.state == LinkState.closed || (left -= seconds) <= 0)
            heard.kind = Heard.Kind.noLine;
        else
            link.flush();
        if (heard.kind == Heard.Kind.noLine)
            heard.fault = link.statistics.fault;
        if (heard.kind != Heard.Kind.nothing)
            close();
        return heard;
    }

    void close()
    {
        if (link)
            link.close();
        link = null;
        left = double.nan;
    }

    private static Heard read(const Packet packet)
    {
        try
            if (packet.op == AuthOpcode.session)
                return Heard(Heard.Kind.session, AuthAnswer.init, decode!Session(packet.body_));
            else if (packet.op == AuthOpcode.authAnswer)
                return Heard(Heard.Kind.answer, decode!AuthAnswer(packet.body_));
        catch (WireException) {}
        return Heard(Heard.Kind.noLine);        // it is not auth, or a newer one
    }
}
