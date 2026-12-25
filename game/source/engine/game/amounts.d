/// The same arithmetic at launch and at either end of the range. Only a launch rolls.
module engine.game.amounts;

import engine.core.flags : Flags;
import engine.core.random : Random;
import engine.game.auras : durationMs;
import engine.game.defs;
import engine.game.modifiers : damageDoneFactor, healingDoneFactor, modified, modifiedRow;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : max;
import std.math : floor;

@safe:

uint cooldownMs(const Rules rules, const ref Unit caster, const ref SpellDef spell)
{
    import engine.game.habits : restMs;
    return max(cast(uint) max(0, modified(rules, caster, spell, SpellProperty.cooldown, spell.cooldownMs)), restMs(rules, caster, spell));
}

struct AmountRange
{
    double low, high;
}

private alias Roll = double delegate(double, double) @safe;

AmountRange amountRange(const Rules rules, const ref Unit caster, const ref SpellDef spell,
    const ref SpellEffectDef effect, ubyte points, Flags!TargetState state, bool bonus = false)
{
    return AmountRange(
        amountOf(rules, caster, spell, effect, points, state, (lo, hi) => lo, bonus),
        amountOf(rules, caster, spell, effect, points, state, (lo, hi) => hi, bonus));
}

AmountRange weaponRange(const Rules rules, const ref Unit unit, Hand hand, bool normalized)
{
    return AmountRange(
        weaponDamage(rules, unit, hand, normalized, (lo, hi) => lo),
        weaponDamage(rules, unit, hand, normalized, (lo, hi) => hi));
}

double amountOf(World world, const ref Unit caster, const ref SpellDef spell, const ref SpellEffectDef effect,
    ubyte points, Flags!TargetState state)
{
    const amount = amountOf(world.rules, caster, spell, effect, points, state, (lo, hi) => between(world.random, lo, hi), false);
    const direct = effect.kind == EffectKind.schoolDamage || effect.kind == EffectKind.weaponDamage || effect.kind == EffectKind.heal;
    return direct ? spread(world, amount) : amount;
}

/// Each hit is a little different from the one before.
private double spread(World world, double amount)
{
    const share = world.rules.combat.hitSpread / 100;
    return share ? between(world.random, amount * (1 - share), amount * (1 + share)) : amount;
}

double weaponDamage(World world, const ref Unit unit, Hand hand, bool normalized)
{
    return spread(world, weaponDamage(world.rules, unit, hand, normalized, (lo, hi) => between(world.random, lo, hi)));
}

uint periods(const ref SpellDef spell, const ref SpellEffectDef effect, ubyte points)
{
    return effect.periodMs ? durationMs(spell, points) / effect.periodMs : 1;
}

/// The amount with everything that the caster adds. What the target takes off comes later.
private double amountOf(const Rules rules, const ref Unit caster, const ref SpellDef spell, const ref SpellEffectDef effect,
    ubyte points, Flags!TargetState state, scope Roll roll, bool bonus)
{
    const levels = max(0, (spell.maxLevel && caster.level > spell.maxLevel ? spell.maxLevel : caster.level) - spell.baseLevel);
    const attackPower = caster.stat(Stat.attackPower);
    const spread = effect.spreadsAttackPower ? periods(spell, effect, points) : 1;
    const fixed = floor(effect.perLevel * levels) + effect.perComboPoint * points
        + effect.perPowerPoint * (caster.counted >= 0 ? caster.counted : caster.powers[spell.power].whole)
        + effect.heldMost * caster.held
        + spellPowerShare(rules, caster, spell, effect) * caster.stat(Stat.spellPower)
        + effect.attackPowerShare * attackPower;
    double amount = fixed + roll(
        effect.min + attackPower * points * effect.attackPowerPerComboMin / spread,
        effect.max + attackPower * points * effect.attackPowerPerComboMax / spread);
    amount = modifiedRow(rules, caster, spell, effect, amount);

    const periodic = effect.aura == AuraKind.periodicDamage;
    if (effect.kind == EffectKind.weaponDamage)
    {
        if (bonus)
            return amount;
        amount += weaponDamage(rules, caster, Hand.main, true, roll);
    }
    else if (effect.kind == EffectKind.heal || effect.aura == AuraKind.periodicHeal || effect.aura == AuraKind.healWhenHit)
        return modified(rules, caster, spell, effect.aura == AuraKind.periodicHeal ? SpellProperty.periodicDamage : SpellProperty.damage,
            modified(rules, caster, spell, SpellProperty.healing, amount * healingDoneFactor(rules, caster) * litFactor(rules, caster, spell)), state);
    else if (effect.aura == AuraKind.absorb)
        return modified(rules, caster, spell, SpellProperty.damage, amount * litFactor(rules, caster, spell), state);
    else if (effect.kind != EffectKind.schoolDamage && !periodic)
        return effect.aura == AuraKind.speedDown ? modified(rules, caster, spell, SpellProperty.slow, amount) : amount;
    amount *= damageDoneFactor(rules, caster, spell.schools) * litFactor(rules, caster, spell);
    return modified(rules, caster, spell, periodic ? SpellProperty.periodicDamage : SpellProperty.damage, amount, state);
}

/// A button that was lit up does more for whoever has sworn so, with all that it sets off where it lands and what its place does.
private double litFactor(const Rules rules, const ref Unit caster, const ref SpellDef spell)
{
    import engine.game.forms : isLit;
    import engine.game.modifiers : percentFactor;
    const factor = percentFactor(rules, caster, AuraKind.modLitPercent);
    return factor != 1 && (caster.lit || isLit(rules, caster, spell.id)) ? factor : 1;
}

/// Whether there is anything about this spell that more could be done of. One that only blinds has nothing.
bool hasAmount(const Rules rules, SpellId id)
{
    import std.algorithm : any;
    return id && (rules.effectsOf(id).any!((ref row) => row.kind == EffectKind.schoolDamage || row.kind == EffectKind.weaponDamage || row.kind == EffectKind.heal
            || row.aura == AuraKind.periodicDamage || row.aura == AuraKind.periodicHeal || row.aura == AuraKind.healWhenHit || row.aura == AuraKind.absorb
            || row.kind == EffectKind.triggerSpell && hasAmount(rules, row.triggerSpell))
        || rules.zonesOf(id).any!((ref place) => hasAmount(rules, place.endSpell) || hasAmount(rules, place.friendSpell) || hasAmount(rules, place.touchSpell)
            || hasAmount(rules, place.enemySpell) || hasAmount(rules, place.crossSpell)));
}

private double spellPowerShare(const Rules rules, const ref Unit caster, const ref SpellDef spell,
    const ref SpellEffectDef effect) @safe
{
    if (effect.kind != EffectKind.schoolDamage || effect.spellPowerShare == 0)
        return effect.spellPowerShare;
    return modified(rules, caster, spell, SpellProperty.spellPowerShare, effect.spellPowerShare);
}

private double weaponDamage(const Rules tables, const ref Unit unit, Hand hand, bool normalized, scope Roll roll)
{
    const weapon = tables.weapon(unit.class_, hand);
    if (weapon.length == 0)
        return 0;
    const speedMs = normalized ? weapon[0].normalizedSpeedMs : weapon[0].speedMs;
    const rules = tables.combat;
    return roll(weapon[0].damageMin, weapon[0].damageMax)
        + unit.stat(Stat.attackPower) / rules.attackPowerPerDps * speedMs / 1000;
}

/// Between whole numbers, every whole number from low to high is equally likely.
private double between(ref Random random, double low, double high) @safe
{
    if (high <= low)
        return low;
    const share = random.next() / 4_294_967_296.0;
    return low + floor((high - low + 1) * share);
}

/// Validate the base amount without temporary school bonuses. A distinct teaching class or
/// level is ambiguous, including when two builds happen to have the same stat today.
AmountRange baseAuraAmount(const Rules rules, const ref SpellDef spell, const ref SpellEffectDef effect)
{
    import engine.game.auras : addPassives;
    import engine.game.forms : baseOf;
    import engine.game.modifiers : shareTag;
    import engine.game.stats : computeStats;
    import std.exception : enforce;

    Unit source;
    foreach (ref known; rules.tables.classSpells)
        if (known.spell == baseOf(spell))        // who has the button has all its forms
            foreach (ref stat; rules.tables.classStats)
                if (stat.class_ == known.class_ && stat.level >= known.level)
                {
                    enforce(!source.class_ || source.class_ == stat.class_ && source.level == stat.level,
                        "ambiguous casting build");
                    source.class_ = stat.class_;
                    source.level = stat.level;
                }
    enforce(source.class_, "missing casting build");
    uint last;
    addPassives(rules, source, last);
    source.stats = computeStats(rules, source);
    enforce(!effect.perComboPoint && !effect.perPowerPoint && !effect.attackPowerPerComboMin && !effect.attackPowerPerComboMax
        && spell.maxStacks == 1 && effect.min == effect.max, "variable aura amount");

    // Follow every stat conversion backwards from the powers used by this effect.
    bool depends(Stat stat, Stat power)
    {
        if (stat == power)
            return true;
        foreach (ref row; rules.tables.statConversions)
            if (row.to == power && (!row.class_ || row.class_ == source.class_) && depends(stat, row.from))
                return true;
        return false;
    }
    foreach (ref other; rules.tables.effects)
    {
        if (other.kind != EffectKind.applyAura)
            continue;
        if (other.property == SpellProperty.periodicDamage && shareTag(other.affects, spell.tags))
            enforce(rules.isPassive(other.spell) && other.against == TargetState.any, "variable periodic modifier");
        if (rules.isPassive(other.spell))
            continue;
        if (other.aura == AuraKind.modStat || other.aura == AuraKind.modStatPercent)
            enforce(!depends(other.stat, Stat.forceBonus) && !(effect.attackPowerShare && depends(other.stat, Stat.attackPower))
                && !(effect.spellPowerShare && depends(other.stat, Stat.spellPower)), "variable caster power");
    }
    return amountRange(rules, source, spell, effect, 0, Flags!TargetState.init);
}
