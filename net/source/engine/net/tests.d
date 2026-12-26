module engine.net.tests;

version (unittest):

import engine.core.random : Random;
import engine.net;
import engine.net.framing;
import engine.net.tls : oldTlsServer, testIdentity, testRoot;
import engine.platform.clock : Clock;

@safe pure unittest // Header bytes and every split, including between the two length bytes.
{
    const whole = frame(0x1234, [1, 2, 3]);
    assert(whole == [5, 0, 0x34, 0x12, 1, 2, 3]);
    foreach (split; 0 .. whole.length)
    {
        Framer framer;
        Packet packet;
        const(ubyte)[] first = whole[0 .. split];
        const(ubyte)[] last = whole[split .. $];
        assert(framer.read(first, packet) == FrameRead.partial && first.length == 0);
        assert(framer.read(last, packet) == FrameRead.complete && last.length == 0);
        assert(packet.op == 0x1234 && packet.body_ == [1, 2, 3]);
    }

    Framer framer;
    const(ubyte)[] joined = frame(0xFFFF, []) ~ whole;
    Packet packet;
    assert(framer.read(joined, packet) == FrameRead.complete);
    assert(packet.op == 0xFFFF && packet.body_.length == 0 && joined == whole);
    assert(framer.read(joined, packet) == FrameRead.complete && joined.length == 0);
}

@safe pure unittest // Random inputs remain bounded and report malformed lengths at the header.
{
    auto random = Random(8);
    ubyte[1_024] noise;
    size_t rejected;
    foreach (attempt; 0 .. 20_000)
    {
        Framer framer;
        framer.limit = initialFrameLimit;
        const length = random.below(noise.length + 1);
        foreach (ref b; noise[0 .. length])
            b = cast(ubyte) random.next;

        size_t at;
        while (at < length)
        {
            const count = 1 + random.below(cast(uint)(length - at));
            const(ubyte)[] chunk = noise[at .. at + count];
            Packet packet;
            const result = framer.read(chunk, packet);
            if (result == FrameRead.invalid)
            {
                ++rejected;
                break;
            }
            at += count - chunk.length;
            if (result == FrameRead.complete)
                assert(packet.body_.length + 2 <= initialFrameLimit);
        }
    }
    assert(rejected > 10_000);
    const ubyte[2][3] invalid = [[0, 0], [1, 0], [1, 2]];
    foreach (ref length; invalid)
    {
        Framer framer;
        framer.limit = initialFrameLimit;
        Packet packet;
        const(ubyte)[] header = length;
        assert(framer.read(header, packet) == FrameRead.invalid);
    }
}

unittest // Both ends have the same limits and accounting as the TLS stream.
{
    auto pair = memoryPair();
    scope (exit) { pair.client.close(); pair.server.close(); }
    ubyte[511] body_;       // length = 2 bytes of opcode + 511 bytes of body
    Packet packet;
    pair.server.send(Channel.reliable, 7, body_[]);    // The limit is for what the server receives.
    assert(!pair.client.receive(packet));
    pair.server.flush();
    assert(pair.client.receive(packet) && packet.body_.length == body_.length);
    pair.client.send(Channel.unreliable, 8, body_[0 .. 510]);
    pair.client.flush();
    assert(pair.server.receive(packet) && packet.op == 8);
    assert(pair.client.statistics().sentBytes == 514 && pair.server.statistics().receivedBytes == 514);
    pair.client.send(Channel.reliable, 9, body_[]);
    pair.client.flush();
    assert(!pair.server.receive(packet) && pair.server.state == LinkState.closed);

    auto accepted = memoryPair();
    scope (exit) { accepted.client.close(); accepted.server.close(); }
    accepted.server.accept();
    accepted.client.send(Channel.reliable, 9, body_[]);
    accepted.client.flush();
    assert(accepted.server.receive(packet) && packet.op == 9 && packet.body_.length == body_.length);
    assert(accepted.server.state == LinkState.open);
    const counts = accepted.server.statistics();
    assert(counts.receivedPackets == 1 && counts.receivedBytes == 515 && counts.roundTripMs == 0);
    accepted.client.send(Channel.reliable, 10, [5, 6]);
    accepted.client.close();
    assert(accepted.server.receive(packet) && packet.op == 10 && packet.body_ == [5, 6]);
    assert(!accepted.server.receive(packet) && accepted.server.state == LinkState.closed);
}

unittest // Loss holds stream data until its retry delay. Nothing is dropped or reordered.
{
    auto pair = memoryPair();
    double time = 0;
    auto client = simulate(pair.client, LinkSimulation(20, 0, 100, 30), 19, () => time);
    scope (exit) { client.close(); pair.server.close(); }
    client.send(Channel.unreliable, 100, [9]);
    client.send(Channel.reliable, 101, [7, 8]);
    Packet packet;
    time = 0.049;
    assert(!client.receive(packet) && !pair.server.receive(packet));
    time = 0.051;
    assert(!client.receive(packet));
    assert(pair.server.receive(packet) && packet.op == 100 && packet.body_ == [9]);
    assert(pair.server.receive(packet) && packet.op == 101 && packet.body_ == [7, 8]);
    const counts = client.statistics();
    assert(counts.resent == 2 && counts.roundTripMs == 100 && counts.sentPackets == 2 && counts.sentBytes == 11);

    pair.server.send(Channel.reliable, 102, [6]);
    pair.server.flush();
    assert(!client.receive(packet));
    time = 0.1;
    assert(!client.receive(packet));
    time = 0.102;
    assert(client.receive(packet) && packet.op == 102 && packet.body_ == [6]);
    assert(client.statistics().resent == 3);
}

unittest // Explicit close releases pending simulated sends without a further poll or clock advance.
{
    auto pair = memoryPair();
    auto client = simulate(pair.client, LinkSimulation(50, 0, 100, 25), 27, () => 0.0);
    scope (exit) { client.close(); pair.server.close(); }
    client.send(Channel.unreliable, 1, [7]);
    client.send(Channel.reliable, 2, [8, 9]);
    client.flush();
    Packet packet;
    assert(!pair.server.receive(packet));
    client.close();
    assert(pair.server.receive(packet) && packet.op == 1 && packet.body_ == [7]);
    assert(pair.server.receive(packet) && packet.op == 2 && packet.body_ == [8, 9]);
    assert(!pair.server.receive(packet) && pair.server.state == LinkState.closed);
}

unittest // A repeated seed gives the same jitter and retry outcomes.
{
    auto left = memoryPair();
    auto right = memoryPair();
    double now = 0;
    const config = LinkSimulation(30, 25, 30, 50);
    auto a = simulate(left.client, config, 104, () => now);
    auto b = simulate(right.client, config, 104, () => now);
    scope (exit) { a.close(); b.close(); left.server.close(); right.server.close(); }
    foreach (ushort op; 1 .. 21)
    {
        a.send(Channel.unreliable, op, []);
        b.send(Channel.unreliable, op, []);
    }
    ushort expected = 1;
    foreach (ms; 0 .. 200)
    {
        now = ms / 1_000.0;
        Packet first, second;
        assert(!a.receive(first) && !b.receive(second));
        while (left.server.receive(first))
        {
            assert(right.server.receive(second) && first.op == expected && second.op == expected);
            ++expected;
        }
        assert(!right.server.receive(second));
    }
    assert(expected == 21 && a.statistics().resent == b.statistics().resent && a.statistics().resent > 0);
}

private struct Loopback
{
    Connection client;
    ServerConnection server;

    static Loopback connect(TlsListener listener, const TlsTrust trust, string name = gateAlpn)
    {
        auto client = connectTls(Endpoint("127.0.0.1", listener.port), trust, name);
        const clock = Clock.started();
        while (clock.seconds < 3)
        {
            auto server = listener.receive();
            if (server !is null)
                return Loopback(client, server);
        }
        assert(false, "loopback socket was not accepted");
    }

    void close()
    {
        client.close();
        server.close();
    }

    void handshake(bool expected)
    {
        const clock = Clock.started();
        while (clock.seconds < 3)
        {
            Packet packet;
            assert(!client.receive(packet) && !server.receive(packet));
            if (client.state == LinkState.open && server.state == LinkState.open)
            {
                assert(expected, "TLS accepted an invalid peer");
                return;
            }
            if (client.state == LinkState.closed)
            {
                assert(!expected, "TLS refused a valid peer");
                return;
            }
        }
        assert(false, "TLS handshake did not finish");
    }

    bool deliver(bool fromClient, out Packet packet)
    {
        auto sender = fromClient ? client : server;
        auto receiver = fromClient ? server : client;
        const clock = Clock.started();
        while (clock.seconds < 3)
        {
            Packet other;
            assert(!sender.receive(other));
            if (receiver.receive(packet))
                return true;
            if (receiver.state == LinkState.closed)
                return false;
        }
        assert(false, "loopback frame did not arrive");
    }
}

unittest // Real TLS, both channels on the same stream, including the 513-byte boundary.
{
    const root = testRoot();
    auto listener = new TlsListener(Endpoint("127.0.0.1", 0), testIdentity(root), gateAlpn);
    scope (exit) listener.close();
    auto pair = Loopback.connect(listener, TlsTrust.roots([root.certificatePem], "localhost"));
    scope (exit) pair.close();
    pair.handshake(true);
    ubyte[511] body_;
    Packet packet;
    pair.server.send(Channel.reliable, 1, body_[]);
    assert(pair.deliver(false, packet) && packet.op == 1 && packet.body_.length == 511);
    pair.client.send(Channel.unreliable, 2, body_[0 .. 510]);
    assert(pair.deliver(true, packet) && packet.op == 2 && packet.body_.length == 510);
    pair.client.send(Channel.reliable, 3, body_[]);
    assert(!pair.deliver(true, packet) && pair.server.state == LinkState.closed);

    auto accepted = Loopback.connect(listener, TlsTrust.roots([root.certificatePem], "127.0.0.1"));
    scope (exit) accepted.close();
    accepted.handshake(true);
    accepted.server.accept();
    expireTrafficKey(accepted.client);
    accepted.client.send(Channel.unreliable, 4, body_[]);
    assert(accepted.deliver(true, packet) && packet.op == 4 && packet.body_.length == 511);
    auto big = new ubyte[largestBody];
    foreach (i, ref byte_; big)
        byte_ = cast(ubyte) i;
    accepted.client.send(Channel.reliable, 5, big);
    accepted.client.send(Channel.unreliable, 6, [42]);
    assert(accepted.deliver(true, packet) && packet.op == 5 && packet.body_ == big);
    assert(accepted.deliver(true, packet) && packet.op == 6 && packet.body_ == [42]);
    assert(updatedTrafficKey(accepted.client));
    assert(accepted.client.statistics().sentPackets == 3);
    assert(accepted.server.statistics().receivedBytes == 515 + largestBody + 4 + 5);
    queuePartialFrame(accepted.client, [5, 0, 7, 0, 42]);    // Two body bytes still missing.
    Packet other;
    assert(!accepted.client.receive(other) && !accepted.server.receive(packet));
    assert(accepted.server.state == LinkState.open);
    accepted.client.close();
    assert(!accepted.deliver(true, packet) && accepted.server.state == LinkState.closed);
}

/// Poll only the peer, so a test cannot accidentally progress the sender's pending writes.
private bool receiveOnly(Connection peer, out Packet packet)
{
    const clock = Clock.started();
    while (clock.seconds < 3)
    {
        if (peer.receive(packet))
            return true;
        if (peer.state == LinkState.closed)
            return false;
    }
    assert(false, "loopback peer did not receive data or close");
}

unittest // Where another listens, or at an address that this computer does not have, a sentence says so. 100.127.255.254 is nobody's here
{
    import std.algorithm : canFind;
    import std.exception : collectExceptionMsg;

    auto first = new TlsListener(Endpoint("127.0.0.1", 0), testIdentity(), gateAlpn);
    scope (exit) first.close();
    foreach (at; [Endpoint("127.0.0.1", first.port), Endpoint("100.127.255.254", 0)])
        assert(collectExceptionMsg!CannotListen(new TlsListener(at, testIdentity(), gateAlpn)).canFind("cannot listen on " ~ at.ip));
}

unittest // One flush writes a batch from both channels in a single socket call.
{
    const root = testRoot();
    auto listener = new TlsListener(Endpoint("127.0.0.1", 0), testIdentity(root), gateAlpn);
    scope (exit) listener.close();
    auto pair = Loopback.connect(listener, TlsTrust.roots([root.certificatePem], "localhost"));
    scope (exit) pair.close();
    pair.handshake(true);

    Packet packet;
    const before = socketWrites(pair.client);
    foreach (ushort op; 1 .. 11)
        pair.client.send(op % 2 ? Channel.reliable : Channel.unreliable, op, [cast(ubyte) op]);
    assert(!pair.server.receive(packet));
    assert(socketWrites(pair.client) == before);
    pair.client.flush();
    assert(socketWrites(pair.client) == before + 1);
    foreach (ushort op; 1 .. 11)
    {
        assert(receiveOnly(pair.server, packet));
        assert(packet.op == op && packet.body_ == [op]);
    }
    assert(socketWrites(pair.client) == before + 1);
}

unittest // An explicit TLS close writes queued data. A send failure discards it.
{
    const root = testRoot();
    const trust = TlsTrust.roots([root.certificatePem], "localhost");
    auto listener = new TlsListener(Endpoint("127.0.0.1", 0), testIdentity(root), gateAlpn);
    scope (exit) listener.close();

    auto pair = Loopback.connect(listener, trust);
    scope (exit) pair.close();
    pair.handshake(true);
    pair.client.send(Channel.reliable, 21, [4, 5, 6]);
    pair.client.close();
    Packet packet;
    assert(pair.client.state == LinkState.closed);
    assert(receiveOnly(pair.server, packet) && packet.op == 21 && packet.body_ == [4, 5, 6]);
    assert(!receiveOnly(pair.server, packet));

    auto failed = Loopback.connect(listener, trust);
    scope (exit) failed.close();
    failed.handshake(true);
    failed.client.send(Channel.reliable, 22, [7]);
    const before = socketWrites(failed.client);
    failed.client.send(Channel.reliable, 23, new ubyte[largestBody + 1]);
    assert(failed.client.state == LinkState.closed && socketWrites(failed.client) == before);
    assert(!receiveOnly(failed.server, packet));
}

unittest // A flush before the handshake finishes leaves frames for receive to advance.
{
    const root = testRoot();
    auto listener = new TlsListener(Endpoint("127.0.0.1", 0), testIdentity(root), gateAlpn);
    scope (exit) listener.close();
    auto pair = Loopback.connect(listener, TlsTrust.roots([root.certificatePem], "localhost"));
    scope (exit) pair.close();
    pair.client.send(Channel.reliable, 31, [2, 4]);
    pair.client.flush();
    assert(pair.client.statistics().sentPackets == 0);

    Packet packet;
    assert(pair.deliver(true, packet) && packet.op == 31 && packet.body_ == [2, 4]);
}

private void handshake(TlsListener listener, const TlsTrust trust, bool expected, string name = gateAlpn)
{
    auto pair = Loopback.connect(listener, trust, name);
    scope (exit) pair.close();
    pair.handshake(expected);
}

/// What the client knows afterwards. Nobody there is no fault of this kind.
private LinkFault faultOf(TlsListener listener, const TlsTrust trust, string name)
{
    auto pair = Loopback.connect(listener, trust, name);
    scope (exit) pair.close();
    pair.handshake(false);
    return pair.client.statistics.fault;
}

unittest // A real socket refuses incompatible identities, trust roots, ALPN and TLS versions.
{
    const root = testRoot();
    const identity = testIdentity(root);
    const direct = TlsTrust.roots([root.certificatePem], "localhost");
    const local = Endpoint("127.0.0.1", 0);
    auto listener = new TlsListener(local, identity, gateAlpn);
    scope (exit) listener.close();
    handshake(listener, TlsTrust.roots([root.certificatePem], "wrong.example"), false);
    handshake(listener, TlsTrust.roots([testRoot().certificatePem], "localhost"), false);
    handshake(listener, direct, false, authAlpn);
    assert(faultOf(listener, direct, authAlpn) == LinkFault.otherVersion);          // told by the server, and no guess
    assert(faultOf(listener, TlsTrust.roots([testRoot().certificatePem], "localhost"), gateAlpn) == LinkFault.otherServer);

    auto expired = new TlsListener(local, testIdentity(root, true), gateAlpn);
    scope (exit) expired.close();
    handshake(expired, direct, false);

    auto wrong = new TlsListener(local, testIdentity(root, false, false), gateAlpn);
    scope (exit) wrong.close();
    handshake(wrong, direct, false);

    auto old = new TlsListener(local, oldTlsServer(identity, gateAlpn));
    scope (exit) old.close();
    handshake(old, direct, false);
}

version (DevelopmentTrust)
unittest // A pin identifies the leaf and still requires current certificate dates.
{
    const local = Endpoint("127.0.0.1", 0);
    const identity = testIdentity();
    auto listener = new TlsListener(local, identity, gateAlpn);
    scope (exit) listener.close();
    handshake(listener, TlsTrust.pin(certificateFingerprint(identity.certificatePem)), true);
    handshake(listener, TlsTrust.pin(certificateFingerprint(testIdentity().certificatePem)), false);
    assert(faultOf(listener, TlsTrust.pin(certificateFingerprint(testIdentity().certificatePem)), gateAlpn) == LinkFault.otherServer);

    const expiredIdentity = testIdentity(TlsIdentity.init, true);
    auto expired = new TlsListener(local, expiredIdentity, gateAlpn);
    scope (exit) expired.close();
    handshake(expired, TlsTrust.pin(certificateFingerprint(expiredIdentity.certificatePem)), false);
}

version (DevelopmentTrust)
unittest // First start, reuse, and rotation of an expired identity and its fingerprint on disk.
{
    import engine.net.tls : daysLeft;
    import engine.platform.securefiles : readPrivateText, TemporaryDirectory, writePrivateText;
    import std.path : buildPath;
    import std.string : strip;

    auto directory = TemporaryDirectory.create();
    const first = developmentIdentity(directory.path);
    const second = developmentIdentity(directory.path);
    assert(first == second);
    assert(daysLeft(first.certificatePem) == 180 || daysLeft(first.certificatePem) == 179);       // whole ones, a moment later
    const keyPath = buildPath(directory.path, "key.pem");
    const certPath = buildPath(directory.path, "certificate.pem");
    const pinPath = buildPath(directory.path, "fingerprint.txt");
    assert(readPrivateText(keyPath) == first.keyPem);
    assert(readPrivateText(certPath) == first.certificatePem);
    assert(readPrivateText(pinPath).strip == certificateFingerprint(first.certificatePem));

    // One that was made for 30 days, as before 25 December 2026, is kept until its last day
    const shorter = testIdentity();
    writePrivateText(keyPath, shorter.keyPem);
    writePrivateText(certPath, shorter.certificatePem);
    assert(developmentIdentity(directory.path) == shorter);

    const expired = testIdentity(TlsIdentity.init, true);
    writePrivateText(keyPath, expired.keyPem);
    writePrivateText(certPath, expired.certificatePem);
    const rotated = developmentIdentity(directory.path);
    assert(rotated != expired && rotated != first);
    auto listener = new TlsListener(Endpoint("127.0.0.1", 0), rotated, gateAlpn);
    scope (exit) listener.close();
    handshake(listener, TlsTrust.pin(readPrivateText(pinPath).strip), true);
}
