/// Two guests in a yard with a person who stands 5 yards from the first and 10 from the second start.
module engine.server.test.people;

import engine.core.math : Vec3;
import engine.game.defs : MapId;
import engine.game.looks : LookId;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.talks : TalkDef, TalkFacts, TalkId, TalkWhen;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.net : Packet;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.gate : GateRules;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;

private PersonPlan keeper(float x)
{
    PersonDef def = {id: PersonId(1), map: MapId(3), name: "Keeper", class_: mage, level: 80, listenMs: 2000, look: LookId(4)};
    return PersonPlan(def, [Body(Vec3(x, 0, 0), 0)], [TalkDef(TalkId(7), PersonId(1), 1, TalkWhen.newcomer), TalkDef(TalkId(8), PersonId(1), 2)]);
}

unittest // They are no player: another kind of unit, nobody counts them, and they answer only within 5.5 yards
{
    const rows = areaRows;
    auto area = new Area(rows.kinds[1], new Rules(withoutLuck), flatGround, rows.areas[1].mode, 5, 8,
        [Seat("Erna", mage, 80, 0, Body(Vec3(0, 0, 0), 0)), Seat("Bo", rogue, 80, 0, Body(Vec3(10.6, 0, 0), 0))], 1);
    const plan = keeper(5);
    area.add(&plan);
    assert(area.count == 2);
    Client one, other;
    area.enter(first);
    area.enter(second);
    void step()
    {
        area.advance();
        one.read(area, first);
        other.read(area, second);
    }
    step();
    assert(one.units.length == 3 && one.units[3].spawned.kind == UnitKind.creature && one.units[3].spawned.name == "Keeper" && one.units[3].looks == [4]);
    assert(one.units[1].spawned.kind == UnitKind.player && one.units[2].spawned.kind == UnitKind.player && !one.units[1].looks.length);

    TalkPage[] said(UnitId who)
    {
        TalkPage[] pages;
        foreach (message; area.take(who))
            if (message.op == Opcode.talkPage)
                pages ~= decode!TalkPage(message.body_);
        return pages;
    }
    area.receive(first, Talk(3), TalkFacts(0));            // 5 yards
    assert(said(first) == [TalkPage(1, 3, 7)] && !said(second).length);
    area.receive(first, Talk(3), TalkFacts(1));            // has played
    assert(said(first) == [TalkPage(1, 3, 8)]);
    area.receive(second, Talk(3), TalkFacts(0));           // 5.6 yards
    area.receive(first, Talk(2), TalkFacts(0));            // a player
    area.receive(first, Talk(1), TalkFacts(0));            // themselves
    area.receive(first, Talk(99), TalkFacts(0));           // nobody
    area.receive(first, Talk(0), TalkFacts(0));
    assert(!said(first).length && !said(second).length);
}

unittest // People may be in a place that ends, and on any side. Nobody waits for them to come, and here the match is won when the one of side 1 falls
{
    auto rows = areaRows;
    rows.kinds[0].startMs = 0;
    rows.kinds[0].entry = AreaEntry.gate;       // where sides are matched nobody lives
    PersonPlan person = keeper(5);
    person.side = 1;
    foreach (i; 0 .. 2)
        assert(!AreaPlan(rows.areas[i], rows.kinds[i], flatGround, [Body.init], [person]).problem);
    auto area = new Area(rows.kinds[0], new Rules(withoutLuck), flatGround, rows.areas[0].mode, 5, 8, [Seat("Erna", mage, 80, 0, Body(Vec3(0, 0, 0), 0))], 1);
    area.add(&person);
    Client one;
    area.enter(first);
    area.advance();
    one.read(area, first);
    assert(area.now == 1 && !area.isOver && area.state.unit(second).side == 1 && one.units[2].spawned.kind == UnitKind.creature);
    (cast(World) area.state).unit(second).health = 1;
    area.receive(first, CastSpell(1, spell("fire_blast"), 2, 0));
    foreach (_; 0 .. 60)
        area.advance();
    one.read(area, first);
    assert(area.isOver && one.match.phase == MatchPhase.over && one.match.winner == 0 && one.match.deaths == [0, 1]);
}

unittest // Over the gate, also on a slow line that loses packets: another answer after a match than before it
{
    foreach (slow; [false, true])
    {
        auto house = House.open(GateRules.init, true, [keeper(3)]);
        auto one = house.login(1, slow), other = house.login(2, slow);
        house.run(2, &one, &other);
        ushort person;
        foreach (id, ref unit; one.units)
            if (unit.kind == UnitKind.creature)
                person = id;
        assert(person && one.units.length == 3 && other.units.length == 3);
        const home = one.area.matchId;
        one.send(Talk(person));
        house.run(2, &one, &other);
        assert(one.pages.length == 1 && one.pages[0].unit == person && one.pages[0].talk == 7 && !other.pages.length);

        one.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(true, 1, 1));
        house.run(2, &one, &other);
        assert(one.area.matchId != home && one.units.length == 2);
        one.send(Talk(person));                 // there is nobody of that number, or a player
        other.send(Goodbye(GoodbyeReason.leaving));
        uint request;
        for (uint seconds; seconds < 600 && one.area.matchId != home; seconds++)
        {
            one.send(CastSpell(++request, spell("frostbolt"), cast(ushort)(3 - one.area.you), 0));
            house.run(1, &one);
        }
        house.run(1, &one);
        assert(one.area.matchId == home && one.pages.length == 1);
        one.send(Talk(person));
        house.run(2, &one);
        assert(one.pages.length == 2 && one.pages[1].talk == 8);
    }
}

unittest // Somebody stands where no way leads back to the stop: three ways of 5 s and twice their time are tried, and then they are put there.
{
    const rows = areaRows;
    auto area = new Area(rows.kinds[1], new Rules(withoutLuck), flatGround, rows.areas[1].mode, 5, 8, [Seat("Erna", mage, 80, 0, Body(Vec3(0, 0, 0), 0))], 1);
    const plan = keeper(5);
    area.add(&plan);
    auto world = cast(World) area.state;
    foreach (i; 0 .. 60 * 60)
    {
        // held at 10 yards: a way of 5 at 2.5 yards a second is given up after 9 s
        if (i < 26 * 60)
            world.unit(UnitId(2)).body_.position = Vec3(10, 0, 0);
        area.advance();
        assert(i > 26 * 60 || world.unit(UnitId(2)).body_.position.x > 9.9f);
    }
    assert(world.unit(UnitId(2)).body_.position == Vec3(5, 0, 0));
}

unittest // Whoever logs in again in the ten seconds after a match has played it
{
    auto house = House.open(GateRules.init, true, [keeper(3)]);
    auto one = house.login(1), other = house.login(2);
    house.run(1, &one, &other);
    one.send(SeekMatch(true, 1, 1));
    other.send(SeekMatch(true, 1, 1));
    house.run(1, &one, &other);
    other.send(Goodbye(GoodbyeReason.leaving));
    uint request;
    for (uint seconds; seconds < 600 && one.match.phase != MatchPhase.over; seconds++)
    {
        one.send(CastSpell(++request, spell("frostbolt"), cast(ushort)(3 - one.area.you), 0));
        house.run(1, &one);
    }
    auto again = house.login(1);
    house.run(1, &again);
    ushort person;
    foreach (id, ref unit; again.units)
        if (unit.kind == UnitKind.creature)
            person = id;
    assert(person);
    again.send(Talk(person));
    house.run(1, &again);
    assert(again.pages.length == 1 && again.pages[0].talk == 8);
}
