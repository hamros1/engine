/// Logging in, and everything that can go wrong with it.
module engine.server.test.gates;

import engine.core.bytes : ByteWriter;
import engine.core.math : Vec3;
import engine.game.mapdata : buildCollision;
import engine.game.rules : Rules;
import engine.game.unit : Body;
import engine.net : Connection, LinkState, memoryPair, NetChannel = Channel, Packet;
import engine.protocol;
import engine.server.gate;
import engine.server.matches;
import engine.server.test.support;
import std.math : PI;

/// A server and its clients, with a clock that the test moves.
private struct House
{
    Gate gate;
    Matches matches;
    double now = 0;

    static House open(GateRules rules = GateRules.init)
    {
        House house;
        house.gate = new Gate(rules, (const(ubyte)[] ticket) =>
            ticket.length == 1 ? Admission(true, ticket[0]) : Admission(false, 0, RefusedReason.oldTicket));
        auto tables = withoutLuck;
        MatchPlan plan = {area: areaRows[0], rules: new Rules(tables), map: flatGround, mode: tables.matchModes[0].id, rulesNumber: 8,
            starts: [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), PI)]};
        house.matches = new Matches(plan, account => Character(account % 2 ? "Erna" : "Bo", account % 2 ? mage : rogue, 80), 1);
        return house;
    }

    Guest connect()
    {
        auto pair = memoryPair;
        gate.connected(pair.server);
        return Guest(pair.client);
    }

    Guest login(ubyte account)
    {
        auto guest = connect;
        guest.send(Hello(protocolHash, 1, [account]));
        return guest;
    }

    void run(double seconds)
    {
        foreach (_; 0 .. cast(int)(seconds * 60 + 0.5))
        {
            now += 1 / 60.0;
            matches.step(gate, gate.poll(now, &matches.tickOf), now);
            gate.flush();
        }
    }
}

private struct Guest
{
    Connection link;
    ushort[] ops;
    Packet last;

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        link.send(cast(NetChannel) messageInfoFor!T.channel, messageInfoFor!T.op, writer.bytes);
        link.flush();
    }

    void sendRaw(ushort op, const(ubyte)[] body_)
    {
        link.send(NetChannel.reliable, op, body_);
        link.flush();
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
        import std.algorithm : count;

        return ops.count(op);
    }

    /// The last message, which must be of this kind.
    T final_(T)()
    {
        read();
        assert(last.op == messageInfoFor!T.op);
        return decode!T(last.body_);
    }
}

unittest // two log in and are in a match; what one does, the other is told; a ping has the area's tick
{
    auto house = House.open;
    auto one = house.login(1);
    house.run(0.1);
    one.read();
    assert(one.ops == [ushort(Opcode.welcome)] && house.matches.count == 0);
    auto other = house.login(2);
    house.run(0.1);
    one.read();
    other.read();
    assert(house.matches.count == 1 && one.got(Opcode.enterArea) == 1 && one.got(Opcode.spawnUnit) == 2 && other.got(Opcode.spawnUnit) == 2);
    one.send(CastSpell(1, spell("frostbolt"), 2, 0));
    house.run(0.05);
    one.read();
    other.read();
    assert(one.got(Opcode.castAnswer) == 1 && one.got(Opcode.castStarted) == 1 && other.got(Opcode.castStarted) == 1);
    one.read();
    one.send(Ping(5, 77));
    house.run(1 / 60.0);
    Packet packet;
    Pong pong;
    while (one.link.receive(packet))
        if (packet.op == Opcode.pong)
            pong = decode!Pong(packet.body_);
    assert(pong.sequence == 5 && pong.clientTime == 77 && pong.tick > 5 && pong.tick < 12);
}

unittest // who is refused, and why
{
    GateRules rules = {most: 2};
    auto house = House.open(rules);
    auto old = house.connect, stranger = house.connect;
    old.send(Hello(protocolHash + 1, 1, [1]));
    stranger.send(Hello(protocolHash, 1, [1, 2]));
    auto third = house.login(3);
    house.run(0.05);
    assert(old.final_!Refused == Refused(RefusedReason.wrongProtocol, 0));
    assert(stranger.final_!Refused == Refused(RefusedReason.oldTicket, 0));
    assert(third.final_!Refused == Refused(RefusedReason.full, 30));
    house.run(1.1);
    assert(house.gate.count == 0 && old.link.state == LinkState.closed);
    auto fourth = house.login(3);
    house.run(0.05);
    assert(fourth.final_!Welcome.tickRate == 60);
}

unittest // an old client may send a Hello that is laid out in another way: it is told to update all the same
{
    auto house = House.open;
    auto old = house.connect;
    old.sendRaw(Opcode.hello, [1, 2, 3, 4, 5, 6, 7, 8, 99]);
    auto broken = house.connect;
    broken.sendRaw(Opcode.hello, [1, 2, 3]);
    house.run(0.05);
    assert(old.final_!Refused.reason == RefusedReason.wrongProtocol);
    assert(broken.final_!Goodbye.reason == GoodbyeReason.badMessage);
}

unittest // silence, nonsense, haste, and what is not allowed yet
{
    auto house = House.open;
    auto quiet = house.connect;
    auto lonely = House.open;
    auto early = lonely.login(1);
    auto asleep = house.login(1), odd = house.login(5), hasty = house.login(7);
    house.run(0.05);
    lonely.run(0.05);
    early.send(SetTarget(1));                                           // not in an area
    lonely.run(0.05);
    odd.sendRaw(999, []);
    foreach (uint i; 0 .. 9)
        hasty.send(Ping(i));                                            // 4 a second, so 8 at once pass
    house.run(0.05);
    assert(early.final_!Goodbye.reason == GoodbyeReason.badMessage && odd.final_!Goodbye.reason == GoodbyeReason.badMessage);
    assert(hasty.final_!Goodbye.reason == GoodbyeReason.tooFast && hasty.got(Opcode.pong) == 8);
    house.run(5);
    assert(quiet.final_!Goodbye.reason == GoodbyeReason.silent && asleep.link.state == LinkState.open);
    house.run(5);
    assert(asleep.final_!Goodbye.reason == GoodbyeReason.silent);
    house.run(1.1);
    assert(house.gate.count == 0);
}

unittest // the same account again takes over, in the same match, and the first is told
{
    auto house = House.open;
    auto one = house.login(1), other = house.login(2);
    house.run(0.5);
    auto again = house.login(1);
    house.run(0.5);
    assert(one.final_!Goodbye.reason == GoodbyeReason.replaced);
    again.read();
    other.read();
    assert(house.matches.count == 1 && again.got(Opcode.enterArea) == 1 && again.got(Opcode.spawnUnit) == 2);
    assert(other.got(Opcode.enterArea) == 1 && other.got(Opcode.removeUnit) == 0);
}

unittest // nonsense in an area, a match with nobody left, and the next match after one is over
{
    auto house = House.open;
    auto one = house.login(1), other = house.login(2);
    house.run(0.1);
    one.sendRaw(Opcode.setTarget, [1]);          // half a number
    house.run(0.1);
    assert(one.final_!Goodbye.reason == GoodbyeReason.badMessage && house.matches.count == 1);
    other.send(Goodbye(GoodbyeReason.leaving));
    house.run(0.1);
    assert(house.matches.count == 0);

    auto third = house.login(3), fourth = house.login(4);
    house.run(0.1);
    uint request;
    foreach (second; 0 .. 120)
    {
        third.read();
        fourth.read();
        third.send(CastSpell(++request, spell("frostbolt"), 2, 0));
        fourth.send(Ping(request));
        house.run(1);
    }
    third.read();
    fourth.read();
    assert(third.got(Opcode.enterArea) >= 2 && third.got(Opcode.enterArea) == fourth.got(Opcode.enterArea));
    house.gate.close();
    house.run(0.05);
    assert(third.final_!Goodbye.reason == GoodbyeReason.closing);
}

unittest // Old commands and an acknowledgement for a different match cannot use up a request number.
{
    auto house = House.open;
    auto one = house.login(1), other = house.login(2);
    house.run(0.1);
    const press = CastSpell(1, spell("frostbolt"), 2, 0);
    one.send(AreaReady(2));         // first match is 1
    one.send(press);
    house.run(0.1);
    one.read();                    // acknowledges the actual EnterArea
    other.read();
    assert(!one.got(Opcode.castAnswer) && !other.got(Opcode.castStarted));
    one.send(press);
    house.run(0.1);
    one.read();
    other.read();
    assert(one.got(Opcode.castAnswer) == 1 && other.got(Opcode.castStarted) == 1);
}

unittest // After a stall everything comes at once, and nobody is sent away for it. More than fits in that time is still too much.
{
    foreach (tooMany; [false, true])
    {
        auto house = House.open;
        auto one = house.login(1), other = house.login(2);
        house.run(0.1);
        one.read();
        other.read();
        house.run(0.1);
        house.now += 5;                                                 // the server stands still
        foreach (uint i; 0 .. tooMany ? 450 : 400)                      // 120 at once, and 60 for each of 5.2 s: 432
            one.send(MoveInput(i + 1, 0, [Input()]));
        house.run(0.1);
        one.read();
        assert(one.got(Opcode.goodbye) == tooMany);
    }
}

unittest // A stale jump before AreaReady does not claim either the input or its outcome serial.
{
    auto house = House.open;
    auto one = house.login(1), other = house.login(2);
    house.run(0.1);
    Input press;
    press.flags.add(MoveButton.jump);
    auto jump = MoveInput(1, 0, [press]);
    one.send(AreaReady(2));
    one.send(jump);
    house.run(0.1);
    one.read();
    other.read();
    assert(!one.got(Opcode.jumpResult));
    one.send(jump);
    one.send(jump);
    house.run(0.1);
    one.read();
    other.read();
    assert(one.got(Opcode.jumpResult) == 1 && !other.got(Opcode.jumpResult));
}
