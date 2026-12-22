/// Ours. Bleeding that comes out at once.
module engine.game.wounds;

import engine.core.time : fromMs;
import engine.game.auras : removeAura;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : AuraEnd, Outcome;
import engine.game.launch : trigger;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any;

@safe:

private bool bleeds(const World world, const ref Aura aura, UnitId from)
{
    return aura.caster == from && world.rules.spell(aura.spell).mechanic == Mechanic.bleed;
}

bool bleedsFrom(const World world, UnitId from, const ref Unit unit)
{
    return unit.auras.any!((ref aura) => bleeds(world, aura, from));
}

/// All the ticks that are still to come, in one blow. Each was worked out when the wound was made.
void bleedOut(World world, ref Unit caster, ref Unit target, const ref SpellDef spell, Outcome outcome, double percent)
{
    double sum = 0;
    uint[] over;
    foreach (ref aura; target.auras)
        if (bleeds(world, aura, caster.id))
        {
            over ~= aura.id;
            foreach (ref effect; aura.effects)
            {
                const def = world.rules.effect(effect.def);
                if (def.aura == AuraKind.periodicDamage && effect.nextPeriod <= aura.ends)
                    sum += effect.amount * (1 + (aura.ends - effect.nextPeriod).count / fromMs(def.periodMs).count);
            }
        }
    foreach (id; over)
        removeAura(world, target, id, AuraEnd.removed);
    if (!over.length)
        return;
    Hit hit = {source: caster.id, target: target.id, spell: spell.id, schools: spell.schools, defense: spell.defense, outcome: outcome,
        amount: sum * percent / 100, ignoresArmour: true};
    apply(world, hit);
}

/// The unit has just leapt or dashed by itself.
void openWounds(World world, ref Unit mover)
{
    foreach (aura; mover.auras.dup)
        if (mover.alive && world.unit(aura.caster).side != mover.side && bleeds(world, aura, aura.caster))
            foreach (own; world.unit(aura.caster).auras.dup)
                foreach (ref row; world.rules.effectsOf(own.spell))
                    if (row.aura == AuraKind.opensWounds && bleedsFrom(world, aura.caster, mover))
                        trigger(world, world.unit(aura.caster), row.triggerSpell, mover.id);
}
