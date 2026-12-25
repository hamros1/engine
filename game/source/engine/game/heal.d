/// Health that comes back, and shields that change hands.
module engine.game.heal;

import engine.core.time : Tick;
import engine.game.auras : applyAura, removeAura;
import engine.game.defs;
import engine.game.events;
import engine.game.helpless : isShutOut;
import engine.game.modifiers : healingTakenFactor, shareTag;
import engine.game.powers : gainFromHealing;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : min;

@safe:

/// Never the dead, and never beyond full health. What is too much is told too, as WoW does.
void heal(World world, UnitId source, ref Unit target, SpellId spell, double amount, Outcome outcome, bool periodic)
{
    if (!target.alive)
        return;
    if (isShutOut(world, target))
    {
        if (!periodic)
            world.emit(Healed(source, target.id, spell, 0, 0, Outcome.immune, false));
        return;
    }
    const whole = cast(int)(amount * healingTakenFactor(world.rules, target) * helpFactor(world, source, target)), healed = min(whole, cast(int) target.stat(Stat.maxHealth) - target.health);
    target.health += healed;
    world.emit(Healed(source, target.id, spell, healed, whole - healed, outcome, periodic));
    if (healed && world.exists(source))
        gainFromHealing(world, world.unit(source), target, healed, spell);
    if (whole > healed && world.exists(source))
        keepSpare(world, world.unit(source), target, whole - healed);
    if (healed && world.exists(source) && source != target.id)
        shareHealing(world, source, target, healed);
}

/// Ours. Healing and shields that somebody else gives can count for less than what comes from the unit itself.
package double helpFactor(const World world, UnitId source, const ref Unit target)
{
    import engine.game.modifiers : percentFactor;
    return source == target.id ? 1 : percentFactor(world.rules, target, AuraKind.modHelpTakenPercent);
}

/// Ours. Whoever has tied themselves to the target gets a share of what they gave. Dampening counts once.
private void shareHealing(World world, UnitId source, const ref Unit target, int healed)
{
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
            if (aura.caster == source && world.rules.effect(effect.def).aura == AuraKind.sharesHealing)
            {
                const spell = aura.spell;
                heal(world, source, world.unit(source), spell, healed / healingTakenFactor(world.rules, target) * effect.amount / 100, Outcome.hit, true);
                return;
            }
}

/// Ours. It comes on top of what is left of the last one.
private void keepSpare(World world, const ref Unit source, ref Unit target, int spare)
{
    foreach (ref aura; source.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.keepsSpare)
                continue;
            const shield = world.rules.effectsOf(def.triggerSpell)[0];
            double all = spare;
            foreach (ref worn; target.auras)
                if (worn.spell == def.triggerSpell && worn.caster == source.id)
                    all += worn.effects[0].amount;
            applyAura(world, source.id, target, world.rules.spell(def.triggerSpell), [AuraEffect(shield.id, min(all, shield.max))], 0, 1, true);
            return;
        }
}

/// Ours. What is left of the caster's own shield with one of these tags goes over as the aura of triggerSpell, for its own full time.
void moveShield(World world, ref Unit caster, ref Unit target, const ref SpellEffectDef effect, double percent)
{
    foreach (ref aura; caster.auras)
    {
        if (!shareTag(effect.affects, world.rules.spell(aura.spell).tags))
            continue;
        double left = 0;
        foreach (ref part; aura.effects)
            if (world.rules.effect(part.def).aura == AuraKind.absorb)
                left += part.amount;
        if (left <= 0)
            continue;
        removeAura(world, caster, aura.id, AuraEnd.removed);
        const spell = world.rules.spell(effect.triggerSpell);
        AuraEffect[] effects;
        foreach (ref row; world.rules.effectsOf(spell.id))
            effects ~= AuraEffect(row.id, row.aura == AuraKind.absorb ? left * percent / 100 : row.min);
        applyAura(world, caster.id, target, spell, effects, 0, 1, true);
        return;
    }
}

/// Is there something to give?
bool hasShield(const World world, const ref Unit unit, const TagId[] tags)
{
    foreach (ref aura; unit.auras)
        if (shareTag(tags, world.rules.spell(aura.spell).tags))
            foreach (ref part; aura.effects)
                if (world.rules.effect(part.def).aura == AuraKind.absorb && part.amount >= 1)
                    return true;
    return false;
}
