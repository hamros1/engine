/// Spending, regeneration and power from health lost or shielded.
module engine.game.powers;

import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.defs;
import engine.game.events : PowerGained;
import engine.game.habits : robs;
import engine.game.modifiers : modified;
import engine.game.rules : Rules;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max, min;
import std.math : sqrt;

int costOf(const World world, const ref Unit unit, const ref SpellDef spell) @safe
{
    const share = spell.costPercent ? world.rules.classStat(unit.class_, unit.level, Stat.maxMana) * spell.costPercent / 100 : 0;
    const cost = cast(int) max(0, modified(world.rules, unit, spell, SpellProperty.cost, spell.cost + cast(int) share));
    return spell.flags.has(SpellFlag.usesAllPower) ? max(cost, unit.powers[spell.power].whole) : cost;
}

void spend(World world, ref Unit unit, Power power, int amount) @safe
{
    if (amount == 0)
        return;
    unit.powers[power].parts -= amount * powerUnit;
    unit.powers[power].spentAt = world.now;
    if (!unit.powers[power].whole)
        unit.powers[power].deeds = unit.powers[power].wounds = 0;
}

void gain(World world, ref Unit unit, Power power, int amount) @safe
{
    if (still(world, unit, power))
        return;
    if (amount > 0)
        unit.powers[power].gainedAt = world.now;
    const before = unit.powers[power].whole, parts = unit.powers[power].parts;
    addParts(world, unit, power, cast(long)(amount * powerUnit * flow(world.rules, unit, power, Flows.gained)));
    unit.powers[power].deeds += unit.powers[power].parts - parts;
    world.emit(PowerGained(unit.id, power, unit.powers[power].whole - before));
}

/// Keep the fraction of a part across hits, including when the victim changes.
/// The fraction is exact as long as its denominator fits. When too many different
/// health pools have met, what is left of it is dropped, which is always less than
/// one part. So nobody ever loses more than one part with a blow, and no fight stops.
private PowerPool credited(PowerPool pool, long points, int health, long cap) @safe
{
    import std.numeric : gcd;
    const earned = points * powerUnit;
    pool.parts += earned / health;
    if (pool.divisor > long.max / (health / gcd(pool.divisor, health)) / 2)
    {
        pool.remainder = 0;
        pool.divisor = 1;
    }
    const common = gcd(pool.divisor, health);
    const scale = health / common;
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

void gainFromLoss(World world, ref Unit source, ref Unit victim, int lost, int absorbed = 0, SpellId by = SpellId.init) @safe
{
    if (source.side == victim.side)
        return;
    const health = cast(int) victim.stat(Stat.maxHealth);
    if (source.alive)
        if (auto row = world.rules.secondary(source.class_))
            if (!by || !robs(world, source, world.rules.spell(by), row.power))
                award(world, source, row.power, cast(long) lost * row.dealt, health);
    if (auto row = world.rules.secondary(victim.class_))
        award(world, victim, row.power, cast(long) lost * row.taken + cast(long) absorbed * row.absorbed, health);
    import engine.game.auras : strongest;
    if (const fed = cast(long) strongest(world, victim, AuraKind.woundsFeed))
    {
        const power = world.rules.class_(victim.class_).power, parts = victim.powers[power].parts;
        award(world, victim, power, lost * fed, health);
        victim.powers[power].wounds += victim.powers[power].parts - parts;
    }
}

void gainFromHealing(World world, ref Unit source, const ref Unit patient, int healed, SpellId by = SpellId.init) @safe
{
    if (source.alive && source.side == patient.side)
        if (auto row = world.rules.secondary(source.class_))
            if (!by || !robs(world, source, world.rules.spell(by), row.power))
                award(world, source, row.power, cast(long) healed * row.healed, cast(int) patient.stat(Stat.maxHealth));
}

private void award(World world, ref Unit unit, Power power, long points, int health) @safe
{
    auto pool = &unit.powers[power];
    const before = pool.whole;
    const cap = world.maximumOf(unit, power) * powerUnit;
    import engine.game.burning : isBurning;
    if (!points || pool.parts >= cap || isBurning(world, unit, power))
        return;
    *pool = credited(*pool, cast(long)(points * flow(world.rules, unit, power, Flows.gained)), health, cap);
    if (pool.whole > before)
        world.emit(PowerGained(unit.id, power, pool.whole - before));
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
    // Single points float or grow on the unit for everybody to count.
    return cast(ubyte)(owner || world.rules.powers[row.power].pointMs ? points : stageOf(points, maximum) * maximum / stages);
}

void regenerate(World world, ref Unit unit) @safe
{
    if (!unit.alive)
        return;
    regenerate(world, unit, world.rules.class_(unit.class_).power);
    if (auto row = world.rules.secondary(unit.class_))
        regenerate(world, unit, row.power);
}

private void regenerate(World world, ref Unit unit, Power power) @safe
{
    const def = world.rules.powers[power];
    if (still(world, unit, power))
        return;
    if (def.pointMs)
    {
        addParts(world, unit, power, partsIn(world, unit, power, 1000.0 / ticksPerSecond));
        return;
    }
    double perSecond = def.perSecond;
    if (unit.powers[power].spentAt + fromMs(def.pauseAfterSpendMs) <= world.now)
        perSecond += def.spiritFactor * unit.stat(Stat.spirit) * sqrt(unit.stat(Stat.intellect));
    perSecond *= regenFactor(world.rules, unit, power) * flow(world.rules, unit, power, Flows.cooling);
    if (perSecond >= 0 || unit.powers[power].gainedAt + fromMs(keptFor(world, unit, power)) <= world.now)
        addParts(world, unit, power, cast(long)(perSecond * powerUnit / ticksPerSecond));
}

/// How long this power waits after a gain before it falls, in ms.
private uint keptFor(const World world, const ref Unit unit, Power power) @safe
{
    double best = 0;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.keepsPower && def.power == power)
                best = max(best, effect.amount);
        }
    return cast(uint) best;
}

/// What comes back in this time. The small part makes up for a fraction like a third.
private long partsIn(const World world, const ref Unit unit, Power power, double ms) @safe
{
    return cast(long)(ms * powerUnit / world.rules.powers[power].pointMs * regenFactor(world.rules, unit, power) + 1e-6);
}

/// The next point comes this much sooner. At the maximum nothing is on its way.
void hasten(World world, ref Unit unit, Power power, double ms) @safe
{
    const before = unit.powers[power].whole;
    addParts(world, unit, power, partsIn(world, unit, power, ms));
    if (unit.powers[power].whole > before)
        world.emit(PowerGained(unit.id, power, unit.powers[power].whole - before));
}

/// When the next point is there, or 0 at the maximum and for a power that does not come in points.
Tick nextPoint(const World world, const ref Unit unit, Power power) @safe
{
    const parts = unit.powers[power].parts;
    if (!world.rules.powers[power].pointMs || !unit.alive || parts >= world.maximumOf(unit, power) * powerUnit)
        return Tick.init;
    const each = partsIn(world, unit, power, 1000.0 / ticksPerSecond);
    const left = powerUnit - parts % powerUnit;
    return world.now + Ticks((left + each - 1) / each);
}

/// The power of this class that comes in points, or else its own. No class has two of the first kind.
Power pointPower(const Rules rules, ClassId class_) @safe
{
    const row = rules.secondary(class_);
    return row && rules.powers[row.power].pointMs ? row.power : rules.class_(class_).power;
}

/// The same from the other side: how full the pool is when the next point comes at that time.
void tellPoints(const World world, ref Unit unit, Power power, int whole, Tick next) @safe
{
    unit.powers[power].parts = whole * powerUnit;
    if (next > world.now && world.rules.powers[power].pointMs)
        unit.powers[power].parts += max(0, powerUnit - partsIn(world, unit, power, 1000.0 / ticksPerSecond) * (next - world.now).count);
}

/// The stat powerBonus, for a power whose rows say that it counts there.
private double flow(const Rules rules, const ref Unit unit, Power power, Flows way) @safe
{
    return rules.powers[power].flows == way ? max(0.0, 1 + unit.stat(Stat.powerBonus) / 100) : 1;
}

private double regenFactor(const Rules rules, const ref Unit unit, Power power) @safe
{
    double factor = 1;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.aura == AuraKind.modPowerRegenPercent && def.power == power && (!def.affects.length || isCostOf(rules, unit.class_, def.affects, power)))
                factor *= 1 + effect.amount / 100;
        }
    return factor;
}

/// Ours: does a button of this class with one of these tags cost that power? Then what makes the button slower makes the power slower too.
private bool isCostOf(const Rules rules, ClassId class_, const TagId[] affects, Power power) @safe
{
    import engine.game.buttons : isAny;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == class_)
        {
            const spell = rules.spell(row.spell);
            if (spell.cost && spell.power == power && isAny(rules, class_, spell, affects))
                return true;
        }
    return false;
}

/// Does something hold this power where it is?
private bool still(const World world, const ref Unit unit, Power power) @safe
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.stillPower && def.power == power)
                return true;
        }
    return false;
}

private void addParts(World world, ref Unit unit, Power power, long parts) @safe
{
    unit.powers[power].parts = max(0L, min(unit.powers[power].parts + parts, world.maximumOf(unit, power) * powerUnit));
}
