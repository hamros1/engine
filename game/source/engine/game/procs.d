/// Auras that answer to what the unit they are on does.
module engine.game.procs;

import engine.core.time : fromMs;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.modifiers : shareTag;
import engine.game.unit;
import engine.game.verdicts : isDoing;
import engine.game.world : World;
import std.algorithm : any, map;
import std.array : array;

/// A spell landed. One that was itself triggered sets off only what asks for it.
void runSpellProcs(World world, ref Unit caster, UnitId target, const ref SpellDef spell, ubyte comboPoints,
    bool triggered, bool beforeDamage = false) @safe
{
    foreach (aura; caster.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
        {
            if (beforeDamage != (proc.requiresAura.value != 0))
                continue;
            if (!proc.on.has(ProcOn.spell) || !shareTag(proc.tags, spell.tags) || triggered && !proc.fromTriggered
                || proc.harmfulOnly && target == caster.id || !isDoing(world, world.unit(target), proc.asks))
                continue;
            if (beforeDamage && !world.unit(target).auras.any!(
                a => a.spell == proc.requiresAura && a.caster == caster.id))
                continue;
            if (world.random.percent(proc.chance + proc.chancePerComboPoint * comboPoints))
            {
                trigger(world, caster, proc.trigger, target, comboPoints);
                runFullProcs(world, caster, target, proc.trigger);
            }
        }
}

/// The last stack of what only counts sets off something on the enemy who was struck.
private void runFullProcs(World world, ref Unit owner, UnitId target, SpellId counted) @safe
{
    import engine.game.auras : removeAura;
    import engine.game.events : AuraEnd;
    foreach (ref proc; world.rules.procsOf(counted))
        if (proc.on.has(ProcOn.full))
            foreach (ref aura; owner.auras)
                if (aura.spell == counted && aura.stacks == world.rules.spell(counted).maxStacks)
                {
                    removeAura(world, owner, aura.id, AuraEnd.removed);
                    trigger(world, owner, proc.trigger, target);
                    break;
                }
}

/// A weapon landed, by itself or through an ability.
void runHandProcs(World world, ref Unit attacker, UnitId victim, Hand hand) @safe
{
    const weapon = world.rules.weapon(attacker.class_, hand);
    if (weapon.length == 0)
        return;
    foreach (aura; attacker.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
            if (proc.on.has(hand == Hand.main ? ProcOn.mainHand : ProcOn.offHand)
                && world.random.percent(handChance(proc, weapon[0])))
                trigger(world, attacker, proc.trigger, victim);
}

/// A shield of the unit was used up. What the shield itself leaves then happens around its bearer.
void runBrokenProcs(World world, ref Unit owner, SpellId shield) @safe
{
    if (!owner.alive)
        return;
    foreach (ref proc; world.rules.procsOf(shield))
        if (proc.on.has(ProcOn.broken) && !proc.tags.length)
            trigger(world, owner, proc.trigger, owner.id);
    foreach (aura; owner.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
            if (proc.on.has(ProcOn.broken) && proc.tags.length && shareTag(proc.tags, world.rules.spell(shield).tags) && world.random.percent(proc.chance))
                trigger(world, owner, proc.trigger, owner.id);
}

/// An aura of the unit has run out, and leaves something behind. It is still the work of whoever cast it.
void runExpiredProcs(World world, ref Unit owner, SpellId over, UnitId caster, ubyte stacks) @safe
{
    if (owner.alive)
        foreach (ref proc; world.rules.procsOf(over))
            if (proc.on.has(ProcOn.expired) && world.random.percent(proc.chance))
                trigger(world, world.unit(caster), proc.trigger, owner.id, stacks);
}

/// An enemy's direct hit has reached the unit. What answers is for the unit itself.
void runStruckProcs(World world, ref Unit owner) @safe
{
    import std.algorithm : filter;
    foreach (aura; owner.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
        {
            if (!proc.on.has(ProcOn.struck) || owner.resting.any!(rest => rest.proc == proc.id && rest.ends > world.now)
                || !world.random.percent(proc.chance))
                continue;
            const now = world.now;
            owner.resting = owner.resting.filter!(rest => rest.ends > now).array;
            if (proc.everyMs)
                owner.resting ~= Resting(proc.id, now + fromMs(proc.everyMs));
            trigger(world, owner, proc.trigger, owner.id);
        }
}

/// In percent. A slow weapon lands less often, so each hit counts for more.
double handChance(const ref SpellProcDef proc, const ref WeaponDef weapon) pure nothrow @nogc @safe
{
    return proc.perMinute > 0 ? proc.perMinute * weapon.speedMs / 60_000 * 100 : proc.chance;
}

/// A periodic proc belongs to the ticking aura, even if its owner has since died. For one who has left there is none.
/// What answers on the caster needs a tick that did something, not one on somebody immune.
void runPeriodicProcs(World world, UnitId caster, SpellId spell, bool didSomething) @safe
{
    import engine.game.uses : restoreUse;
    if (!world.exists(caster))
        return;
    foreach (ref proc; world.rules.procsOf(spell))
        if (proc.on.has(ProcOn.periodic) && world.random.percent(proc.chance))
            foreach (ref effect; world.rules.effectsOf(spell))
                if (effect.kind == EffectKind.restoreUse)
                    restoreUse(world.unit(caster), world.rules.spell(proc.trigger));
    if (!didSomething || !world.unit(caster).alive)
        return;
    foreach (aura; world.unit(caster).auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
            if (proc.on.has(ProcOn.periodic) && proc.requiresAura == spell && world.random.percent(proc.chance))
                trigger(world, world.unit(caster), proc.trigger, caster);
}
