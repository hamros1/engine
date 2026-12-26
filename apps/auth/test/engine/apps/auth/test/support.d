/// A whole auth on a database of its own, with clients that speak TLS to it. The rows are the real ones.
module engine.apps.auth.test.support;

import engine.apps.auth.rows : AuthTables, commonPasswords;
import engine.assets.content : Content;
import engine.auth;
import engine.auth.tickets : TicketChecker, TicketFault;
import engine.core.log : Log, LogLine;
import engine.net;
import engine.platform.clock : Clock, unixMs;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol.authmessages;
import engine.protocol.codec : decode;
import engine.store : Database, Tap;
import engine.store.testing : TestDatabase;

enum gate = "127.0.0.1:7400";
enum good = "a quite long password";

final class Office
{
    TestDatabase base;
    Database look;                  /// beside auth, to see and change what it keeps
    Door door;
    Mail[] mails;
    string[] lines;                 /// of the log
    bool postIsBroken;
    double skipped = 0;             /// seconds that only the door believes in
    bool still;                     /// no time passes for the door, however slow this computer is
    Desk desk;
    private TemporaryDirectory folder;
    private string key, pin;
    private Clock clock;
    private double now = 0;

    /// Null without a database for tests.
    static Office opened(Tap tap = null)
    {
        auto base = TestDatabase.made("../..");
        return base ? new Office(base, tap) : null;
    }

    private this(TestDatabase base, Tap tap)
    {
        this.base = base;
        folder = TemporaryDirectory.create();
        const identity = developmentIdentity(folder.path);
        pin = certificateFingerprint(identity.certificatePem);
        key = newTicketKey;
        clock = Clock.started;
        const log = Log((const LogLine line) @trusted { synchronized (this) lines ~= line.message; }, "auth");
        desk = new Desk(base.address, Content.named("../..", "free").load!AuthTables.limits[0], commonPasswords, key, gate, (const Mail mail) { if (postIsBroken) throw new Exception("broken by the test"); mails ~= mail; }, log, tap);
        door = new Door(Endpoint("127.0.0.1", 0), identity, desk);
        look = new Database(base.address);
    }

    void close()
    {
        door.close();
        desk.close();
        look.close();
        base.drop();
    }

    Connection connect()
    {
        return connectTls(Endpoint("127.0.0.1", door.port), TlsTrust.pin(pin), authAlpn);
    }

    void step()
    {
        import core.thread : Thread;
        import core.time : msecs;

        if (!still)
            now = clock.seconds;
        door.step(now + skipped);
        Thread.sleep(1.msecs);
    }

    /// Whose ticket it is, or 0. Each call is a gate that has just begun, long ago.
    ulong accountOf(const Session session)
    {
        ulong account;
        auto checker = new TicketChecker(publicHalf(key), gate, 0);
        checker.use(session.ticket, unixMs, account);
        return account;
    }

    /// The code in the last mail.
    string code()
    {
        return mails[$ - 1].title[$ - 8 .. $];
    }

    void forgive()
    {
        look.run("update failed_logins set free_at = now()");
    }

    /// As if all mails had been sent long ago.
    void age(string time)
    {
        look.run("update mail_codes set made_at = made_at - $1::interval", time);
    }

    /// Without the limit on tries from one place, which has a test of its own.
    void later()
    {
        skipped += 61;
    }
}

struct Got
{
    AuthResult result;              /// done: a session
    uint waitMs;
    Session session;
}

/// One request on a connection of its own.
Got ask(T)(Office office, const T message)
{
    auto link = office.connect();
    scope (exit)
        link.close();
    return ask(office, link, message);
}

Got ask(T)(Office office, Connection link, const T message)
{
    link.send(Channel.reliable, opcodeOf!T, bodyOf(message));
    const until = office.clock.seconds + 20;
    while (office.clock.seconds < until)
    {
        link.flush();
        office.step();
        Packet packet;
        if (link.receive(packet))
        {
            office.step();                  // a mail goes out after the answer
            if (packet.op == AuthOpcode.session)
                return Got(AuthResult.done, 0, decode!Session(packet.body_));
            const answer = decode!AuthAnswer(packet.body_);
            return Got(answer.result, answer.waitMs);
        }
        assert(link.state != LinkState.closed, "auth closed the line");
    }
    assert(false, "no answer");
}

/// Somebody with an account and a session.
Session made(Office office, string email, string password = good, bool stays = false)
{
    assert(ask(office, Register(email, password)).result == AuthResult.codeSent);
    auto got = ask(office, Confirm(email, password, office.code, stays));
    assert(got.result == AuthResult.done);
    return got.session;
}
