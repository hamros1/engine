/// Mana and energy: spending and coming back.
module engine.game.powers;

import engine.core.time : fromMs, ticksPerSecond;
import engine.game.defs;
import engine.game.events : PowerGained;
import engine.game.modifiers : modified;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max, min;
import std.math : sqrt;

int costOf(const World world, const ref Unit unit, const ref SpellDef spell) @safe
{
    const share = world.rules.classStat(unit.class_, unit.level, Stat.maxMana) * spell.costPercent / 100;
    return cast(int) max(0, modified(world.rules, unit, spell, SpellProperty.cost, spell.cost + cast(int) share));
}

void spend(World world, ref Unit unit, Power power, int amount) @safe
{
    if (amount == 0)
        return;
    unit.powers[power].parts -= amount * powerUnit;
    unit.powers[power].spentAt = world.now;
}

void gain(World world, ref Unit unit, Power power, int amount) @safe
{
    const before = unit.powers[power].whole;
    addParts(world, unit, power, amount * powerUnit);
    world.emit(PowerGained(unit.id, power, unit.powers[power].whole - before));
}

void regenerate(World world, ref Unit unit) @safe
{
    if (!unit.alive)
        return;
    const power = world.rules.class_(unit.class_).power;
    const def = world.rules.powers[power];
    double perSecond = def.perSecond;
    if (unit.powers[power].spentAt + fromMs(def.pauseAfterSpendMs) <= world.now)
        perSecond += def.spiritFactor * unit.stat(Stat.spirit) * sqrt(unit.stat(Stat.intellect));
    addParts(world, unit, power, cast(long)(perSecond * powerUnit / ticksPerSecond));
}

private void addParts(World world, ref Unit unit, Power power, long parts) @safe
{
    unit.powers[power].parts = min(unit.powers[power].parts + parts, world.maximumOf(unit, power) * powerUnit);
}
