/// Whoever has logged in again and still chooses is away from the world as before: 60 s in a yard, 30 s in a match, by the real rows.
module engine.server.test.choosing;

import engine.protocol;
import engine.server.gate : GateRules;
import engine.server.test.house;

/// Logged in, and enters nothing.
private Guest chooser(ref House house, ubyte account)
{
    auto guest = house.connect;
    guest.send(Hello(protocolHash, 1, [account]));
    return guest;
}

private void pass(ref House house, uint seconds, Guest*[] guests...)
{
    foreach (i; 0 .. seconds)
    {
        foreach (guest; guests)
            guest.send(Ping(i));
        house.run(1, guests);
    }
}

unittest // their unit goes after a minute, also when the line breaks again in between, and then they come in as somebody new
{
    auto house = House.open(GateRules.init, true);
    auto one = house.login(1), other = house.login(2);
    pass(house, 1, &one, &other);
    assert(other.units.length == 2);
    auto again = chooser(house, 1);
    pass(house, 30, &again, &other);
    assert(again.got(Opcode.characters) == 1 && other.units.length == 2);
    again.send(Goodbye(GoodbyeReason.leaving));
    auto third = chooser(house, 1);
    pass(house, 28, &third, &other);
    assert(other.units.length == 2);
    pass(house, 4, &third, &other);                     // 62 s
    assert(other.units.length == 1);
    third.send(PlayCharacter(1, 1));
    pass(house, 1, &third, &other);
    assert(third.area.matchId && third.units.length == 2 && other.units.length == 2);
}

unittest // whoever chooses within the minute finds the unit that stood there
{
    auto house = House.open(GateRules.init, true);
    auto one = house.login(1), other = house.login(2);
    pass(house, 1, &one, &other);
    auto again = chooser(house, 1);
    pass(house, 50, &again, &other);
    again.send(PlayCharacter(1, 1));
    pass(house, 20, &again, &other);
    assert(again.area.you == one.area.you && other.units.length == 2 && other.got(Opcode.removeUnit) == 0);
}

unittest // a match in which nobody plays any more ends, though both sit at the choice
{
    auto house = House.open;
    auto one = house.login(1), two = house.login(2);
    pass(house, 1, &one, &two);
    assert(house.matches.count == 1);
    auto first = chooser(house, 1), second = chooser(house, 2);
    pass(house, 28, &first, &second);
    assert(house.matches.count == 1);
    pass(house, 4, &first, &second);                    // 32 s
    assert(house.matches.count == 0);
}
