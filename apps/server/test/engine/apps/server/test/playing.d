/// Two clients play through real encrypted connections.
module engine.apps.server.test.playing;

import core.thread : Thread;
import core.time : msecs;
import engine.apps.server.house : House;
import engine.core.bytes : ByteWriter;
import engine.net;
import engine.platform.clock : Clock;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import std.algorithm : count;

private struct Player
{
    Connection link;
    ushort[] ops;
    Packet last;

    this(ushort port, string pin, string ticket)
    {
        link = connectTls(Endpoint("127.0.0.1", port), TlsTrust.pin(pin), gateAlpn);
        send(Hello(protocolHash, 1, cast(ubyte[]) ticket.dup));
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        link.send(messageInfoFor!T.channel ? engine.net.Channel.unreliable : engine.net.Channel.reliable, messageInfoFor!T.op, writer.bytes);
    }

    void read()
    {
        Packet packet;
        while (link.receive(packet))
        {
            if (packet.op == Opcode.enterArea)
                send(AreaReady(decode!EnterArea(packet.body_).matchId));
            ops ~= packet.op;
            last = packet;
        }
    }

    size_t got(ushort op) const
    {
        return ops.count(op);
    }
}

unittest
{
    play(false, "Erna/mage", "Bo/rogue", "Eve/queen");
    play(true, "Erna/sable", "Bo/sable", "Eve/mage");
}

private void play(bool trial, string first, string second, string wrong)
{
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const pin = certificateFingerprint(identity.certificatePem);
    auto house = new House("../..", 0, identity, 1, trial);
    auto one = Player(house.port, pin, first), other = Player(house.port, pin, second), stranger = Player(house.port, pin, wrong);
    const clock = Clock.started;
    bool asked;
    while (clock.seconds < 5 && !one.got(Opcode.castAnswer))
    {
        house.step(clock.seconds);
        one.read();
        other.read();
        stranger.read();
        if (!asked && one.got(Opcode.snapshot))
        {
            asked = true;
            one.send(CastSpell(1, 1, 2, 0));
        }
        Thread.sleep(2.msecs);
    }
    assert(one.got(Opcode.welcome) == 1 && one.got(Opcode.enterArea) == 1 && other.got(Opcode.spawnUnit) == 2);
    assert(one.got(Opcode.castAnswer) == 1 && house.running == 1);
    assert(stranger.last.op == Opcode.refused && decode!Refused(stranger.last.body_).reason == RefusedReason.badTicket);
    house.close();
    foreach (_; 0 .. 20)
    {
        house.step(clock.seconds);
        one.read();
        Thread.sleep(2.msecs);
    }
    assert(one.last.op == Opcode.goodbye && decode!Goodbye(one.last.body_).reason == GoodbyeReason.closing);
}
