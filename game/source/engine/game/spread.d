/// Hand on the old caster's snapshot before death clears the aura list.
module engine.game.spread;

import engine.game.auras : applyAura;
import engine.game.space : distance, isClear, mayHelp;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;

private UnitId nearest(const World world, const ref Unit from, float radius) @safe
{
    UnitId best;
    foreach (ref candidate; world.units)
    {
        if (!mayHelp(from, candidate))
            continue;
        const gap = distance(from, candidate);
        if (gap > radius || gap == radius && best && best.value < candidate.id.value)
            continue;
        if (isClear(world, from, candidate))
        {
            radius = gap;
            best = candidate.id;
        }
    }
    return best;
}

void spread(World world, ref Unit from) @safe
{
    foreach (ref aura; from.auras)
    {
        const spell = world.rules.spell(aura.spell);
        if (spell.spreadRadius > 0)
            if (const next = nearest(world, from, spell.spreadRadius))
                applyAura(world, aura.caster, world.unit(next), spell, aura.effects.dup, 0);
    }
}
