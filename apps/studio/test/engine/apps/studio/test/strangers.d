/// Servers that are not the one that this game knows, or that speak another version, through real encrypted lines: each time one plain sentence.
module engine.apps.studio.test.strangers;

import engine.apps.studio.test.entrance;
import engine.net;
import engine.platform.clock : Clock;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;

private enum unknown = "This is another server than yours. You need the newest game.";
private enum tooOld = "Your game is too old for this server.";

/// A server with a certificate of its own, which says nothing.
private final class Server
{
    TlsListener listener;
    ServerConnection[] lines;
    string pin;

    this(string name)
    {
        auto folder = TemporaryDirectory.create();
        const identity = developmentIdentity(folder.path);
        pin = certificateFingerprint(identity.certificatePem);
        listener = new TlsListener(Endpoint("127.0.0.1", 0), identity, name);
    }

    Connection line(string pin, string name)
    {
        return connectTls(Endpoint("127.0.0.1", listener.port), TlsTrust.pin(pin), name);
    }

    /// Until the entrance says something.
    void serve(Walk walk)
    {
        const clock = Clock.started;
        while (!walk.entrance.message.length)
        {
            assert(clock.seconds < 5, "nothing was said");
            while (auto one = listener.receive())
                lines ~= one;
            Packet packet;
            foreach (one; lines)
                one.receive(packet);
            walk.step(0.001);
        }
    }
}

unittest // Another certificate, at auth: whoever writes a password stays where they are, and whoever comes back by themselves has no connection
{
    auto server = new Server(authAlpn), other = new Server(authAlpn);
    auto walk = new Walk;
    walk.toAuth = () => server.line(other.pin, authAlpn);
    walk.type("erna@example.org");
    walk.tab();
    walk.type("a quite long password");
    walk.enter();
    server.serve(walk);
    assert(walk.entrance.message == unknown && walk.entrance.title == "Log in");
    walk.enter();                                                   // the button still works, and says it again
    server.serve(walk);
    assert(walk.entrance.message == unknown);
}

unittest // Another version of auth: only a newer game helps, and the button leads back, also for whoever has never logged in
{
    auto server = new Server("engine-auth/2");
    auto walk = new Walk;
    walk.toAuth = () => server.line(server.pin, authAlpn);
    walk.type("erna@example.org");
    walk.tab();
    walk.type("a quite long password");
    walk.enter();
    server.serve(walk);
    assert(walk.entrance.message == tooOld && walk.entrance.title == "Your game is too old");
    walk.press(1);
    assert(walk.entrance.title == "Log in");
}

unittest // The same two at the gate, after auth has let them in
{
    foreach (isOld; [false, true])
    {
        auto server = new Server(isOld ? "engine-gate/2" : gateAlpn), other = new Server(gateAlpn);
        auto walk = new Walk(tokenOf(3));
        walk.toGate = () => server.line(isOld ? server.pin : other.pin, gateAlpn);
        walk.answers(sessionOf(4));
        server.serve(walk);
        assert(walk.entrance.message == (isOld ? tooOld : unknown));
        assert(walk.entrance.title == (isOld ? "Your game is too old" : "No connection"));
    }
}
