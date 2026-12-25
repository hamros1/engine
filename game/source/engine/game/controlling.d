/// How the computer uses what takes somebody out of the fight, and how it leaves those alone who are. It knows no spell: it looks for an ability whose aura
/// is `lost`. All ours.
module engine.game.controlling;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.forms : buttonsOf, current;
import engine.game.helpless : cleanses;
import engine.game.modifiers : shareTag;
import engine.game.practiceways : isDangerous;
import engine.game.rules : Rules;
import engine.game.space : canSee, mayAttack, mayHelp;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.game.zones : beside, inside;
import std.algorithm : any, canFind, max;

/// Does it take its target out of the fight?
package bool loses(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!((ref const row) => row.aura == AuraKind.lost && row.targets.shape == Shape.target);
}

/// Is it about to do that? Then it does not matter whether it still sees the enemy it fights.
package bool takesOut(const World world, const ref Unit unit)
{
    return unit.isCasting && loses(world.rules, unit.cast_.spell);
}

/// Is this somebody whom damage would bring back, or whom none reaches?
package bool isAsleep(const World world, const ref Unit unit)
{
    return hasAura(world, unit, AuraKind.lost);
}

/// Would this move strike an enemy who is asleep before that is over? Also those who only stand near it.
package bool wakes(const World world, const ref Unit unit, UnitId target, SpellId id)
{
    const rules = world.rules, spell = rules.spell(id);
    bool strikes;
    const wide = widthOf(world, unit, id, strikes);
    if (loses(rules, id))           // no use on somebody whom something of ours will hurt soon: also a cast that is under way
        return target && world.exists(target) && spell.auraBreaks.has(AuraBreak.damage) && isBurning(world, world.unit(target));
    if (!strikes)
        return false;
    foreach (ref other; world.units)
    {
        if (!mayAttack(unit, other) || !isAsleep(world, other))
            continue;
        if (other.id == target)
        {
            // What lands only when they are awake again is what the time was for
            if (longest(world, other) >= spell.castMs)
                return true;
            continue;
        }
        const near = length(other.body_.position - unit.body_.position) <= wide
            || target && world.exists(target) && length(other.body_.position - world.unit(target).body_.position) <= wide;
        if (wide && near || target && world.exists(target) && runsThrough(world, unit, world.unit(target), other, id))
            return true;
    }
    return false;
}

/// How far round its caster or its target something of this spell strikes. 0: only its target, if it strikes at all.
private float widthOf(const World world, const ref Unit unit, SpellId id, out bool strikes)
{
    const rules = world.rules;
    float wide = 0;
    foreach (part; partsOf(world, unit, id))
    {
        strikes |= rules.isHarmful(part);
        foreach (ref effect; rules.effectsOf(part))         // a pull or a flash round it brings nobody back
            if (hurts(effect) && (effect.targets.shape == Shape.circle || effect.targets.shape == Shape.ahead || effect.targets.shape == Shape.line))
                wide = max(wide, effect.targets.radius, rules.spell(part).range);
        foreach (zone; rules.zonesOf(part))
        {
            wide = max(wide, zone.radius);
            strikes = true;
        }
    }
    return wide;
}

/// Does its caster run over them on the way through the target?
private bool runsThrough(const World world, const ref Unit unit, const ref Unit target, const ref Unit other, SpellId id)
{
    const path = world.rules.pathOf(id), way = world.rules.displacement(id);
    if (!path || !way)
        return false;
    const from = unit.body_.position, to = target.body_.position, gap = length(to - from);
    return gap > 0 && beside(from, to + (to - from) * (way.travelDistance / gap), other.body_.position) <= path.width;
}

/// The spell itself, what it and its auras set off, and what the auras of its caster add to it.
private SpellId[] partsOf(const World world, const ref Unit unit, SpellId id)
{
    const rules = world.rules;
    auto all = [id];
    for (size_t i; i < all.length; ++i)         // the list grows meanwhile
    {
        void add(SpellId next)
        {
            if (!all.canFind(next))
                all ~= next;
        }
        foreach (ref effect; rules.effectsOf(all[i]))
            if (effect.triggerSpell && (effect.kind == EffectKind.triggerSpell || effect.kind == EffectKind.spendAura || effect.aura == AuraKind.periodicTrigger))
                add(effect.triggerSpell);
        foreach (ref aura; unit.auras)
            foreach (ref proc; rules.procsOf(aura.spell))
                if (proc.on.has(ProcOn.spell) && (!i || proc.fromTriggered) && shareTag(proc.tags, rules.spell(all[i]).tags))
                    add(proc.trigger);
        if (isLastOf(unit, rules.spell(all[i])))        // what only counts, and is full with this one
        {
            foreach (ref proc; rules.procsOf(all[i]))
                if (proc.on.has(ProcOn.full) && !proc.tags.length)
                    add(proc.trigger);
            foreach (ref aura; unit.auras)
                foreach (ref proc; rules.procsOf(aura.spell))
                    if (proc.on.has(ProcOn.full) && shareTag(proc.tags, rules.spell(all[i]).tags))
                        add(proc.trigger);
        }
    }
    return all;
}

private bool isLastOf(const ref Unit unit, const ref SpellDef counted)
{
    return counted.maxStacks && unit.auras.any!((ref const aura) => aura.spell == counted.id && aura.stacks + 1 >= counted.maxStacks);
}

private long longest(const World world, const ref Unit unit)
{
    long ms;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.lost)
                ms = max(ms, (aura.ends - world.now).count * 1000 / 60);
    return ms;
}

/// What it does now to somebody else than its enemy: it stops who would take somebody out of the fight, brings a friend back, and takes the enemy
/// out whom nobody attacks. None: nothing of that.
package SpellId elsewhere(const World world, const ref Unit unit, UnitId enemy, uint reactMs, out UnitId whom)
{
    const rules = world.rules;
    enum half = 0.5f;               // of its whole time: a quarter is not worth a cast
    if (world.units.length < 3)
        return SpellId.init;        // there is nobody else
    foreach (base; buttonsOf(rules, unit.class_, unit.level))
    {
        const id = current(world, unit, base);
        const spell = rules.spell(id);
        bool may(const ref Unit other)
        {
            const reason = whyNot(world, unit, id, other.id, false);
            return reason == CastFailure.none || reason == CastFailure.notFacing || reason == CastFailure.moving;
        }
        const ends = rules.needsTarget(id) && !spell.castMs && rules.effectsOf(id).any!((ref const row) => row.targets.shape == Shape.target
            && (row.kind == EffectKind.interruptCast || row.aura == AuraKind.silence || row.aura == AuraKind.stun || row.aura == AuraKind.eats));
        const takes = loses(rules, id), frees = cleanses(rules, id);
        if (!ends && !takes && !frees)
            continue;
        foreach (ref other; world.units)
        {
            if (frees && mayHelp(unit, other) && other.id != unit.id && isAsleep(world, other) && seenFor(world, other) >= reactMs && may(other)
                || ends && mayAttack(unit, other) && canSee(world, unit, other) && other.isCasting && loses(rules, other.cast_.spell)
                    && (other.cast_.length - (other.cast_.ends - world.now)).count * 1000 / 60 >= reactMs && may(other)
                || takes && other.id != enemy && mayAttack(unit, other) && canSee(world, unit, other) && !isAsleep(world, other) && !isTaken(world, unit, other)
                    && !mine(world, unit, id) && nextShare(world, other, spell.diminishing) >= half
                    && !(spell.auraBreaks.has(AuraBreak.damage) && isBurning(world, other)) && may(other))
            {
                whom = other.id;
                return id;
            }
        }
    }
    return SpellId.init;
}

/// Is a friend after them? A person sees that from where the friend strikes and casts.
private bool isTaken(const World world, const ref Unit unit, const ref Unit other)
{
    return world.units.any!((ref const friend) => friend.id != unit.id && friend.alive && friend.side == unit.side
        && (friend.attacking == other.id || friend.isCasting && friend.cast_.target == other.id));
}

/// Somebody is still lost by its own spell, and the next one would end that.
private bool mine(const World world, const ref Unit unit, SpellId spell)
{
    return world.units.any!((ref const other) => other.auras.any!((ref const aura) => aura.spell == spell && aura.caster == unit.id));
}

/// Of its whole time, as the marks over the frame show it to everybody.
private float nextShare(const World world, const ref Unit unit, DiminishingId group)
{
    const shares = world.rules.diminishing(group).shares;
    foreach (ref entry; unit.diminishing)
        if (entry.group == group && (entry.active || entry.resets > world.now))
            return entry.uses < shares.length ? shares[entry.uses] : 0;
    return 1;
}

/// Something goes on hurting them, or a place on the ground will where they stand, or a shot is on its way: to them, or from them to somebody whose
/// guard answers whoever strikes it.
private bool isBurning(const World world, const ref Unit unit)
{
    return isDangerous(world, unit, 0, unit.body_.position)
        || world.projectiles.any!((ref const shot) => shot.target == unit.id && world.rules.isHarmful(shot.spell)
            || shot.caster == unit.id && world.exists(shot.target) && strikesBack(world, world.unit(shot.target)))
        || world.zones.any!((ref const zone) => zone.side != unit.side && world.rules.zone(zone.def).enemySpell && strikesThere(world, zone.def)
            && inside(world.rules.zone(zone.def), zone, unit.body_.position))
        || world.units.any!((ref const enemy) => mayAttack(enemy, unit) && strikesRound(world, enemy, unit))
        || unit.auras.any!((ref const aura) => aura.effects.any!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.periodicDamage));
}

/// Does whoever strikes them get something back?
private bool strikesBack(const World world, const ref Unit unit)
{
    return unit.auras.any!((ref const aura) => aura.effects.any!((ref const effect) {
        const row = world.rules.effect(effect.def);
        return row.triggerSpell && (row.aura == AuraKind.absorb || row.aura == AuraKind.brands || row.aura == AuraKind.strikesBack || row.aura == AuraKind.counter);
    }));
}

/// Does something go on round this enemy of theirs that would strike them again and again, as near as they are?
private bool strikesRound(const World world, const ref Unit enemy, const ref Unit unit)
{
    foreach (ref aura; enemy.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.periodicTrigger)
            {
                bool strikes;
                if (widthOf(world, enemy, world.rules.effect(effect.def).triggerSpell, strikes) >= length(enemy.body_.position - unit.body_.position) && strikes)
                    return true;
            }
    return false;
}

/// Does this place hurt whoever stands in it again and again?
private bool strikesThere(const World world, ZoneDefId id)
{
    return world.rules.effectsOf(world.rules.zone(id).enemySpell).any!((ref const row) => hurts(row));
}

private bool hurts(const ref SpellEffectDef row)
{
    return row.kind == EffectKind.schoolDamage || row.kind == EffectKind.weaponDamage || row.kind == EffectKind.bleedOut || row.aura == AuraKind.periodicDamage;
}

private long seenFor(const World world, const ref Unit unit)
{
    long ms;
    foreach (ref aura; unit.auras)
        if (aura.effects.any!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.lost))
            ms = max(ms, (world.now - (aura.ends - aura.length)).count * 1000 / 60);
    return ms;
}
