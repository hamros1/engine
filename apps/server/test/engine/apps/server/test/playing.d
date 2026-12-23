/// Two clients play through real encrypted connections: they arrive where no match is, ask for one, and one casts at the other there.
module engine.apps.server.test.playing;

import core.thread : Thread;
import core.time : msecs;
import engine.apps.server.house : House;
import engine.assets.content : Content;
import engine.core.bytes : ByteWriter;
import engine.net;
import engine.platform.clock : Clock;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.characters.memory : Memory;
import std.algorithm : count;

package struct Player
{
    Connection link;
    ushort[] ops;
    Packet last;
    SpawnUnit spawned;              /// the last one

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
            if (packet.op == Opcode.spawnUnit)
                spawned = decode!SpawnUnit(packet.body_);
            ops ~= packet.op;
            last = packet;
        }
    }

    size_t got(ushort op) const
    {
        return ops.count(op);
    }
}

unittest // with every set of content
{
    foreach (set; ["wow", "free"])
        play(Content.named("../..", set));
}

unittest // Alone for 15 s of the server's time, 8 before the first round, and then one of our own classes strikes, played by the computer.
{
    const content = Content.named("../..", "free");
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    auto house = new House(0, identity, 3, content, new Memory);
    auto one = Player(house.port, certificateFingerprint(identity.certificatePem), "Erna/curse_melee");
    double time = 0;
    bool sought, struck;
    foreach (i; 0 .. 60 * 60)
    {
        house.step(time += 1 / 60.0);
        one.read();
        if (i % 120 == 0)
            one.send(Ping(i, 0));
        if (!sought && one.got(Opcode.snapshot))
        {
            sought = true;
            one.send(SeekMatch(true));
        }
        struck |= one.got(Opcode.combatHit) > 0;
        if (struck)
            break;
        Thread.sleep(1.msecs);
    }
    assert(struck && house.running == 1 && one.spawned.name == "Computer" && time > 18);
    assert(one.spawned.definition >= 3 && one.spawned.definition <= 12);        // not Narai
}

private void play(const Content content)
{
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const pin = certificateFingerprint(identity.certificatePem);
    auto house = new House(0, identity, 1, content, new Memory);
    auto one = Player(house.port, pin, "Erna/mage"), other = Player(house.port, pin, "Bo/rogue"), stranger = Player(house.port, pin, "Eve/queen"),
        beast = Player(house.port, pin, "Eva/narai"),      // a creature's class is nobody's to play
        garbled = Player(house.port, pin, "\xff\xfe\xff/mage");  // no text at all
    const clock = Clock.started;
    bool sought, asked;
    const people = content.namesIn("people").length;        // all of them stand within 100 yards of the first two places
    while (clock.seconds < 14 && !one.got(Opcode.castAnswer))
    {
        house.step(clock.seconds);
        one.read();
        other.read();
        stranger.read();
        beast.read();
        garbled.read();
        if (!sought && one.got(Opcode.snapshot) && other.got(Opcode.snapshot))
        {
            sought = true;
            assert(house.running == 0 && one.got(Opcode.spawnUnit) == 2 + people && !one.got(Opcode.matchState));
            one.send(SeekMatch(true));
            other.send(SeekMatch(true));
        }
        if (!asked && one.got(Opcode.matchState) == 3)       // on coming, when it counts down, and when it begins 3 s later, or 8 where there are rounds
        {
            asked = true;
            one.send(CastSpell(1, 1, 2, 0));
        }
        Thread.sleep(2.msecs);
    }
    assert(one.got(Opcode.welcome) == 1 && one.got(Opcode.enterArea) == 2 && other.got(Opcode.spawnUnit) >= 3 + people);
    assert(one.got(Opcode.castAnswer) == 1 && house.running == 1);
    assert(stranger.last.op == Opcode.refused && decode!Refused(stranger.last.body_).reason == RefusedReason.badTicket);
    assert(beast.last.op == Opcode.refused && decode!Refused(beast.last.body_).reason == RefusedReason.badTicket);
    assert(garbled.last.op == Opcode.refused && decode!Refused(garbled.last.body_).reason == RefusedReason.badTicket);
    house.close();
    foreach (_; 0 .. 20)
    {
        house.step(clock.seconds);
        one.read();
        Thread.sleep(2.msecs);
    }
    assert(one.last.op == Opcode.goodbye && decode!Goodbye(one.last.body_).reason == GoodbyeReason.closing);
}
