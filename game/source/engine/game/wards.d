/// What helps somebody at the moment of a hit, and what takes harm off again.
module engine.game.wards;

import engine.game.auras : removeAura;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.heal : heal;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : inside;
import std.algorithm : canFind, map;
import std.array : array;

@safe:

/// A direct hit has cost health. The bearer's wards heal it, each with one of its charges.
void answerHit(World world, ref Unit target, const ref Hit hit, int lost)
{
    foreach (id; target.auras.map!(aura => aura.id).array)
        foreach (ref aura; target.auras)
        {
            if (aura.id != id)
                continue;
            const spell = aura.spell, caster = aura.caster, ward = sumOf(world, aura, AuraKind.healWhenHit);
            if (!ward)
                break;
            if (!(aura.charges && --aura.charges))
                removeAura(world, target, id, AuraEnd.expired);
            heal(world, caster, target, spell, ward, Outcome.hit, false);
            break;
        }
}

/// What a counter that was up in time gives, or nothing. It is used up.
struct Counter
{
    SpellId gives;
    bool sendsBack;
    uint locksMs;
}

Counter takeCounter(World world, ref Unit target)
{
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.counter)
                continue;
            removeAura(world, target, aura.id, AuraEnd.broken);
            return Counter(def.triggerSpell, def.sendsBack, def.locksMs);
        }
    return Counter.init;
}

/// Marks of the striker's own side heal the striker, also when the blow kills. Healing the striker touches none of the target's auras.
void payLeech(World world, const ref Unit target, const ref Hit hit, int lost)
{
    if (!world.exists(hit.source))
        return;
    foreach (ref aura; target.auras)
        if (const share = sumOf(world, aura, AuraKind.leech))
            if (world.unit(hit.source).side == world.unit(aura.caster).side)
                heal(world, aura.caster, world.unit(hit.source), aura.spell, lost * share / 100, Outcome.hit, false);
}

private double sumOf(const World world, const ref Aura aura, AuraKind kind)
{
    double all = 0;
    foreach (ref effect; aura.effects)
        if (world.rules.effect(effect.def).aura == kind)
            all += effect.amount;
    return all;
}

/// WoW's Guardian Spirit 47788: the blow that would kill uses the aura up, and gives back a share of all health instead.
bool saved(World world, ref Unit target)
{
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.savesFromDeath)
            {
                const caster = aura.caster, spell = aura.spell;
                const amount = target.stat(Stat.maxHealth) * effect.amount / 100;
                target.health = 1;
                removeAura(world, target, aura.id, AuraEnd.removed);
                heal(world, caster, target, spell, amount - 1, Outcome.hit, false);
                return true;
            }
    return false;
}

/// WoW's Dispel Magic, effect 38: the newest first, only magic, and only what an enemy has put there.
void dispel(World world, ref Unit target, int number)
{
    foreach_reverse (id; target.auras.map!(aura => aura.id).array)
    {
        if (number <= 0)
            return;
        foreach (ref aura; target.auras)
            if (aura.id == id && world.unit(aura.caster).side != target.side && world.rules.spell(aura.spell).dispel == DispelType.magic)
            {
                removeAura(world, target, id, AuraEnd.removed);
                number--;
                break;
            }
    }
}

/// The part of the damage that a place of the target's side keeps out, from 0 to 1, when only the target is inside. The strongest counts.
double sheltered(const World world, UnitId source, const ref Unit target)
{
    double best = 0;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (def.softens > best * 100 && zone.side == target.side && inside(def, zone, target.body_.position)
            && !(world.exists(source) && inside(def, zone, world.unit(source).body_.position)))
            best = def.softens / 100;
    }
    return best;
}

/// A shield has taken so much. Part of it stays in its bearer as stacks, each worth what one stack of that aura adds. What does not fill a stack is lost.
void store(World world, ref Unit bearer, SpellId shield, int amount)
{
    import engine.game.auras : applyAura;
    import engine.game.modifiers : shareTag;
    foreach (aura; bearer.auras.dup)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.stores || !shareTag(def.affects, world.rules.spell(shield).tags))
                continue;
            const each = world.rules.effectsOf(def.triggerSpell)[0];
            if (const stacks = cast(uint)(amount * effect.amount / 100 / each.min))
                applyAura(world, bearer.id, bearer, world.rules.spell(def.triggerSpell), [AuraEffect(each.id, each.min)], 0, stacks);
        }
}
