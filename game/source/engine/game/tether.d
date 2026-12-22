/// Ours. An aura that ties its unit to whoever laid it on, or bites into it. It snaps when the two are too far apart.
module engine.game.tether;

import engine.game.auras : removeAura;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.launch : trigger;
import engine.game.space : distance;
import engine.game.unit;
import engine.game.world : World;

@safe:

/// The row that ties, or null.
const(SpellEffectDef)* tetherOf(const World world, SpellId spell) pure
{
    const rows = world.rules.effectsOf(spell);
    foreach (i; 0 .. rows.length)
        if (rows[i].aura == AuraKind.tether || rows[i].aura == AuraKind.eats)
            return &rows[i];
    return null;
}

/// After everybody has moved, whoever of the two did it and however. Nobody holds the other end once the caster is dead.
void updateTethers(World world, ref Unit unit)
{
    import engine.game.bite : eatRunning;
    foreach (aura; unit.auras.dup)
    {
        const row = tetherOf(world, aura.spell);
        if (!row)
            continue;
        auto caster = &world.unit(aura.caster);
        if (!caster.alive)
            removeAura(world, unit, aura.id, AuraEnd.removed);
        else if (unit.alive && distance(*caster, unit) > row.snapsAt)
        {
            removeAura(world, unit, aura.id, AuraEnd.broken);
            if (row.aura == AuraKind.tether && row.triggerSpell)
                trigger(world, *caster, row.triggerSpell, unit.id);
        }
    }
    if (unit.alive)
        eatRunning(world, unit);
}
