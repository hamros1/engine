/// Ours. Auras that wait for something: one gathers the blows of its caster, and two forbid their unit something and punish it when it is done.
/// After Execution Sentence of later versions, which also gathers first and falls later.
module engine.game.verdicts;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs;
import engine.game.auras : removeAura;
import engine.game.defs;
import engine.game.events : AuraApplied, AuraEnd;
import engine.game.modifiers : shareTag;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max;

@safe:

/// So soon after it began that nothing counts yet.
bool isFresh(const World world, const ref Aura aura)
{
    if (aura.length.count)
        foreach (ref effect; aura.effects)
            if (world.now < aura.ends - aura.length + fromMs(world.rules.effect(effect.def).graceMs))
                return true;
    return false;
}

/// This spell of the caster has landed on the unit: one stack more, and it ends no later for it.
void gather(World world, UnitId caster, ref Unit unit, const ref SpellDef spell)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.gathers || aura.caster != caster || !shareTag(def.affects, spell.tags) || aura.stacks >= world.rules.spell(aura.spell).maxStacks)
                continue;
            aura.stacks++;
            aura.id = ++world.lastAuraId;       // so that everybody is told
            world.emit(AuraApplied(unit.id, caster, aura.spell));
            return;
        }
}

/// Its own way in this step, also with a leap of its own. Whoever is thrown or pulled by somebody else does nothing.
void stepped(const World world, ref Unit unit, Vec3 from)
{
    if (!unit.forcedStep || unit.thrown.by == unit.id)
        went(world, unit, from);
}

/// It has come here from there by itself, on foot or at once.
void went(const World world, ref Unit unit, Vec3 from)
{
    const way = unit.body_.position - from;
    spend(world, unit, AuraKind.noSteps, length(Vec3(way.x, way.y, 0)));
}

/// It uses an ability, or begins to.
void acted(const World world, ref Unit unit)
{
    spend(world, unit, AuraKind.noUse, 1);
}

private void spend(const World world, ref Unit unit, AuraKind kind, double much)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == kind && !isFresh(world, aura))
                effect.amount -= much;
}

/// Whoever has done what was forbidden pays for it: the marks go off with triggerSpell, and are gone.
void updateVerdicts(World world, ref Unit unit)
{
    import engine.game.launch : trigger;
    import engine.game.marks : pointsFor, spendMarks;

    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.noSteps && def.aura != AuraKind.noUse || effect.amount > 0)
                continue;
            const by = aura.caster;
            removeAura(world, unit, aura.id, AuraEnd.broken);
            if (!world.exists(by) || !unit.alive)
                return;
            const spell = world.rules.spell(def.triggerSpell);
            const points = pointsFor(world, world.unit(by), spell, unit.id);
            if (points && trigger(world, world.unit(by), spell.id, unit.id) && unit.alive)
                spendMarks(world, world.unit(by), unit, spell, points);
            return;                 // another one waits for the next step
        }
}

/// Is what the target does now what the row asks for?
bool isDoing(const World world, const ref Unit unit, Doing asked)
{
    import engine.game.space : isMoving;
    final switch (asked)
    {
    case Doing.anything: return true;
    case Doing.moving: return isMoving(world, unit);
    case Doing.standing: return !isMoving(world, unit);
    case Doing.winding: return unit.isCasting;
    }
}
