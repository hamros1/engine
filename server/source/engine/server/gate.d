/// Where clients connect. Knows whether each is new, logged in or in an area, and nothing else of the game: what is not for the gate is passed on as
/// bytes. Audit 8, section 4.7.
module engine.server.gate;

import engine.core.bytes : ByteWriter, WireException;
import engine.core.time : ticksPerSecond;
import engine.net : LinkState, NetChannel = Channel, Packet, ServerConnection;
import engine.protocol;
import engine.protocol.schema : Channel, Direction, Opcode, State;
import std.algorithm : count, max, min, remove;

/// What somebody's ticket says. Why counts only for those who are not admitted.
struct Admission
{
    bool admitted;
    ulong account;
    RefusedReason why = RefusedReason.badTicket;
}

alias CheckTicket = Admission delegate(const(ubyte)[] ticket);

struct GateRules
{
    uint most = 1000;               /// connections at once
    double helloSeconds = 5;        /// from the connection to its Hello
    double silentSeconds = 10;
    double lingerSeconds = 1;       /// after the last message
    ushort retrySeconds = 30;       /// when it is full
    uint build = 1;                 /// what a Hello must say: the number of the rows that both sides have alike
    // The next four are ours. The user agreed to 20, 8 and 3 ms on 25 December 2026
    uint mostFromPlace = 20;        /// connections at once from one address, so that no single computer fills all the places
    uint comingAtOnce = 8;          /// taken in one step. The others wait in the system
    uint askingAtOnce = 256;        /// looked at in one step, with those who are closed at once since their place has enough
    double strangerSeconds = 0.003; /// of each step, for all who have not said Hello. Whoever is inside comes first, and no flood takes their time
}

/// For whoever runs the areas.
struct FromGate
{
    enum Kind { arrived, left, message }

    Kind kind;
    uint session;
    ulong account;                  /// of who arrived
    ushort op;
    immutable(ubyte)[] body_;
}

/// How all lines do together, in numbers alone.
struct LinesState
{
    float longestDelayMs;           /// nan without anybody
    ulong resent, lost;             /// since the start. Lost: somebody was logged in, and nobody said goodbye
}

final class Gate
{
    private enum packetsAtOnce = 256;

    private static struct Session
    {
        uint number;
        ServerConnection link;
        string place;
        State state = State.newConnection;
        ulong account;
        double since = 0;           /// it came, or the last message was sent
        double heardAt = 0;
        bool leaving;               /// the last message was sent
        Packet[] waiting;
        Recent[Opcode.max + 1] recent;
    }

    const GateRules rules;
    private CheckTicket check;
    private double delegate() clock;        /// null: there is always time left
    private size_t turn;                    /// which stranger comes first in the next step
    private Session*[] sessions;            /// the first who came first
    private Session*[uint] byNumber;        /// the same
    private uint lastNumber;
    private FromGate[] events;
    private double now = 0;
    private ulong resentBefore, lost;       /// on the lines that are gone

    /// The clock goes on during a step, in seconds.
    this(const GateRules rules, CheckTicket check, double delegate() clock = null)
    {
        this.rules = rules;
        this.check = check;
        this.clock = clock;
    }

    /// False: its place has enough, and it is closed.
    bool connected(ServerConnection link)
    {
        const place = link.address;     // empty without a network
        if (place.length && sessions.count!(session => session.place == place) >= rules.mostFromPlace)
        {
            link.close();
            return false;
        }
        auto session = new Session(++lastNumber, link, place);
        session.since = session.heardAt = now;
        sessions ~= session;
        byNumber[session.number] = session;
        if (sessions.length > rules.most)
            refuse(*session, RefusedReason.full, rules.retrySeconds);
        return true;
    }

    /// Once in every step, with the time in seconds. TickOf gives the tick of a session's area.
    FromGate[] poll(double now, scope uint delegate(uint session) tickOf)
    {
        this.now = now;
        // a new login can end another session, so nobody is taken from the list while it is gone through
        Session*[] strangers;
        foreach (session; sessions)
            if (session.state == State.newConnection)
                strangers ~= session;
            else
                serve(*session, tickOf);
        // Their encryption is what costs, and a thousand can come at once. Whoever had no turn is first in the next step
        const until = clock ? clock() + rules.strangerSeconds : 0;
        size_t had;
        if (turn >= strangers.length)
            turn = 0;
        strangers = strangers[turn .. $] ~ strangers[0 .. turn];
        for (; had < strangers.length && !(clock && had && clock() >= until); had++)
        {
            serve(*strangers[had], tickOf);
            strangers[had].link.flush();
        }
        foreach (session; strangers[had .. $])
            watch(*session);
        turn = had < strangers.length ? (turn + had) % strangers.length : 0;
        sessions = sessions.remove!(session => isOver(*session));
        auto result = events;
        events = null;
        return result;
    }

    void send(uint number, ushort op, Channel channel, scope const(ubyte)[] body_)
    {
        auto session = find(number);
        if (!session || session.leaving)
            return;
        if (op == Opcode.enterArea)
            session.state = State.inArea;
        session.link.send(cast(NetChannel) channel, op, body_);
    }

    /// Whoever runs the areas could not use what this client sent.
    void dismiss(uint number, GoodbyeReason reason)
    {
        if (auto session = find(number))
            bid(*session, reason);
    }

    /// Call it when everything of this step was given to send. Strangers had theirs in poll.
    void flush()
    {
        foreach (session; sessions)
            if (session.state != State.newConnection)
                session.link.flush();
    }

    /// The server ends.
    void close()
    {
        foreach (session; sessions)
            bid(*session, GoodbyeReason.closing);
    }

    LinesState lines() const
    {
        LinesState all = {resent: resentBefore, lost: lost};
        foreach (session; sessions)
        {
            const line = session.link.statistics;
            all.resent += line.resent;
            if (line.roundTripMs > 0 && !(all.longestDelayMs >= line.roundTripMs))
                all.longestDelayMs = line.roundTripMs;
        }
        return all;
    }

    size_t count() const
    {
        return sessions.length;
    }

    private void serve(ref Session session, scope uint delegate(uint) tickOf)
    {
        read(session);
        while (session.waiting.length)
        {
            auto packet = session.waiting[0];
            session.waiting = session.waiting[1 .. $];
            if (!session.leaving)
                handle(session, packet, tickOf);
        }
        watch(session);
    }

    private void read(ref Session session)
    {
        Packet packet;
        while (session.waiting.length < packetsAtOnce && session.link.receive(packet))
        {
            // What was sent during a stall comes at once. Nobody gets more for it than an honest client sends in that time.
            const silence = min(now - session.heardAt, rules.silentSeconds);
            if (silence > 1)
                foreach (ref recent; session.recent)
                    recent.spare = max(recent.spare, silence);
            session.heardAt = now;
            if (!session.leaving)
                session.waiting ~= packet;
        }
    }

    private void handle(ref Session session, const ref Packet packet, scope uint delegate(uint) tickOf)
    {
        try
        {
            const info = checkIncoming(Direction.toServer, session.state, packet.op, packet.body_.length);
            if (session.recent[packet.op].isTooMany(now, info.perSecond))
            {
                bid(session, GoodbyeReason.tooFast);
                return;
            }
            switch (packet.op)
            {
            case Opcode.hello:
                greet(session, packet.body_);
                break;
            case Opcode.ping:
                const ping = decode!Ping(packet.body_);
                put(session, Pong(ping.sequence, ping.clientTime, session.state == State.inArea ? tickOf(session.number) : 0));
                break;
            case Opcode.goodbye:
                decode!Goodbye(packet.body_);
                leave(session);
                break;
            default:
                FromGate message = {kind: FromGate.Kind.message, session: session.number, op: packet.op, body_: packet.body_};
                events ~= message;
            }
        }
        catch (WireException)
            bid(session, GoodbyeReason.badMessage);
    }

    private void greet(ref Session session, immutable(ubyte)[] body_)
    {
        if (helloProtocol(body_) != protocolHash)
        {
            refuse(session, RefusedReason.wrongProtocol);
            return;
        }
        const hello = decode!Hello(body_);
        if (hello.build != rules.build)
        {
            refuse(session, RefusedReason.wrongProtocol);       // the same to whoever reads it: another version
            return;
        }
        const admission = check(hello.ticket);
        if (!admission.admitted)
        {
            refuse(session, admission.why);
            return;
        }
        foreach (other; sessions)
            if (other.number != session.number && other.state != State.newConnection && other.account == admission.account && !other.leaving)
                bid(*other, GoodbyeReason.replaced);
        session.account = admission.account;
        session.state = State.loggedIn;
        session.link.accept();
        put(session, Welcome(session.number, 0, ticksPerSecond));
        FromGate arrived = {kind: FromGate.Kind.arrived, session: session.number, account: session.account};
        events ~= arrived;
    }

    private void watch(ref Session session)
    {
        if (session.leaving || session.link.state == LinkState.closed)
            return;
        if (session.state == State.newConnection)
        {
            if (now - session.since > rules.helloSeconds)
                bid(session, GoodbyeReason.silent);
        }
        else if (now - session.heardAt > rules.silentSeconds)
        {
            lost++;
            bid(session, GoodbyeReason.silent);
        }
    }

    private bool isOver(ref Session session)
    {
        const late = session.leaving && now - session.since > rules.lingerSeconds;
        if (session.link.state != LinkState.closed && !late)
            return false;
        lost += !session.leaving && session.state != State.newConnection;
        resentBefore += session.link.statistics.resent;
        leave(session);
        byNumber.remove(session.number);
        session.link.close();
        return true;
    }

    private void refuse(ref Session session, RefusedReason reason, ushort retrySeconds = 0)
    {
        put(session, Refused(reason, retrySeconds));
        leave(session);
    }

    private void bid(ref Session session, GoodbyeReason reason)
    {
        if (session.leaving)
            return;
        put(session, Goodbye(reason));
        leave(session);
    }

    private void leave(ref Session session)
    {
        if (session.leaving)
            return;
        session.leaving = true;
        session.since = now;
        if (session.state == State.newConnection)
            return;
        FromGate left = {kind: FromGate.Kind.left, session: session.number};
        events ~= left;
    }

    private void put(T)(ref Session session, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        session.link.send(cast(NetChannel) messageInfoFor!T.channel, messageInfoFor!T.op, writer.bytes);
    }

    private Session* find(uint number)
    {
        auto found = number in byNumber;
        return found ? *found : null;
    }
}

static assert(NetChannel.reliable == cast(NetChannel) Channel.reliable && NetChannel.unreliable == cast(NetChannel) Channel.unreliable);

/// When the latest messages of one kind came.
private struct Recent
{
    private double[] times;
    private size_t next;
    double spare = 0;               /// seconds of messages that may still come late, after a silence

    /// Whether more than twice the rate came within the last second, with this one, and the spare time is used up too.
    bool isTooMany(double now, uint perSecond) pure nothrow @safe
    {
        const most = 2 * perSecond;
        if (times.length == 0)
        {
            times = new double[most];
            times[] = -double.infinity;
        }
        const oldest = times[next];         // as many messages ago as are allowed
        times[next] = now;
        next = (next + 1) % times.length;
        if (now - oldest >= 1)
            return false;
        spare -= 1.0 / perSecond;
        return spare < -1e-6;
    }
}

@safe pure nothrow unittest // four at once are allowed and the fifth is not, but a second later they are again
{
    Recent recent;
    foreach (_; 0 .. 4)
        assert(!recent.isTooMany(10, 2));
    assert(recent.isTooMany(10.9, 2));
    Recent other;
    foreach (i; 0 .. 100)
        assert(!other.isTooMany(i * 0.25, 2));
    Recent late = {spare: 3};
    foreach (_; 0 .. 4 + 3 * 2)                     // two a second for three seconds more
        assert(!late.isTooMany(10, 2));
    assert(late.isTooMany(10, 2));
}
