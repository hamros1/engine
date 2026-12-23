/// Two guests in a yard with a person who stands 5 yards from the first and 10 from the second start.
module engine.server.test.people;

import engine.core.math : Vec3;
import engine.game.defs : MapId;
import engine.game.people : PersonDef, PersonId, TalkDef, TalkId, TalkWhen;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId;
import engine.net : Packet;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaPlan;
import engine.server.gate : GateRules;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : canFind;

private PersonPlan keeper(float x)
{
    PersonDef def = {id: PersonId(1), map: MapId(3), name: "Keeper", class_: mage, level: 80, listenMs: 2000};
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
    assert(one.units.length == 3 && one.units[3].spawned.kind == UnitKind.creature && one.units[3].spawned.name == "Keeper");
    assert(one.units[1].spawned.kind == UnitKind.player && one.units[2].spawned.kind == UnitKind.player);

    TalkPage[] said(UnitId who)
    {
        TalkPage[] pages;
        foreach (message; area.take(who))
            if (message.op == Opcode.talkPage)
                pages ~= decode!TalkPage(message.body_);
        return pages;
    }
    area.receive(first, Talk(3), 0);            // 5 yards
    assert(said(first) == [TalkPage(1, 3, 7)] && !said(second).length);
    area.receive(first, Talk(3), 1);            // has played
    assert(said(first) == [TalkPage(1, 3, 8)]);
    area.receive(second, Talk(3), 0);           // 5.6 yards
    area.receive(first, Talk(2), 0);            // a player
    area.receive(first, Talk(1), 0);            // themselves
    area.receive(first, Talk(99), 0);           // nobody
    area.receive(first, Talk(0), 0);
    assert(!said(first).length && !said(second).length);
}

unittest // A plan with people in a place that ends is refused
{
    auto rows = areaRows;
    const plan = AreaPlan(rows.areas[0], rows.kinds[0], flatGround, [Body.init], [keeper(0)]);
    assert(plan.problem.canFind("people"));
    assert(!AreaPlan(rows.areas[1], rows.kinds[1], flatGround, [Body.init], [keeper(0)]).problem);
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

        one.send(SeekMatch(true));
        other.send(SeekMatch(true));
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
