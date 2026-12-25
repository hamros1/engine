/// What changes where the button for a quick step leads, and how often it can be used. The client works out the same. Ours, docs/PLANS.md, section 54.
module engine.game.dashes;

import engine.core.time : fromMs, Ticks, toMs;
import engine.game.auras : applyAura, strongest;
import engine.game.defs;
import engine.game.habits : rowOf, showsAll;
import engine.game.space : canSee, distance, isClear, mayAttack;
import engine.game.unit : AuraEffect, Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : max;

@safe:

/// Near enough to step behind, or further away if they show all their cooldowns.
bool isBeside(const World world, const ref Unit unit, UnitId target, const ref SpellEffectDef row)
{
    if (!target || !world.exists(target))
        return false;
    const other = &world.unit(target);
    const further = showsAll(world, *other) ? strongest(world, unit, AuraKind.readsFurther) : 0;
    return mayAttack(unit, *other) && canSee(world, unit, *other) && isClear(world, unit, *other)
        && distance(unit, *other) <= max(row.within, further) + 2 * world.rules.combat.combatReach;
}

/// Does the unit wear what can lead this button behind an enemy? Then its use names a direction and may name an enemy too.
bool mayStepBehind(const World world, const ref Unit unit, SpellId id)
{
    return world.rules.exists(id) && rowOf(world.rules, unit, AuraKind.stepsBehind, world.rules.spell(id)).row !is null;
}

/// The same path over another distance.
const(SpellEffectDef)* overYards(const ref SpellEffectDef own, float yards)
{
    enum float least = 2;       // ours: less is no step
    auto path = copyOf(own);
    path.travelDistance = max(least, yards);
    return path;
}

/// The button's own path with everything that belongs to it, but where this row leads it, and as fast.
const(SpellEffectDef)* ledBy(const ref SpellEffectDef own, const ref SpellEffectDef row)
{
    auto path = copyOf(own);
    path.id = row.id;
    path.spell = row.spell;
    path.aura = row.aura;
    path.direction = row.direction;
    path.within = row.within;
    path.travelSpeed = row.travelSpeed;
    path.travelDistance = row.travelDistance;
    return path;
}

/// Every column, also one that is added later.
private SpellEffectDef* copyOf(const ref SpellEffectDef row)
{
    auto copy = new SpellEffectDef;
    foreach (i, ref field; copy.tupleof)
        static if (is(typeof(field) : const(T)[], T))
            field = row.tupleof[i].dup;
        else
            field = row.tupleof[i];
    return copy;
}

/// Two uses, and each is back after the whole time. An aura says that one is away, for as long as that takes. True if the button is not away itself.
bool goesTwice(World world, ref Unit unit, const ref SpellDef spell, uint restsMs, out uint waitsMs)
{
    const twice = rowOf(world.rules, unit, AuraKind.twice, spell);
    if (!twice.row)
        return false;
    works(world, unit.id, twice.from, unit.id);
    const now = world.now;
    const rests = fromMs(restsMs);
    foreach (ref aura; unit.auras)
        if (aura.spell == twice.row.triggerSpell)
        {
            waitsMs = toMs(aura.ends - now);
            aura.ends = aura.ends + rests;
            aura.length = aura.ends - now;
            return true;
        }
    AuraEffect[] effects;
    foreach (ref row; world.rules.effectsOf(twice.row.triggerSpell))
        effects ~= AuraEffect(row.id, row.min);
    applyAura(world, unit.id, unit, world.rules.spell(twice.row.triggerSpell), effects, 0);
    foreach (ref aura; unit.auras)
        if (aura.spell == twice.row.triggerSpell)
        {
            aura.ends = now + rests;
            aura.length = rests;
        }
    return true;
}
