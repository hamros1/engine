/// How auras and talents change the numbers of a unit's own spells.
module engine.game.modifiers;

import engine.core.flags : Flags;
import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import std.algorithm : canFind, max;

/// The value after every modifier that names one of the spell's tags: first the flat ones, then the sum of the percentages.
double modified(const Rules rules, const ref Unit unit, const ref SpellDef spell, SpellProperty property,
    double value, Flags!TargetState target = Flags!TargetState.init) @safe
{
    double flat = 0, percent = 0;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.property != property || !concerns(def, spell))
                continue;
            if (def.against != TargetState.any && !target.has(def.against))
                continue;
            if (def.aura == AuraKind.modifierFlat)
                flat += effect.amount;
            else if (def.aura == AuraKind.modifierPercent)
                percent += effect.amount;
        }
    return (value + flat) * (100 + percent) / 100;
}

/// The factor on damage of these schools, whatever causes it.
double damageDoneFactor(const Rules rules, const ref Unit unit, Schools schools) @safe
{
    return schoolFactor(rules, unit, AuraKind.modDamageDonePercent, schools) * (1 + unit.stat(Stat.forceBonus) / 100);
}

double healingDoneFactor(const Rules rules, const ref Unit unit) @safe
{
    return percentFactor(rules, unit, AuraKind.modHealingDonePercent) * (1 + unit.stat(Stat.forceBonus) / 100);
}

/// On all health that comes back to it, and on its new shields.
double healingTakenFactor(const Rules rules, const ref Unit unit) @safe
{
    return max(0.0, percentFactor(rules, unit, AuraKind.modHealingTakenPercent));
}

double damageTakenFactor(const Rules rules, const ref Unit unit, Schools schools) @safe
{
    return schoolFactor(rules, unit, AuraKind.modDamageTakenPercent, schools);
}

/// Multiplies the whole critical hit. SpellProperty.critBonus changes only the extra damage.
double criticalDamageFactor(const Rules rules, const ref Unit unit, Schools schools) @safe
{
    return schoolFactor(rules, unit, AuraKind.modCritDamagePercent, schools);
}

/// Percentages of one kind, each on top of the other.
double percentFactor(const Rules rules, const ref Unit unit, AuraKind kind) @safe
{
    double factor = 1;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (rules.effect(effect.def).aura == kind)
                factor *= 1 + effect.amount / 100;
    return factor;
}

private double schoolFactor(const Rules rules, const ref Unit unit, AuraKind kind, Schools schools) @safe
{
    double factor = 1;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.aura == kind && def.schools.hasAny(schools))
                factor *= 1 + effect.amount / 100;
        }
    return factor;
}

/// Without tags a modifier is for every spell. rules.d allows that only for cooldowns.
private bool concerns(const ref SpellEffectDef modifier, const ref SpellDef spell) pure @safe
{
    return !modifier.affects.length || shareTag(modifier.affects, spell.tags);
}

bool shareTag(const TagId[] a, const TagId[] b) pure @safe
{
    foreach (tag; a)
        if (b.canFind(tag))
            return true;
    return false;
}
