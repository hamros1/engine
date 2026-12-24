/// Why a button lights up, and how long it stays so. Asked of the rules alone. Ours.
module engine.client.lighting;

import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : timesOf;
import engine.game.defs : AuraKind, SpellDef, SpellFlag, SpellProperty;
import engine.game.forms : isLit;
import engine.game.hit : isSure;
import engine.game.modifiers : shareTag;
import engine.game.powers : costOf;
import engine.game.unit : Aura, forever, Unit;
import engine.game.world : World;
import engine.uimodel.views : Glow;
import std.algorithm : clamp, max;

struct Light
{
    Glow glow;
    float left = 1;             /// the share of its time that is left. 1 for what does not run out
}

@safe:

/// Regardless of cooldown and target.
Light lightOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    if (paysAll(world, unit, spell))
        return Light(Glow.ultimate);
    if (isLit(world, unit, spell.id))
        return Light(Glow.proc, leftOf!((ref const def) => def.aura == AuraKind.overrides && def.triggerSpell == spell.id)(world, unit));
    const built = stepsTo(world, unit, spell);
    if (built[1] && built[0] == built[1] || needsAll(world, unit, spell))
        return Light(Glow.full);
    if (hasBonus(world, unit, spell))
        return Light(Glow.proc, leftOf!((ref const def) => shareTag(def.affects, spell.tags)
            && (def.aura == AuraKind.sure || def.property == SpellProperty.castTime && (def.aura == AuraKind.modifierFlat || def.aura == AuraKind.modifierPercent)))(world, unit));
    return Light.init;
}

/// The spell does more than usual now, as its text may say.
bool isBetter(const World world, const ref Unit unit, const ref SpellDef spell)
{
    const built = stepsTo(world, unit, spell);
    return built[1] && built[0] == built[1] || hasBonus(world, unit, spell) || isLit(world, unit, spell.id);
}

/// How many stacks of the bonus there are, and how many it takes.
ubyte[2] stepsTo(const World world, const ref Unit unit, const ref SpellDef spell)
{
    ubyte[2] most;
    foreach (ref aura; unit.auras)
        foreach (ref effect; world.rules.effectsOf(aura.spell))
            if (effect.atMaxStacks && shareTag(effect.affects, spell.tags) && (!most[1] || aura.stacks == world.rules.spell(aura.spell).maxStacks))
                most = [aura.stacks, cast(ubyte) world.rules.spell(aura.spell).maxStacks];
    return most;
}

private bool hasBonus(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return spell.castMs && !timesOf(world, unit, spell).castMs || isSure(world, unit, spell);
}

/// Enough of the power that health lost fills. What frees from a stun waits for one.
private bool paysAll(const World world, const ref Unit unit, const ref SpellDef spell)
{
    const row = world.rules.secondary(unit.class_);
    const waits = spell.flags.has(SpellFlag.usableWhileStunned) && !hasAura(world, unit, AuraKind.stun);
    // One of several points that come by themselves is nothing special.
    return row && !world.rules.powers[row.power].pointMs && !waits && spell.power == row.power && spell.cost && unit.powers[row.power].whole >= costOf(world, unit, spell);
}

/// A form that is only there while the power is full.
private bool needsAll(const World world, const ref Unit unit, const ref SpellDef spell)
{
    if (spell.formOf)
        foreach (ref aura; unit.auras)
            foreach (ref effect; world.rules.effectsOf(aura.spell))
                if (effect.triggerSpell == spell.id && effect.needsPower)
                    return effect.needsPower >= world.maximumOf(unit, world.rules.class_(unit.class_).power);
    return false;
}

/// Of the auras with such an effect the one that lasts longest.
private float leftOf(alias counts)(const World world, const ref Unit unit)
{
    float most = 0;
    bool any;
    foreach (ref aura; unit.auras)
        foreach (ref effect; world.rules.effectsOf(aura.spell))
            if (counts(effect))
            {
                any = true;
                most = max(most, aura.ends == forever || aura.length == Ticks.init ? 1 : clamp((aura.ends - world.now).count / float(aura.length.count), 0, 1));
            }
    return any ? most : 1;
}
