/// Logging in, and everything that can go wrong with it.
module engine.server.test.gates;

import engine.net : LinkState, Packet;
import engine.protocol;
import engine.server.gate;
import engine.server.test.house;
import engine.server.test.support : spell;

unittest // two log in and are in a match; what one does, the other is told; a ping has the area's tick
{
    auto house = House.open;
    auto one = house.login(1);
    house.run(0.1);
    one.read();
    assert(one.ops == [ushort(Opcode.welcome), ushort(Opcode.characters)] && house.matches.count == 0);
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
    fourth.read();
    assert(fourth.got(Opcode.welcome) == 1 && !fourth.got(Opcode.refused));
}

unittest // Somebody with other rows is told that it is another version, whatever the ticket says, and nobody hears of them. With the same number they come in
{
    GateRules rules = {build: 77};
    auto house = House.open(rules);
    auto other = house.connect, same = house.connect;
    other.send(Hello(protocolHash, 76, [1]));
    same.send(Hello(protocolHash, 77, [3]));
    house.run(0.05);
    assert(other.final_!Refused == Refused(RefusedReason.wrongProtocol, 0) && !other.got(Opcode.welcome));
    same.read();
    assert(same.got(Opcode.welcome) == 1 && !same.got(Opcode.refused));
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
    assert(house.gate.lines.lost == 1);                                 // only that one: the others were told to go, or had not logged in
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
    house.run(29.5);                             // for the last one who went it is kept for 30 s
    assert(house.matches.count == 1);
    house.run(1);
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

unittest // Somebody new, step by step: nobody is there, what cannot be, a name that somebody has, and then into the world as another class than the one they made
{
    import engine.protocol.messages : List = Characters;

    auto house = House.open(GateRules.init, true);
    auto other = house.login(2);
    auto one = house.connect;
    one.send(Hello(protocolHash, 1, [9, 0]));
    house.run(0.1, &one, &other);
    assert(one.final_!List.all.length == 0 && !one.got(Opcode.enterArea));
    uint request;
    CharacterResult after(T)(T message)
    {
        message.request = ++request;
        one.send(message);
        one.ops = null;
        house.run(0.6, &one, &other);                                   // two of them a second
        assert(one.got(Opcode.characterAnswer) == 1 && one.answer.request == request);
        return one.answer.result;
    }
    assert(after(PlayCharacter(0, 1)) == CharacterResult.noCharacter);
    assert(after(CreateCharacter(0, "E", 1)) == CharacterResult.badName);
    assert(after(CreateCharacter(0, "computer", 1)) == CharacterResult.reservedName);
    assert(after(CreateCharacter(0, "Else", 13)) == CharacterResult.badClass);
    assert(after(CreateCharacter(0, "bO", 1)) == CharacterResult.nameTaken);
    assert(after(CreateCharacter(0, "eLSE", 1)) == CharacterResult.created);
    assert(one.final_!List.all == [CharacterRow("Else", 1, 0)]);
    assert(after(CreateCharacter(0, "Other", 1)) == CharacterResult.hasCharacter);
    assert(after(PlayCharacter(0, 13)) == CharacterResult.badClass);
    one.send(PlayCharacter(++request, 2));
    house.run(0.1, &one, &other);
    assert(one.got(Opcode.enterArea) == 1 && one.units[one.area.you].name == "Else" && one.units[one.area.you].definition == 2);
    assert(other.units.length == 2);
    // in the world nobody chooses any more
    one.send(PlayCharacter(++request, 1));
    house.run(0.1, &one, &other);
    assert(one.final_!Goodbye.reason == GoodbyeReason.badMessage);
    // whoever makes one before they were told whom they have is no client of ours
    auto hasty = house.connect;
    hasty.send(Hello(protocolHash, 1, [4]));
    hasty.send(CreateCharacter(1, "Anna", 1));
    house.run(0.1, &hasty);
    assert(hasty.final_!Goodbye.reason == GoodbyeReason.badMessage);
}

unittest // Two make the same name in the same step: one has it, and the other is told
{
    auto house = House.open(GateRules.init, true);
    Guest[2] guests;
    foreach (i, ref guest; guests)
    {
        guest = house.connect;
        guest.send(Hello(protocolHash, 1, [cast(ubyte) i, 0]));
    }
    house.run(0.1, &guests[0], &guests[1]);
    foreach (ref guest; guests)
        guest.send(CreateCharacter(1, "Else", 1));
    house.run(0.1, &guests[0], &guests[1]);
    assert(guests[0].answer.result == CharacterResult.created && guests[1].answer.result == CharacterResult.nameTaken);
}
