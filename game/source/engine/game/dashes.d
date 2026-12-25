/// What changes where the button for a quick step leads, and how often it can be used. The client works out the same. Ours, docs/PLANS.md, section 54.
module engine.game.dashes;

import engine.core.time : fromMs, Ticks, toMs;
import engine.game.auras : applyAura, hasAura, strongest;
import engine.game.defs;
import engine.game.habits : rowOf;
import engine.game.space : canSee, distance, isClear, mayAttack;
import engine.game.unit : AuraEffect, Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : max;

@safe:

/// Near enough to step behind, or further away if they show what they have left.
bool isBeside(const World world, const ref Unit unit, UnitId target, const ref SpellEffectDef row)
{
    if (!target || !world.exists(target))
        return false;
    const other = &world.unit(target);
    const further = hasAura(world, *other, AuraKind.revealed) ? strongest(world, unit, AuraKind.readsFurther) : 0;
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
    SpellEffectDef other = {id: own.id, spell: own.spell, kind: own.kind, direction: own.direction, travelSpeed: own.travelSpeed, travelDistance: max(least, yards),
        travelStart: own.travelStart, fromAir: own.fromAir, travelWaitMs: own.travelWaitMs};
    other.targets = own.targets;
    auto path = new SpellEffectDef;
    *path = other;
    return path;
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
