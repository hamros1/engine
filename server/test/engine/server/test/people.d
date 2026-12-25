/// Two guests in a yard with a person who stands 5 yards from the first and 10 from the second start.
module engine.server.test.people;

import engine.core.math : Vec3;
import engine.game.defs : MapId;
import engine.game.looks : LookId;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.talks : ConditionDef, ConditionId, ConditionTest, TalkDef, TalkFacts, TalkId, TalkRows;
import engine.game.talks : MissionId;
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
import std.conv : text;

private PersonPlan keeper(float x)
{
    PersonDef def = {id: PersonId(1), map: MapId(3), name: "Keeper", class_: mage, level: 80, listenMs: 2000, look: LookId(4)};
    return PersonPlan(def, [Body(Vec3(x, 0, 0), 0)], TalkRows([ConditionDef(ConditionId(1), ConditionTest.played, MissionId.init, 1, true)],
        [TalkDef(TalkId(7), PersonId(1), 1, [ConditionId(1)]), TalkDef(TalkId(8), PersonId(1), 2)]));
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
    assert(said(first) == [TalkPage(1, 3, 0, 7)] && !said(second).length);
    area.receive(first, Talk(3), TalkFacts(1));            // has played
    assert(said(first) == [TalkPage(1, 3, 0, 8)]);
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

unittest // They speak to whoever comes by, without being asked: the first remark at once, the other 20 s later, and no more for 5 minutes. To nobody who is farther away
{
    import engine.game.remarks : RemarkDef, RemarkWhen;

    PersonPlan person = keeper(3);
    person.talks.talks ~= [TalkDef(TalkId(9), PersonId(1)), TalkDef(TalkId(10), PersonId(1)), TalkDef(TalkId(11), PersonId(1))];
    person.remarks = [RemarkDef(1, PersonId(1), RemarkWhen.near, 6, TalkId(11), [ConditionId(1)]), RemarkDef(2, PersonId(1), RemarkWhen.near, 6, TalkId(9)),
        RemarkDef(3, PersonId(1), RemarkWhen.near, 6, TalkId(10)), RemarkDef(4, PersonId(1), RemarkWhen.near, 2, TalkId(8 + 1))];
    person.talks.conditions = [ConditionDef(ConditionId(1), ConditionTest.played, MissionId.init, 1)];   // only for whoever has played
    assert(!person.problem, person.problem);
    auto wrong = person;
    wrong.remarks = [RemarkDef(1, PersonId(1), RemarkWhen.near, 6, TalkId(7))];     // that is a greeting
    assert(wrong.problem);

    auto house = House.open(GateRules.init, true, [person]);
    auto one = house.login(1);
    void wait(int seconds)
    {
        foreach (_; 0 .. seconds)
        {
            one.send(Ping(1, 1));                   // whoever is silent for too long has left
            house.run(1, &one);
        }
    }
    wait(2);
    assert(one.acts.length == 1 && one.acts[0].talk == 9 && one.units[one.acts[0].unit].name == "Keeper", text(one.acts));
    wait(17);
    assert(one.acts.length == 1);
    wait(3);
    assert(one.acts.length == 2 && one.acts[1].talk == 10, text(one.acts));
    wait(100);
    assert(one.acts.length == 2 && !one.pages.length);
}

unittest // A title is greeted. For one in gold a walker stands and turns: from a stop at 0, 0 towards 0, 4 is a quarter turn. For a plain one they walk on
{
    import engine.game.remarks : RemarkDef, RemarkWhen;
    import engine.game.talks : TitleWorn;
    import std.math : isClose, PI_2;

    const rows = areaRows;
    foreach (title; [TitleWorn.none, TitleWorn.plain, TitleWorn.gold])
    {
        auto area = new Area(rows.kinds[1], new Rules(withoutLuck), flatGround, rows.areas[1].mode, 5, 8, [Seat("Erna", mage, 80, 0, Body(Vec3(0, 4, 0), 0))], 1);
        PersonPlan person = keeper(0);
        person.stops = [Body(Vec3(0, 0, 0), 0), Body(Vec3(30, 0, 0), 0)];
        person.talks.talks ~= TalkDef(TalkId(9), PersonId(1));
        person.talks.conditions = [ConditionDef(ConditionId(1), ConditionTest.titleWorn, MissionId.init, 1), ConditionDef(ConditionId(2), ConditionTest.titleWorn, MissionId.init, 2)];
        person.remarks = [RemarkDef(1, PersonId(1), RemarkWhen.near, 6, TalkId(9), [ConditionId(2)], true), RemarkDef(2, PersonId(1), RemarkWhen.near, 6, TalkId(9), [ConditionId(1)])];
        area.add(&person);
        area.advance();
        const facts = TalkFacts(0, null, null, 1, title);
        assert((area.remark(UnitId(1), facts, talk => true) == TalkId(9)) == (title != TitleWorn.none));
        foreach (_; 0 .. 60)                        // they listen for 2 s
            area.advance();
        const body_ = area.state.unit(UnitId(2)).body_;
        const isTurned = isClose(body_.facing, PI_2, 0.05, 0.05);
        assert(isTurned == (title == TitleWorn.gold), text(title, body_));
    }
}
