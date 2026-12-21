/// Spending, regeneration and power from health lost.
module engine.game.powers;

import engine.core.time : fromMs, ticksPerSecond;
import engine.game.defs;
import engine.game.events : PowerGained;
import engine.game.modifiers : modified;
import engine.game.rules : Rules, RulesException;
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

/// Keep the fraction of a part across hits, including when the victim changes.
/// Reduce before combining. With the current fixed health pools the product
/// of the denominators fits easily in a long.
private PowerPool credited(PowerPool pool, int lost, int health, ubyte rate, long cap) @safe
{
    import std.numeric : gcd;
    const earned = lost * powerUnit * rate;
    pool.parts += earned / health;
    const common = gcd(pool.divisor, health);
    const scale = health / common;
    if (pool.divisor > long.max / scale / 2)
        throw new RulesException("combined maximum health denominators exceed the power precision");
    pool.remainder = pool.remainder * scale + (earned % health) * (pool.divisor / common);
    pool.divisor *= scale;
    pool.parts += pool.remainder / pool.divisor;
    pool.remainder %= pool.divisor;
    if (pool.parts >= cap)
    {
        pool.parts = cap;
        pool.remainder = 0;
        pool.divisor = 1;
    }
    return pool;
}

void gainFromLoss(World world, ref Unit source, ref Unit victim, int lost) @safe
{
    if (source.side == victim.side)
        return;
    const health = cast(int) victim.stat(Stat.maxHealth);
    void award(ref Unit unit, const ref PowerGainDef row, ubyte rate)
    {
        auto pool = &unit.powers[row.power];
        const before = pool.whole;
        const cap = world.maximumOf(unit, row.power) * powerUnit;
        if (rate && pool.parts < cap)
        {
            *pool = credited(*pool, lost, health, rate, cap);
            if (pool.whole > before)
                world.emit(PowerGained(unit.id, row.power, pool.whole - before));
        }
    }
    if (source.alive)
        if (auto row = world.rules.secondary(source.class_))
            award(source, *row, row.dealt);
    if (auto row = world.rules.secondary(victim.class_))
        award(victim, *row, row.taken);
}

/// All four visible quarters use the same thresholds as the observer's stock.
enum stages = 4;
int stageOf(int points, int maximum) pure @safe
{
    return points * stages / maximum;
}

ubyte secondaryOf(const World world, const ref Unit unit, bool owner) @safe
{
    const row = world.rules.secondary(unit.class_);
    if (!row)
        return 0;
    const points = unit.powers[row.power].whole;
    const maximum = world.maximumOf(unit, row.power);
    return cast(ubyte)(owner ? points : stageOf(points, maximum) * maximum / stages);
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
    perSecond *= regenFactor(world.rules, unit, power);
    addParts(world, unit, power, cast(long)(perSecond * powerUnit / ticksPerSecond));
}

private double regenFactor(const Rules rules, const ref Unit unit, Power power) @safe
{
    double factor = 1;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.aura == AuraKind.modPowerRegenPercent && def.power == power)
                factor *= 1 + effect.amount / 100;
        }
    return factor;
}

private void addParts(World world, ref Unit unit, Power power, long parts) @safe
{
    unit.powers[power].parts = min(unit.powers[power].parts + parts, world.maximumOf(unit, power) * powerUnit);
}
