/// Units of an area that a mind plays.
module engine.server.test.computers;

import engine.core.math : Vec3;
import engine.game.mind : Mind;
import engine.game.defs : ClassId, MatchEnd;
import engine.game.mission;
import engine.game.partner : Aim;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.talks;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol : CastSpell;
import engine.server.area : Area, Seat;
import engine.server.honourrows : HonourRows;
import engine.server.test.support;
import std.algorithm : count;

private enum third = UnitId(3);

/// Only remembers against whom it was asked to fight.
private final class Watcher : Mind
{
    UnitId enemy;

    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId enemy, bool fights)
    {
        assert(fights);
        this.enemy = enemy;
        return null;
    }
}

unittest // On sides 0, 1 and 2, at 0, 10 and -8 yards. The nearest is 8 yards away, and the ward 10. The third is kept when somebody comes to 4, and not at 3.9
{
    auto kind = areaRows.kinds[0];
    kind.startMs = 0;
    Seat[] seats;
    foreach (i, x; [0, 10, -8])
        seats ~= Seat("Computer", mage, 80, cast(ubyte) i, Body(Vec3(x, 0, 0), 0));
    foreach (aim; [Aim.nearest, Aim.ward])
    {
        auto area = new Area(kind, new Rules(withoutLuck), flatGround, areaRows.areas[0].mode, 5, 8, seats, 1);
        auto mind = new Watcher;
        area.seat(first, mind, aim, second);
        area.seat(second, new Watcher);
        area.seat(third, new Watcher);
        area.advance();
        assert(mind.enemy == (aim == Aim.ward ? second : third));
        auto world = cast(World) area.state;
        world.unit(second).body_.position = Vec3(4, 0, 0);          // exactly half of 8 yards
        area.advance();
        assert(mind.enemy == (aim == Aim.ward ? second : third));
        world.unit(second).body_.position = Vec3(3.9f, 0, 0);
        area.advance();
        assert(mind.enemy == second);
        world.unit(third).body_.position = Vec3(-1, 0, 0);
        area.advance();
        assert(mind.enemy == (aim == Aim.ward ? second : third));
    }
}

unittest // Whom it goes for is told to whoever sees both: at 0, and the prey at 25 with the computer beside it. When the prey hides it is nobody for them, though the computer still sees it
{
    auto kind = areaRows.kinds[0];
    kind.startMs = 0;
    const seats = [Seat("Erna", mage, 80, 0, Body(Vec3(0, 0, 0), 0)), Seat("Bo", rogue, 80, 2, Body(Vec3(25, 0, 0), 0)), Seat("Computer", mage, 80, 1, Body(Vec3(26, 0, 0), 0))];
    auto area = new Area(kind, new Rules(withoutLuck), flatGround, areaRows.areas[0].mode, 5, 8, seats, 1);
    area.seat(third, new Watcher);
    Client one, prey;
    area.enter(first);
    area.enter(second);
    void run()
    {
        foreach (_; 0 .. 100)
        {
            area.advance();
            area.tellAims();
            one.read(area, first);
            prey.read(area, second);
        }
    }
    run;
    assert(one.units[3].after == 2 && prey.units[3].after == 2);
    area.receive(second, CastSpell(1, spell("stealth"), 2, area.now));
    run;
    assert(2 !in one.units && one.units[3].after == 0 && prey.units[3].after == 2);
}

unittest // The carrier calls that somebody runs for her when he runs, and not when he comes: he waits 60 yards from her until a player is within 15 of him or of her
{
    enum errand = MissionId(1), carrier = PersonId(1), robber = PersonId(2);
    auto plan = new MissionPlan;
    plan.def = MissionDef(errand, 3);
    plan.stages = [MissionStageDef(StageId(1), errand, 1, Rank.C, TalkId(1))];
    plan.goals = [MissionGoalDef(GoalId(1), errand, StageId(1), GoalKind.defeat), MissionGoalDef(GoalId(2), errand, StageId.init, GoalKind.protect, carrier)];
    plan.units = [MissionUnitDef(1, errand, StageId(1), carrier, 0, "cart", Task.escort), MissionUnitDef(2, errand, StageId(1), robber, 1, "rocks", Task.fight, Aim.ward)];
    PersonDef pulls = {id: carrier, name: "Carrier", class_: mage, level: 80}, robs = {id: robber, name: "Robber", class_: rogue, level: 80};
    plan.people = [pulls, robs];
    plan.talks = [TalkDef(TalkId(1), carrier)];
    plan.places = ["cart": Body(Vec3(20, 0, 0), 0), "rocks": Body(Vec3(80, 0, 0), 0)];
    assert(!plan.problem, plan.problem);

    auto kind = areaRows.kinds[0];
    kind.startMs = 0;
    auto tables = withoutLuck;
    tables.matchModes[0].ends = MatchEnd.goals;
    static immutable HonourRows honours;
    auto area = new Area(kind, new Rules(tables), flatGround, areaRows.areas[0].mode, 5, 8, [Seat("Erna", mage, 80, 0, Body())], 1);
    area.begin(*plan, (ClassId) => null, 1, &honours);
    Client one;
    area.enter(first);
    size_t calls(int steps)
    {
        foreach (_; 0 .. steps)
        {
            area.advance();
            one.read(area, first);
        }
        return one.log.count("PersonActs");
    }
    assert(calls(300) == 0);
    (cast(World) area.state).unit(first).body_.position = Vec3(6, 0, 0);
    assert(calls(2) == 1 && calls(60) == 1);
}
