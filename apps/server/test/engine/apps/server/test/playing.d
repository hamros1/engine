/// Two clients play through real encrypted connections: they arrive where no match is, ask for one, and one casts at the other there.
module engine.apps.server.test.playing;

import core.thread : Thread;
import core.time : msecs;
import engine.apps.server.house : House;
import engine.apps.server.test.booth : Booth;
import engine.assets.content : Content;
import engine.core.bytes : ByteWriter;
import engine.net;
import engine.platform.clock : Clock;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.characters.memory : Memory;
import engine.server.people : PeopleTables;
import std.algorithm : count;

package enum uint mage = 1, rogue = 2, curseMelee = 8, psychicCaster = 10, narai = 13;

package struct Player
{
    Connection link;
    ushort[] ops;
    Packet last;
    SpawnUnit spawned;              /// the last one
    CharacterAnswer answer;         /// the same
    private string name;
    private uint class_;

    /// Goes into the world as this class, and makes a character of this name first when there is none.
    this(ushort port, string pin, const(ubyte)[] ticket, string name, uint class_)
    {
        this.name = name;
        this.class_ = class_;
        link = connectTls(Endpoint("127.0.0.1", port), TlsTrust.pin(pin), gateAlpn);
        send(Hello(protocolHash, 1, ticket.dup));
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
            if (packet.op == Opcode.question)
                send(AnswerQuestion(decode!Question(packet.body_).number, true));       // their match is ready, and so are they
            if (packet.op == Opcode.characters)
            {
                if (decode!Characters(packet.body_).all.length)
                    send(PlayCharacter(2, class_));
                else
                    send(CreateCharacter(1, name, class_));
            }
            if (packet.op == Opcode.characterAnswer)
                answer = decode!CharacterAnswer(packet.body_);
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
    const booth = Booth.opened;
    auto house = new House(Endpoint("127.0.0.1", 0), identity, 3, content, new Memory, booth.checker);
    auto one = Player(house.port, certificateFingerprint(identity.certificatePem), booth.ticket(1), "Erna", curseMelee);
    double time = 0;
    bool sought, struck;
    size_t before;
    foreach (i; 0 .. 60 * 60)
    {
        house.step(time += 1 / 60.0);
        one.read();
        if (i % 120 == 0)
            one.send(Ping(i, 0));
        if (!sought && one.got(Opcode.snapshot))
        {
            sought = true;
            one.send(SeekMatch(true, 1, 1));
        }
        if (one.spawned.name != "")
            before = one.got(Opcode.combatHit);             // the chanting post in the village lands its spell on itself
        struck |= one.got(Opcode.combatHit) > before;
        if (struck)
            break;
        Thread.sleep(1.msecs);
    }
    assert(struck && house.running == 1 && one.spawned.name == "" && time > 18);
    assert(one.spawned.definition >= 3 && one.spawned.definition <= 12);        // not Narai
}

private void play(const Content content)
{
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const pin = certificateFingerprint(identity.certificatePem);
    const booth = Booth.opened, false_ = Booth.opened;
    auto house = new House(Endpoint("127.0.0.1", 0), identity, 1, content, new Memory, booth.checker);
    const ticket = booth.ticket(2);
    auto one = Player(house.port, pin, booth.ticket(1), "Erna", mage), other = Player(house.port, pin, ticket, "Bo", rogue),
        stranger = Player(house.port, pin, false_.ticket(3), "Eve", mage),
        beast = Player(house.port, pin, booth.ticket(4), "Eva", narai),      // a creature's class is nobody's to play
        garbled = Player(house.port, pin, cast(const(ubyte)[]) "Erna/mage", "Eve", mage),
        thief = Player.init;
    const clock = Clock.started;
    bool sought, asked;
    const people = content.load!PeopleTables.people.count!((ref const row) => row.map);     // who lives somewhere: all within 100 yards of the first two places
    while (clock.seconds < 14 && !one.got(Opcode.castAnswer))
    {
        house.step(clock.seconds);
        one.read();
        other.read();
        stranger.read();
        beast.read();
        garbled.read();
        if (sought)
            thief.read();
        if (!sought && one.got(Opcode.snapshot) && other.got(Opcode.snapshot) && beast.got(Opcode.characterAnswer) && stranger.got(Opcode.refused) && garbled.got(Opcode.refused))
        {
            sought = true;
            thief = Player(house.port, pin, ticket, "Bo", rogue);           // the same ticket once more
            assert(house.running == 0 && one.got(Opcode.spawnUnit) == 2 + people && !one.got(Opcode.matchState));
            one.send(SeekMatch(true, 1, 1));
            other.send(SeekMatch(true, 1, 1));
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
    assert(decode!Refused(stranger.last.body_).reason == RefusedReason.badTicket && decode!Refused(garbled.last.body_).reason == RefusedReason.badTicket);
    assert(decode!Refused(thief.last.body_).reason == RefusedReason.oldTicket && !other.got(Opcode.goodbye));
    assert(beast.answer.result == CharacterResult.badClass && !beast.got(Opcode.enterArea));
    house.close();
    foreach (_; 0 .. 20)
    {
        house.step(clock.seconds);
        one.read();
        Thread.sleep(2.msecs);
    }
    assert(one.last.op == Opcode.goodbye && decode!Goodbye(one.last.body_).reason == GoodbyeReason.closing);
}
