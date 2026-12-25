/// Who should have fallen, and burns on for a moment. Ours, docs/PLANS.md, section 54.
module engine.game.candle;

import engine.game.auras : applyAura, hasAura, removeAuras;
import engine.game.damage : fall;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.habits : rowOfKind;
import engine.game.unit : Aura, AuraEffect, Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : any, max;

@safe:

/// The blow of this enemy has taken the last health. Once since the unit stood up, which it does anew in every round.
bool burnsOn(World world, ref Unit unit, UnitId by)
{
    if (hasAura(world, unit, AuraKind.burnsDown))
    {
        unit.health = 1;
        return true;
    }
    const passive = rowOfKind(world.rules, unit, AuraKind.outlives);
    if (!passive.row || unit.spent)
        return false;
    unit.health = 1;
    works(world, unit.id, passive.from, unit.id);
    unit.spent = true;
    const flame = passive.row.triggerSpell;
    AuraEffect[] effects;
    foreach (ref row; world.rules.effectsOf(flame))
        effects ~= AuraEffect(row.id, row.min);
    applyAura(world, unit.id, unit, world.rules.spell(flame), effects, 0);
    foreach (ref aura; unit.auras)
        if (aura.spell == flame && by && world.exists(by))
            aura.caster = by;               // it is their kill, if it comes to that
    return true;
}

/// Its time is over, and no enemy has fallen.
void goesOut(World world, ref Unit unit, const ref Aura aura)
{
    if (!unit.alive || !aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.burnsDown))
        return;
    unit.health = 0;
    fall(world, unit, aura.caster);
}

/// Somebody has fallen. Whoever burns on against them stays, with a part of all health.
void relight(World world, const ref Unit fallen)
{
    foreach (ref unit; world.units)
    {
        if (!unit.alive || unit.gone || unit.side == fallen.side || !hasAura(world, unit, AuraKind.burnsDown))
            continue;
        const share = rowOfKind(world.rules, unit, AuraKind.outlives);
        removeAuras(world, unit, AuraEnd.removed, (const ref aura) => aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.burnsDown));
        unit.health = max(1, cast(int)(unit.stat(Stat.maxHealth) * (share.row ? share.row.min : 0) / 100));
    }
}
