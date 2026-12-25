/// Ours. An aura that eats the next spell of its unit: the spell does nothing, its price is gone, and whoever laid the aura on is fed.
module engine.game.bite;

import engine.game.auras : removeAura;
import engine.game.channel : heldBy, letGo;
import engine.game.defs;
import engine.game.effects : uninterrupted;
import engine.game.events : AuraEnd;
import engine.game.launch : trigger;
import engine.game.resting : forfeit;
import engine.game.unit;
import engine.game.world : World;

@safe:

/// What a silence would not stop is not eaten, nor is a way to move that needs no wind-up.
private bool tastes(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return spell.flags.has(SpellFlag.silenceable) && (unit.isCasting || !world.rules.displacement(spell.id)) && !uninterrupted(world, unit);
}

/// Whoever ate it, or nobody.
private UnitId feed(World world, ref Unit unit)
{
    foreach (aura; unit.auras.dup)
        foreach (ref row; world.rules.effectsOf(aura.spell))
            if (row.aura == AuraKind.eats)
            {
                removeAura(world, unit, aura.id, AuraEnd.broken, true);
                trigger(world, world.unit(aura.caster), row.triggerSpell, aura.caster);
                return aura.caster;
            }
    return UnitId.init;
}

/// This aura is over without a meal, however it ended. For whoever `hungers` its spell is then away for longer.
package void goHungry(World world, const ref Aura aura)
{
    import engine.core.time : fromMs;
    import engine.game.cast_ : cooldownEnds;
    import engine.game.forms : cooldownKey;
    import engine.game.modifiers : shareTag;
    import std.algorithm : canFind, max;
    if (!world.rules.effectsOf(aura.spell).canFind!((ref row) => row.aura == AuraKind.eats))
        return;
    const spell = world.rules.spell(aura.spell);
    auto caster = &world.unit(aura.caster);
    double more = 0;
    foreach (ref own; caster.auras)
        foreach (ref effect; own.effects)
        {
            const row = world.rules.effect(effect.def);
            if (row.aura == AuraKind.hungers && shareTag(row.affects, spell.tags))
                more += effect.amount;
        }
    if (more > 0)
        caster.cooldowns ~= Cooldown(cooldownKey(spell), max(world.now, cooldownEnds(world, *caster, spell)) + fromMs(cast(uint) more));
}

/// Just before it would begin.
UnitId eat(World world, ref Unit unit, const ref SpellDef spell)
{
    const by = tastes(world, unit, spell) ? feed(world, unit) : UnitId.init;
    if (by)
        forfeit(world, unit, spell);
    return by;
}

/// What runs already when the aura lands. A held spell has been paid for.
void eatRunning(World world, ref Unit unit)
{
    import engine.game.cast_ : stopCast;
    if (unit.isCasting)
    {
        const spell = world.rules.spell(unit.cast_.spell);
        if (const by = eat(world, unit, spell))
            stopCast(world, unit, by);
    }
    else if (const held = heldBy(world, unit.id).spell)
        if (tastes(world, unit, world.rules.spell(held)) && feed(world, unit))
            letGo(world, unit.id);
}
