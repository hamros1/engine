/// Units of an area that a mind plays.
module engine.server.test.computers;

import engine.core.math : Vec3;
import engine.game.mind : Mind;
import engine.game.partner : Aim;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol : CastSpell;
import engine.server.area : Area, Seat;
import engine.server.test.support;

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
