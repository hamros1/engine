/// Marks (ours): an aura that each caster stacks up on an enemy, and that other spells use up. More of them make those spells stronger.
module engine.game.marks;

import engine.game.auras : removeAura;
import engine.game.defs;
import engine.game.events : AuraApplied, AuraEnd;
import engine.game.powers : gain;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, min;

@safe:

private bool isMark(const World world, const ref Aura aura) => aura.effects.any!((ref e) => world.rules.effect(e.def).aura == AuraKind.mark);

/// How many marks of this caster are on the unit.
ubyte marksOn(const World world, UnitId caster, const ref Unit unit)
{
    foreach (ref aura; unit.auras)
        if (aura.caster == caster && isMark(world, aura))
            return aura.stacks;
    return 0;
}

/// What a spell counts now: combo points of a finisher, or marks on its target.
ubyte pointsFor(const World world, const ref Unit caster, const ref SpellDef spell, UnitId target)
{
    if (spell.flags.has(SpellFlag.finisher))
        return caster.comboPoints;
    if (!spell.marks || !world.exists(target))
        return 0;
    return min(spell.marks, marksOn(world, caster.id, world.unit(target)));
}

/// Takes marks off, and pays the caster for each. What is left goes on as long as before, and hurts by that much less.
void spendMarks(World world, ref Unit caster, ref Unit unit, const ref SpellDef spell, ubyte count)
{
    foreach (ref aura; unit.auras)
        if (aura.caster == caster.id && isMark(world, aura))
        {
            const left = cast(ubyte)(aura.stacks - count);
            if (!left)
                removeAura(world, unit, aura.id, AuraEnd.removed);
            else
            {
                foreach (ref effect; aura.effects)
                    effect.amount = effect.amount * left / aura.stacks;
                aura.stacks = left;
                aura.series = 0;
                aura.id = ++world.lastAuraId;       // so that everybody is told
                world.emit(AuraApplied(unit.id, caster.id, aura.spell));
            }
            break;
        }
    gain(world, caster, spell.power, spell.gainsPerMark * count);
}
