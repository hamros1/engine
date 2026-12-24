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
import engine.game.helpless : cleanses, isShutOut;
import engine.game.practiceways : isDangerous;
import engine.game.rules : Rules;
import engine.game.space : canSee, mayAttack, mayHelp;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, max;

/// Does it take its target out of the fight?
package bool loses(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!((ref const row) => row.aura == AuraKind.lost && row.targets.shape == Shape.target);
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
    float wide = 0;
    bool strikes = rules.isHarmful(id);
    foreach (ref effect; rules.effectsOf(id))
        if (effect.targets.shape == Shape.circle || effect.targets.shape == Shape.ahead || effect.targets.shape == Shape.line)
            wide = max(wide, effect.targets.radius, spell.range);
    foreach (zone; rules.zonesOf(id))
    {
        wide = max(wide, zone.radius);
        strikes = true;
    }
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
        if (wide && near)
            return true;
    }
    return false;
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

/// Something goes on hurting them, or a place on the ground will where they stand.
private bool isBurning(const World world, const ref Unit unit)
{
    return isDangerous(world, unit, 0, unit.body_.position) || unit.auras.any!((ref const aura) => aura.effects.any!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.periodicDamage));
}

private long seenFor(const World world, const ref Unit unit)
{
    long ms;
    foreach (ref aura; unit.auras)
        if (aura.effects.any!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.lost))
            ms = max(ms, (world.now - (aura.ends - aura.length)).count * 1000 / 60);
    return ms;
}
