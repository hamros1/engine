/// What one player may know of a unit's health and power.
module engine.server.vitals;

import engine.core.time : Tick;
import engine.game.powers : nextPoint, pointPower, secondaryOf;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.server.player : Told;
import engine.server.translate;

Told vitalsOf(const World world, UnitId who, const ref Unit unit) @safe
{
    const power = world.rules.class_(unit.class_).power;
    return Told(true, fitting!uint(unit.health), fitting!ushort(unit.powers[power].whole),
        unit.id == who ? unit.comboPoints : 0, secondaryOf(world, unit, unit.id == who), world.now,
        unit.id == who ? nextPoint(world, unit, pointPower(world.rules, unit.class_)) : Tick.init);
}
