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
import std.algorithm : any, filter, map, max;
import std.array : array;

@safe:

/// The blow of this enemy has taken the last health. Once a round, also for whoever comes back or is raised in it.
bool burnsOn(World world, ref Unit unit, UnitId by)
{
    if (isBurning(world, unit))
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

private bool isBurning(const World world, const ref Unit unit)
{
    return unit.guttered || hasAura(world, unit, AuraKind.burnsDown);
}

/// Its time is over. An enemy can still fall in this step, whoever's turn comes first.
void goesOut(World world, ref Unit unit, const ref Aura aura)
{
    if (!unit.alive || !aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.burnsDown))
        return;
    unit.guttered = true;
    unit.snuffer = aura.caster;
}

/// The last thing in a step: whose flame has gone out in it, and no enemy has fallen. All at once, so two of them do not save each other.
void snuffOut(World world)
{
    const over = world.units.filter!((ref const unit) => unit.guttered && unit.alive && !unit.gone).map!((ref const unit) => unit.id).array;
    foreach (id; over)
    {
        world.unit(id).guttered = false;
        world.unit(id).health = 0;
    }
    foreach (id; over)
        fall(world, world.unit(id), world.unit(id).snuffer);
}

/// Somebody has fallen. Whoever burns on against them stays, with a part of all health.
void relight(World world, const ref Unit fallen)
{
    foreach (ref unit; world.units)
    {
        if (!unit.alive || unit.gone || unit.side == fallen.side || !isBurning(world, unit))
            continue;
        unit.guttered = false;
        const share = rowOfKind(world.rules, unit, AuraKind.outlives);
        removeAuras(world, unit, AuraEnd.removed, (const ref aura) => aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.burnsDown));
        unit.health = max(1, cast(int)(unit.stat(Stat.maxHealth) * (share.row ? share.row.min : 0) / 100));
    }
}
