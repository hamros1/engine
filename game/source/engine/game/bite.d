/// Ours. An aura that eats the next spell of its unit: the spell does nothing, its price is gone, and whoever laid the aura on is fed.
module engine.game.bite;

import engine.game.auras : removeAura;
import engine.game.channel : heldBy, letGo;
import engine.game.defs;
import engine.game.effects : uninterrupted;
import engine.game.events : AuraEnd;
import engine.game.hit : isSure;
import engine.game.launch : forfeit, trigger;
import engine.game.unit;
import engine.game.world : World;

@safe:

/// What a silence would not stop is not eaten, nor is a way to move that needs no wind-up.
private bool tastes(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return spell.flags.has(SpellFlag.silenceable) && (unit.isCasting || !world.rules.displacement(spell.id)) && !uninterrupted(world, unit) && !isSure(world, unit, spell);
}

/// Whoever ate it, or nobody.
private UnitId feed(World world, ref Unit unit)
{
    foreach (aura; unit.auras.dup)
        foreach (ref row; world.rules.effectsOf(aura.spell))
            if (row.aura == AuraKind.eats)
            {
                removeAura(world, unit, aura.id, AuraEnd.broken);
                trigger(world, world.unit(aura.caster), row.triggerSpell, aura.caster);
                return aura.caster;
            }
    return UnitId.init;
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
