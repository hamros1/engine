/// What a kind of area says about its beginning and its end, with the real rows changed only in what the test is about.
module engine.server.test.kinds;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.defs : ClassId, ModeId;
import engine.game.mind : Mind;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.server.areamaker : AreaMaker, Character;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.computers : Opponent;
import engine.server.people : PersonPlan;
import engine.server.test.support;
import std.conv : text;
import std.algorithm : canFind, find;
import std.exception : assertThrown;

private final class Idle : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

private AreaMaker makerOf(AreaPlan plan)
{
    const Opponent[] opponents = [Opponent(rogue, (Random) => new Idle)];
    auto maker = new AreaMaker(new Rules(withoutLuck), 8, [plan], 1, opponents);
    maker.run = 1;
    return maker;
}

unittest // Exactly one arena for a mode and a size, once for practice and once for a rating. A second one could never be chosen
{
    auto rows = areaRows;
    const starts = [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), 0)];
    const one = AreaPlan(rows.areas[0], rows.kinds[0], flatGround, starts), two = AreaPlan(rows.areas[2], rows.kinds[0], flatGround, starts);
    auto kind = rows.kinds[0];
    kind.rated = true;
    kind.aloneMs = 0;
    const rated = AreaPlan(rows.areas[0], kind, flatGround, starts);
    auto maker = new AreaMaker(new Rules(withoutLuck), 8, [one, two, rated], 1);
    const mode = rows.areas[0].mode;
    assert(maker.arenaFor(mode, 2, false).area.perSide == 2 && maker.arenaFor(mode, 1, true).kind.rated && !maker.arenaFor(mode, 1, false).kind.rated);
    assert(!maker.arenaFor(mode, 2, true) && !maker.arenaFor(ModeId(mode.value + 1), 1, false) && !maker.arenaFor(mode, 3, false));
    assertThrown(new AreaMaker(new Rules(withoutLuck), 8, [one, two, one], 1));
}

unittest // Two against two with one or two people. A computer that heals is never first on its side, and nobody heals beside another healer
{
    auto rows = areaRows;
    const plan = AreaPlan(rows.areas.find!(row => row.perSide == 2)[0], rows.kinds[0], flatGround, [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), 0)]);
    const Opponent[] both = [Opponent(rogue, (Random) => new Idle), Opponent(mage, (Random) => new Idle, false, true)];
    size_t[ClassId] beside, last;
    foreach (seed; 0 .. 40)
        foreach (class_; [rogue, mage])
        {
            auto maker = new AreaMaker(new Rules(withoutLuck), 8, [plan], seed, both);
            maker.run = 1;
            UnitId[][] seats;
            const units = maker.open(maker.first(AreaEntry.queue), [[Character("Erna", class_, 80)], null], seats).area.state.units;
            assert(units.length == 4 && units[1].side == 1 && units[2].side == 0 && units[1].class_ == rogue);
            if (class_ == mage)
                assert(units[2].class_ == rogue);
            else
                beside[units[2].class_]++;
            last[units[3].class_]++;
        }
    assert(beside.length == 2 && last.length == 2);         // but beside a fighter one does come

    // when there is nobody else, somebody who heals comes all the same
    auto only = new AreaMaker(new Rules(withoutLuck), 8, [plan], 1, both[1 .. $]);
    only.run = 1;
    UnitId[][] seats;
    foreach (ref unit; only.open(only.first(AreaEntry.queue), [[Character("Erna", rogue, 80)], null], seats).area.state.units[1 .. $])
        assert(unit.class_ == mage);
}

unittest // One person comes into a place with two starts. From the queue the other seat is a computer's. Behind a gate and without a mode it is
         // empty, whoever lives there is there from the first step, nobody hears of a match, and nothing ends it.
{
    auto rows = areaRows;
    const Body[] starts = [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), 0)];
    auto matched = makerOf(AreaPlan(rows.areas[0], rows.kinds[0], flatGround, starts));
    UnitId[][] seats;
    const Character[][] sides = [[Character("Erna", mage, 80)], null];
    const area = matched.open(matched.first(AreaEntry.queue), sides, seats).area;
    assert(area.count == 2 && seats[0] == [UnitId(1)] && !seats[1].length, text(area.count, seats));

    auto kind = rows.kinds[0];
    // a creature never takes that seat
    const Opponent[] both = [Opponent(mage, (Random) => new Idle, true), Opponent(rogue, (Random) => new Idle)];
    foreach (seed; 0 .. 20)
        foreach (creatures; [1, 2])
        {
            auto arena = new AreaMaker(new Rules(withoutLuck), 8, [AreaPlan(rows.areas[0], rows.kinds[0], flatGround, starts)], seed, both[0 .. creatures]);
            arena.run = 1;
            const units = arena.open(arena.first(AreaEntry.queue), sides, seats).area.state.units;
            assert(units.length == creatures && units[$ - 1].class_ == (creatures == 2 ? rogue : mage));
        }

    kind.entry = AreaEntry.gate;
    auto row = rows.areas[0];
    row.mode = ModeId.init;
    PersonDef def = {id: PersonId(1), name: "Keeper", class_: mage, level: 80};
    auto maker = makerOf(AreaPlan(row, kind, flatGround, starts, [PersonPlan(def, [Body(Vec3(5, 0, 0), 0)])]));
    assert(!maker.first(AreaEntry.queue) && !maker.first(AreaEntry.login));
    auto errand = maker.open(maker.first(AreaEntry.gate), [Character("Erna", mage, 80)]).area;
    assert(errand.count == 1 && errand.state.units.length == 2);
    Client one;
    errand.enter(first);
    errand.advance();
    assert(!errand.now);                            // she has not loaded the place
    errand.ready(first, 1);
    // the step that sees her begins the countdown of 3 s, 180 steps with that one. The next is the first of the rules
    foreach (_; 0 .. 180)
        errand.advance();
    assert(!errand.now && !errand.acceptsCommands(first));
    foreach (_; 0 .. 600)
        errand.advance();
    one.read(errand, first);
    assert(errand.now == 600 && !errand.isOver && errand.acceptsCommands(first));
    assert(one.units.length == 2 && !one.log.canFind("MatchState"));
}

unittest // Without a countdown it begins when both are there, and after loadMs without the one who never came: 10 s, 600 steps
{
    auto rows = areaRows;
    rows.kinds[0].startMs = 0;
    const Body[] starts = [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), 0)];
    auto maker = makerOf(AreaPlan(rows.areas[0], rows.kinds[0], flatGround, starts));
    auto area = maker.open(maker.first(AreaEntry.queue), [Character("Erna", mage, 80), Character("Bo", rogue, 80)]).area;
    area.enter(first);
    foreach (_; 0 .. 599)
        area.advance();
    assert(!area.now);
    area.advance();
    assert(area.now == 1);
}

unittest // Only where one logs in it never ends
{
    auto rows = areaRows;
    auto kind = rows.kinds[1];
    kind.entry = AreaEntry.gate;
    assertThrown(makerOf(AreaPlan(rows.areas[1], kind, flatGround, [Body.init])));
    kind = rows.kinds[0];
    kind.entry = AreaEntry.login;
    assertThrown(makerOf(AreaPlan(rows.areas[0], kind, flatGround, [Body.init])));
}
