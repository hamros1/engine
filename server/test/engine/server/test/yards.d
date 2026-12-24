/// People who come and go while an area runs, with the real rows. The kinds: a match is seen 533 yards far, a yard 100, holds 40, and keeps a place
/// for 60 s. A place rests for 30 s, which are 1800 steps, before somebody else gets it.
module engine.server.test.yards;

import engine.core.math : Vec3;
import engine.game.events : MatchEnded;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId, unitId;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : canFind, count, filter;
import std.array : array;
import std.sumtype : match;

private Seat standing(string name, float x)
{
    return Seat(name, mage, 80, 0, Body(Vec3(x, 0, 0), 0));
}

private Area yard(Seat[] seats...)
{
    const rows = areaRows;
    return new Area(rows.kinds[1], new Rules(withoutLuck), flatGround, rows.areas[1].mode, 5, 8, seats.dup, 1, rows.areas[1].map);
}

private void step(Area area, Client*[UnitId] readers, uint steps = 1)
{
    foreach (_; 0 .. steps)
    {
        area.advance();
        foreach (who, client; readers)
            client.read(area, who);
    }
}

unittest // One alone for a minute: it runs from the first step, and nobody is told of a match. 60 steps a second by 3 are 20 snapshots.
{
    auto area = yard(standing("Erna", 0));
    Client one;
    area.enter(first);
    step(area, [first: &one], 3600);
    assert(area.now == 3600 && !area.isOver && !one.log.canFind("MatchState"));
    assert(one.area.map == 3 && one.area.sendRate == 20 && one.units.length == 1);
}

unittest // Bo leaves: whoever saw him is told once that he is gone, and whoever stands 150 yards away hears nothing
{
    auto area = yard(standing("Erna", 0), standing("Bo", 20), standing("Far", -130));
    Client one, far;
    const third = UnitId(3);
    foreach (who; [first, second, third])
        area.enter(who);
    step(area, [first: &one, third: &far], 10);
    assert(2 in one.units && 3 !in one.units && far.units.length == 1);
    area.remove(second);
    step(area, [first: &one, third: &far], 10);
    assert(one.removed == [RemoveUnit(10, 2, RemoveReason.gone)] && one.units.length == 1 && one.snapshot.movers.length == 0 && !far.removed.length);

    // what still comes for him meets nobody, and his place is not given for 1800 steps
    area.receive(first, SetTarget(2));
    area.receive(first, CastSpell(1, spell("ice_lance"), 2, 0));
    step(area, [first: &one, third: &far], 1);
    assert(one.answers[$ - 1].result == CastResult.noTarget);
    step(area, [first: &one, third: &far], 1788);           // 1799 since he left
    const fourth = area.join(standing("Early", 20));
    assert(fourth == UnitId(4));
    area.enter(fourth);
    step(area, [first: &one, third: &far], 1);
    const again = area.join(standing("Late", 25));
    assert(again == unitId(2, 1) && again.value == 65_538);
    area.enter(again);
    Client late;
    step(area, [first: &one, third: &far, again: &late], 3);
    assert(one.units.length == 3 && one.units[2].spawned.name == "Late" && one.units[4].spawned.name == "Early");
    assert(late.area.you == 2 && late.units.length == 3 && late.snapshot.movers.length == 2 && !one.units[2].auras.length);
}

unittest // Somebody who comes back to a yard is told everybody there again, also those who came in the meantime
{
    auto area = yard(standing("Erna", 0), standing("Bo", 20));
    Client one, other;
    area.enter(first);
    area.enter(second);
    step(area, [first: &one, second: &other], 5);
    area.leave(first);
    const third = area.join(standing("New", 10));
    area.enter(third);
    Client again, fresh;
    area.enter(first);                                      // before the newcomer's first step
    step(area, [first: &again, second: &other, third: &fresh], 5);
    assert(again.units.length == 3 && other.units.length == 3 && fresh.units.length == 3 && !other.removed.length);
}

unittest // In a match of two one leaves for good: the other has won in the next step, and nobody has died
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 100);
    assert(area.winner == 255);
    area.remove(second);
    area.advance();
    one.read(area, first);
    assert(area.isOver && area.winner == 0 && one.match.phase == MatchPhase.over && one.match.winner == 0 && one.match.deaths == [0, 0]);
    assert(one.removed.length == 1 && one.removed[0].why == RemoveReason.gone);
}

unittest // From the yard to a match and back to the same yard, on a good line and on a slow one that loses packets
{
    foreach (slow; [false, true])
    {
        auto house = House.open(GateRules.init, true);
        auto one = house.login(1, slow), other = house.login(2, slow);
        house.run(2, &one, &other);
        const home = one.area.matchId;
        assert(one.area.map == 3 && other.area.matchId == home && one.units.length == 2 && other.units.length == 2);
        assert(house.matches.count == 0 && !one.got(Opcode.matchState));

        // the second changes its mind, so there is no match yet
        one.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(false));
        house.run(0.5, &one);
        // both came in the same step, or the second had already gone on
        if (!slow)
            assert(house.matches.count == 0 && one.area.matchId == home);
        other.send(SeekMatch(true, 1, 1));
        house.run(2, &one, &other);
        assert(house.matches.count == 1 && one.area.matchId != home && one.area.matchId == other.area.matchId);
        assert(one.area.map == 1 && one.units.length == 2 && other.units.length == 2 && one.got(Opcode.matchState));

        // the first wins with Frostbolts against somebody who stands. 10 s after the end both go back
        uint request;
        for (uint seconds; seconds < 600 && (one.area.matchId != home || other.area.matchId != home); seconds++)
        {
            if (one.area.matchId != home)
                one.send(CastSpell(++request, spell("frostbolt"), cast(ushort)(3 - one.area.you), 0));
            other.send(Ping(request));
            house.run(1, &one, &other);
        }
        house.run(1, &one, &other);
        assert(house.matches.count == 0 && one.area.matchId == home && other.area.matchId == home);
        assert(one.units.length == 2 && other.units.length == 2 && one.places == 1 && other.places == 1);
        foreach (ref unit; one.units)
            assert(unit.health == unit.maxHealth && !unit.auras.length);
    }
}

unittest // Back in a match as another class: the seat stays what it was, and afterwards they are the new one in the yard too
{
    auto house = House.open(GateRules.init, true);
    auto one = house.login(1), other = house.login(2);
    house.run(0.5, &one, &other);
    const home = one.area.matchId;
    one.send(SeekMatch(true, 1, 1));
    other.send(SeekMatch(true, 1, 1));
    house.run(0.5, &one, &other);
    other.send(Goodbye(GoodbyeReason.leaving));
    house.run(0.5, &one);
    house.chosen[2] = mage;
    auto again = house.login(2);
    house.run(0.5, &one, &again);
    assert(again.area.matchId == one.area.matchId && again.units[again.area.you].definition == rogue.value);
    uint request;
    for (uint seconds; seconds < 600 && again.area.matchId != home; seconds++)
    {
        if (one.area.matchId != home)
            one.send(CastSpell(++request, spell("frostbolt"), cast(ushort)(3 - one.area.you), 0));
        again.send(Ping(request));
        house.run(1, &one, &again);
    }
    assert(again.area.matchId == home && again.units[again.area.you].definition == mage.value);
}

unittest // The connection is lost in the yard. After 59 s the same unit is there, after 61 s a new one in the same yard
{
    foreach (away; [59, 61])
    {
        auto house = House.open(GateRules.init, true);
        auto one = house.login(1), other = house.login(2);
        house.run(0.5, &one, &other);
        const home = one.area.matchId, you = one.area.you;
        one.send(Goodbye(GoodbyeReason.leaving));
        foreach (_; 0 .. away)
        {
            other.send(Ping(1));
            house.run(1, &other);
        }
        assert(other.units.length == (away < 60 ? 2 : 1));
        auto again = house.login(1);
        house.run(0.5, &again, &other);
        assert(again.area.matchId == home && (again.area.you == you) == (away < 60) && other.units.length == 2);
    }
}

unittest // An answer that is late for its place counts for nothing: whoever is on the way presses in vain
{
    auto house = House.open(GateRules.init, true);
    auto one = house.login(1), other = house.login(2);
    house.run(0.5, &one, &other);
    const home = one.area.matchId;
    one.hesitates = other.hesitates = true;
    one.send(SeekMatch(true, 1, 1));
    other.send(SeekMatch(true, 1, 1));
    house.run(0.2, &one, &other);
    one.send(AnswerQuestion(one.questions[0].number, true));
    other.send(AnswerQuestion(other.questions[0].number, true));
    house.run(0.2);                                         // they have not read that they are in a match
    one.send(AreaReady(home));
    one.send(CastSpell(1, spell("ice_barrier"), 0, 0));
    one.send(SeekMatch(true, 1, 1));
    house.run(0.2);
    one.read();
    assert(one.area.matchId != home && !one.got(Opcode.castAnswer) && !one.got(Opcode.goodbye));
    one.send(CastSpell(1, spell("ice_barrier"), 0, 0));
    house.run(0.2, &one);
    assert(one.got(Opcode.castAnswer) == 1);
}

unittest // 40 fit into a yard. The next one gets another, and a match of its own still finds people from both
{
    auto house = House.open(GateRules.init, true);
    Guest[] guests;
    foreach (ubyte account; 1 .. 42)
        guests ~= house.login(account);
    house.run(0.2);
    foreach (ref guest; guests)
        guest.read();
    assert(guests[0].area.matchId == guests[39].area.matchId && guests[40].area.matchId != guests[0].area.matchId);
    assert(guests[40].units.length == 1 && guests[0].units.length == 40);
    guests[0].send(SeekMatch(true, 1, 1));
    guests[40].send(SeekMatch(true, 1, 1));
    house.run(0.2, &guests[0], &guests[40]);
    guests[0].read();
    guests[40].read();
    assert(guests[0].area.matchId == guests[40].area.matchId && house.matches.count == 1);
}
