/// How auras and talents change the numbers of a unit's own spells.
module engine.game.modifiers;

import engine.core.flags : Flags;
import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import std.algorithm : canFind, countUntil, max;

/// The value after every modifier that names one of the spell's tags: first the flat ones, then the sum of the percentages. Without leaves out the aura of one spell.
double modified(const Rules rules, const ref Unit unit, const ref SpellDef spell, SpellProperty property,
    double value, Flags!TargetState target = Flags!TargetState.init, SpellId without = SpellId.init) @safe
{
    import engine.game.paces : lossShare;
    double flat = 0, percent = 0;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            ref const def = rules.effect(effect.def);
            if (def.property != property || without && aura.spell == without || !concerns(rules, unit.class_, def, spell) && !(isStrength(property) && concernsWhole(rules, unit.class_, def, spell)))
                continue;
            if (def.against != TargetState.any && !target.has(def.against) || def.onlyShared && !unit.hasShared)
                continue;
            if (def.aura == AuraKind.modifierFlat)
                flat += effect.amount;
            else if (def.aura == AuraKind.modifierPercent)
                percent += effect.amount < 0 && isStrength(property) ? effect.amount * lossShare(rules, unit, spell, aura.spell) : effect.amount;
        }
    return (value + flat) * (100 + percent) / 100;
}

/// The amount of one row of a spell, with what changes just that row.
double modifiedRow(const Rules rules, const ref Unit unit, const ref SpellDef spell, const ref SpellEffectDef row, double amount) @safe
{
    const at = rules.effectsOf(spell.id).countUntil!(other => other.id == row.id);
    enum last = SpellProperty.effect5 - SpellProperty.effect1;
    return at < 0 || at > last ? amount : modified(rules, unit, spell, cast(SpellProperty)(SpellProperty.effect1 + at), amount);
}

/// Has something taken this row away from the unit's spell? Then it reaches nobody.
bool isGone(const Rules rules, const ref Unit unit, const ref SpellDef spell, const ref SpellEffectDef row) @safe
{
    return modifiedRow(rules, unit, spell, row, 1) - modifiedRow(rules, unit, spell, row, 0) <= 0;
}

/// Does the aura of this spell light a button up: another form of it, for one use?
bool isLight(const Rules rules, const ref SpellDef spell) pure @safe
{
    import std.algorithm : any;
    return spell.charges && rules.effectsOf(spell.id).any!((ref const row) => row.aura == AuraKind.overrides);
}

/// How long the unit's aura of this spell lasts, before its target makes that shorter.
uint lastingMs(const Rules rules, const ref Unit unit, const ref SpellDef spell, ubyte comboPoints) @safe
{
    import engine.game.auras : durationMs;
    const lit = isLight(rules, spell) ? percentFactor(rules, unit, AuraKind.modLitLastingPercent) : 1;
    return cast(uint) max(0, modified(rules, unit, spell, SpellProperty.duration, durationMs(spell, comboPoints)) * lit * (100 - unit.hurried) / 100);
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
            ref const def = rules.effect(effect.def);
            if (def.aura == kind && def.schools.hasAny(schools))
                factor *= 1 + effect.amount / 100;
        }
    return factor;
}

/// Without tags a modifier is for every spell. rules.d allows that only for cooldowns, for what is lucky and for ranges.
package bool concerns(const Rules rules, ClassId class_, const ref SpellEffectDef modifier, const ref SpellDef spell) pure @safe
{
    import engine.game.buttons : isAny;
    if (modifier.notWhenEmpty && rules.isForEmpty(spell.id))
        return false;
    if (modifier.fromRange || modifier.belowRange)
    {
        const own = max(spell.range, spell.leapsFrom);
        if (own < modifier.fromRange || modifier.belowRange && own >= modifier.belowRange)
            return false;
    }
    return !modifier.affects.length || isAny(rules, class_, spell, modifier.affects);
}

/// How strong something is, and how lucky a blow is, a button and its parts have in common.
private bool isStrength(SpellProperty property) pure nothrow @nogc @safe
{
    return property == SpellProperty.damage || property == SpellProperty.periodicDamage;
}

/// Is this spell a part of a button that the modifier names? See button_parts.
package bool concernsWhole(const Rules rules, ClassId class_, const ref SpellEffectDef modifier, const ref SpellDef spell) pure @safe
{
    const whole = rules.partOf(spell.id);
    return whole != spell.id && concerns(rules, class_, modifier, rules.spell(whole));
}

bool shareTag(const TagId[] a, const TagId[] b) pure @safe
{
    foreach (tag; a)
        if (b.canFind(tag))
            return true;
    return false;
}
