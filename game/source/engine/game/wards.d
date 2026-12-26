/// What helps somebody at the moment of a hit, and what takes harm off again.
module engine.game.wards;

import engine.game.auras : removeAura;
import engine.game.buttons : isAny;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.heal : heal;
import engine.game.powers : spend;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : givenBy, inside;
import std.algorithm : canFind, map, max;
import std.array : array;

@safe:

/// A direct hit has cost health. The bearer's wards heal it, each with one of its charges.
void answerHit(World world, ref Unit target, const ref Hit hit, int lost)
{
    brand(world, target, hit);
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
            import engine.game.nearness : nearnessFactor;
            heal(world, caster, target, spell, ward * nearnessFactor(world, caster, target), Outcome.hit, false);
            break;
        }
}

/// Whoever struck gets a mark of each who has warded the target so, and something more for the mark that fills them.
private void brand(World world, ref Unit target, const ref Hit hit)
{
    import engine.game.launch : trigger;
    import engine.game.marks : marksOn;
    if (!world.exists(hit.source) || !world.unit(hit.source).alive || world.unit(hit.source).side == target.side)
        return;
    foreach (aura; target.auras.dup)
    {
        bool filled;
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.brands || !world.exists(aura.caster) || !world.unit(aura.caster).alive || def.atMaxStacks && !filled)
                continue;
            const before = marksOn(world, aura.caster, world.unit(hit.source));
            trigger(world, world.unit(aura.caster), def.triggerSpell, hit.source);
            const most = world.rules.spell(def.triggerSpell).maxStacks;
            filled = before < most && marksOn(world, aura.caster, world.unit(hit.source)) == most;
        }
    }
}

/// What a counter that was up in time gives, or nothing. It is used up.
struct Counter
{
    bool taken;
    SpellId gives;
    bool sendsBack;
    uint locksMs;
    SpellId by;
}

/// Aimed: at this unit, and not at everybody in some place. Away: how far the attacker is when it lands.
Counter takeCounter(World world, ref Unit target, bool aimed, float away)
{
    const found = counterOf(world, target, aimed, away);
    if (!found.aura)
        return Counter.init;
    const def = world.rules.effect(found.effect);
    const by = def.spell;
    if (def.spendsPower)
        spend(world, target, def.power, cast(int) def.min);
    else
        removeAura(world, target, found.aura, AuraEnd.broken);
    return Counter(true, def.triggerSpell, def.sendsBack, def.locksMs, by);
}

/// A counter of the unit has taken a whole ability. What answers to a blow from near by, and what stores a part of it, does so here too.
void counted(World world, ref Unit unit, const ref Unit from, SpellId counter)
{
    import engine.game.launch : trigger;
    import engine.game.space : distance;
    const spell = world.rules.spell(counter);
    foreach (aura; unit.auras.dup)
        foreach (ref effect; aura.effects)
        {
            const def = &world.rules.effect(effect.def);
            if (!def.affects.length || !isAny(world.rules, unit.class_, spell, def.affects))
                continue;
            if (def.aura == AuraKind.strikesBack && distance(from, unit) <= world.rules.spell(def.triggerSpell).range)
                trigger(world, unit, def.triggerSpell, from.id);
            else if (def.aura == AuraKind.stores && def.ifCountered)
                store(world, unit, unit.id, counter, cast(int) def.ifCountered);
        }
}

struct Ready
{
    uint aura;              /// 0 for none
    EffectId effect;
}

/// What would take an ability now: the oldest first.
Ready counterOf(const World world, const ref Unit target, bool aimed, float away)
{
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.counter && (aimed || !def.aimedOnly) && (!def.beyond || away > def.beyond)
                && (!def.spendsPower || target.powers[def.power].whole >= def.min))
                return Ready(aura.id, effect.def);
        }
    return Ready.init;
}

/// Marks of the striker's own side heal the striker, also when the blow kills. Healing the striker touches none of the target's auras.
void payLeech(World world, const ref Unit target, const ref Hit hit, int lost)
{
    if (!world.exists(hit.source))
        return;
    const side = world.unit(hit.source).side;
    bool paid(size_t before, SpellId spell)
    {
        return target.auras[0 .. before].canFind!((ref const other) => other.spell == spell && world.unit(other.caster).side == side)
            && world.rules.effectsOf(spell).canFind!((ref const effect) => effect.paysOnce);
    }
    foreach (i, ref aura; target.auras)
        if (const share = sumOf(world, aura, AuraKind.leech))
            if (world.unit(aura.caster).side == side && !paid(i, aura.spell))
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

/// WoW's Guardian Spirit 47788: the blow that would kill uses the aura up, and gives back a share of all health instead. A passive one stays, and
/// no healer's words are needed: ours, for what never dies.
bool saved(World world, ref Unit target)
{
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.savesFromDeath)
            {
                const caster = aura.caster, spell = aura.spell;
                const amount = target.stat(Stat.maxHealth) * effect.amount / 100;
                if (world.rules.isPassive(spell))
                {
                    target.health = max(1, cast(int) amount);
                    return true;
                }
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

/// What answers this blow because of a talent, while the unit has what that asks for.
SpellId[] thornsOf(const World world, const ref Unit target, const ref Hit hit)
{
    import engine.game.space : distance;
    SpellId[] back;
    if (hit.periodic || !world.exists(hit.source))
        return back;
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.strikesBack && target.auras.canFind!((ref const other) => isAny(world.rules, target.class_, world.rules.spell(other.spell), def.affects))
                && distance(world.unit(hit.source), target) <= world.rules.spell(def.triggerSpell).range
                && !world.unit(hit.source).auras.canFind!((ref const worn) => worn.spell == def.triggerSpell && worn.caster == target.id && worn.stacks == 1
                    && worn.effects.canFind!(e => world.rules.effect(e.def).periodMs)))  // laid again it would begin its time to the next bite anew
                back ~= def.triggerSpell;
        }
    return back;
}

/// The part of the damage that a place of the target's side keeps out, from 0 to 1, when only the target is inside. The strongest counts.
double sheltered(const World world, UnitId source, const ref Unit target)
{
    double best = 0;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        const softens = def.softens ? givenBy(world, zone, def.softens) : 0;
        if (softens > best * 100 && zone.side == target.side && inside(def, zone, target.body_.position)
            && !(world.exists(source) && inside(def, zone, world.unit(source).body_.position)))
            best = softens / 100;
    }
    return best;
}

/// A shield has taken so much. Part of it stays as stacks in whoever cast what stores it, which with armour of one's own is the bearer. Each is worth what one stack of that aura adds. What does not fill a stack waits for the next blow. Whoever's shield it was gets it, and nobody else.
void store(World world, ref Unit bearer, UnitId caster, SpellId shield, int amount)
{
    import engine.game.auras : applyAura;
    foreach (aura; bearer.auras.dup)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.stores || aura.caster != caster || !world.exists(aura.caster) || !world.unit(aura.caster).alive || !isAny(world.rules, world.unit(caster).class_, world.rules.spell(shield), def.affects))
                continue;
            const each = world.rules.effectsOf(def.triggerSpell)[0];
            effect.waiting += amount * effect.amount / 100;
            const stacks = cast(uint)(effect.waiting / each.min);
            effect.waiting -= stacks * each.min;
            if (stacks)
                applyAura(world, aura.caster, world.unit(aura.caster), world.rules.spell(def.triggerSpell), [AuraEffect(each.id, each.min)], 0, stacks);
        }
}

/// Does something hold off a blow of this size? A greater one breaks it, and gets through whole.
bool fendsOff(World world, ref Unit target, int blow)
{
    foreach (ref aura; target.auras)
        if (const share = sumOf(world, aura, AuraKind.fends))
        {
            if (blow * 100.0 < share * target.stat(Stat.maxHealth))
                return true;
            removeAura(world, target, aura.id, AuraEnd.broken);
            return false;
        }
    return false;
}
