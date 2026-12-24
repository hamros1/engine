/// Does it hit? Dice only: nothing here changes a unit.
module engine.game.hit;

import engine.game.auras : hasAura, stateOf;
import engine.game.defs;
import engine.game.events : Outcome;
import engine.game.helpless : isHelpless;
import engine.game.modifiers : modified;
import engine.game.space : faces;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max;

/// A spell or an ability. Whether it is critical is a second roll.
Outcome rollSpell(World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    if (isImmune(world, target, spell.schools))
        return Outcome.immune;
    auto outcome = Outcome.hit;
    const sure = isSure(world, caster, spell);
    if (!sure && spell.defense == Defense.magic)
        outcome = roll(world, [Chance(Outcome.miss, world.rules.combat.spellMiss - caster.stat(Stat.spellHit))]);
    else if (!sure && spell.defense == Defense.melee)
        outcome = roll(world, avoidance(world, caster, target, 0));
    if (outcome == Outcome.hit && isCritical(world, caster, target, spell))
        outcome = Outcome.critical;
    return outcome;
}

/// An auto attack. One roll decides everything, so avoidance pushes critical hits off the table.
Outcome rollSwing(World world, const ref Unit attacker, const ref Unit victim) @safe
{
    if (isImmune(world, victim, Schools(School.physical)))
        return Outcome.immune;
    const dualWield = world.rules.weapon(attacker.class_, Hand.off).length > 0;
    auto table = avoidance(world, attacker, victim, dualWield ? world.rules.combat.dualWieldMiss : 0);
    const earned = world.rules.combat.earnedCritFactor > 0;
    if (!earned)
        table ~= Chance(Outcome.critical, attacker.stat(Stat.meleeCrit) - victim.stat(Stat.resilience));
    const outcome = roll(world, table);
    return earned && outcome == Outcome.hit && isOpen(world, victim) ? Outcome.critical : outcome;
}

/// Ours. Can nothing avoid this spell of the caster now?
bool isSure(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.modifiers : shareTag;
    foreach (ref aura; caster.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.sure && shareTag(def.affects, spell.tags))
                return true;
        }
    return false;
}

/// Ours. Stunned, somebody's puppet, or thrown through the air: the moment that a critical hit is earned.
bool isOpen(const World world, const ref Unit unit) @safe
{
    return hasAura(world, unit, AuraKind.stun) || hasAura(world, unit, AuraKind.puppet) || unit.body_.travel.remaining > 0 && unit.body_.travel.forced && unit.thrown.by != unit.id;
}

/// Ours. Does the caster know a weak point that this spell finds on somebody with so little health?
bool hasWeakPoint(const World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    import engine.game.modifiers : shareTag;
    foreach (ref aura; caster.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.weakPoint && shareTag(def.affects, spell.tags) && target.health * 100.0 <= target.stat(Stat.maxHealth) * effect.amount)
                return true;
        }
    return false;
}

bool isImmune(const World world, const ref Unit unit, Schools schools) @safe
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.schoolImmunity && def.schools.hasAll(schools) || def.aura == AuraKind.shutOut)
                return true;
        }
    return false;
}

private struct Chance
{
    Outcome outcome;
    double percent;
}

/// Goes down the table with one roll out of 10,000.
private Outcome roll(World world, const Chance[] table) @safe
{
    const rolled = world.random.below(10_000);
    double reached = 0;
    foreach (entry; table)
    {
        reached += max(0.0, entry.percent) * 100;
        if (rolled < cast(uint) reached)
            return entry.outcome;
    }
    return Outcome.hit;
}

private Chance[] avoidance(const World world, const ref Unit attacker, const ref Unit victim, double extraMiss) @safe
{
    auto table = [Chance(Outcome.miss, world.rules.combat.meleeMiss + extraMiss - attacker.stat(Stat.meleeHit))];
    if (!victim.isCasting && !isHelpless(world, victim) && faces(victim, attacker, 180))
    {
        table ~= Chance(Outcome.dodge, victim.stat(Stat.dodge));
        table ~= Chance(Outcome.parry, victim.stat(Stat.parry));
    }
    return table;
}

private double critTaken(const World world, const ref Unit target, Schools schools) @safe
{
    double sum = 0;
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.modCritTaken && def.schools.hasAny(schools))
                sum += effect.amount;
        }
    return sum;
}

/// For a friend there is only the question whether it is critical, and only for what heals at once. WoW: resilience does nothing here.
Outcome rollHelp(World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    if (world.rules.combat.earnedCritFactor)
        return Outcome.hit;
    foreach (ref effect; world.rules.effectsOf(spell.id))
        if (effect.kind == EffectKind.heal)
        {
            const chance = modified(world.rules, caster, spell, SpellProperty.critChance, caster.stat(Stat.spellCrit), stateOf(world, caster, target, spell));
            return world.random.percent(cast(float) chance) ? Outcome.critical : Outcome.hit;
        }
    return Outcome.hit;
}

private bool isCritical(World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    bool damages;
    foreach (ref effect; world.rules.effectsOf(spell.id))
        damages |= effect.kind == EffectKind.schoolDamage || effect.kind == EffectKind.weaponDamage;
    if (!damages)
        return false;
    if (world.rules.combat.earnedCritFactor)
        return spell.openFactor != 1 && (!spell.flags.has(SpellFlag.onlyWeakPoint) && isOpen(world, target) || hasWeakPoint(world, caster, target, spell));
    const base = caster.stat(spell.defense == Defense.melee ? Stat.meleeCrit : Stat.spellCrit);
    const chance = modified(world.rules, caster, spell, SpellProperty.critChance, base,
        stateOf(world, caster, target, spell)) + critTaken(world, target, spell.schools);
    return world.random.percent(cast(float)(chance - target.stat(Stat.resilience)));
}
