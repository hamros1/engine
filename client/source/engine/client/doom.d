/// How much of somebody's health is already lost, although it is still there: the lines that will open on them. Ours.
module engine.client.doom;

import engine.game.amounts : amountRange;
import engine.core.flags : Flags;
import engine.game.defs;
import engine.game.hit : hasWeakPoint;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : min;

/// A share of all its health. What the caster's Force adds is known only to the caster's own client: for everybody else it is a little less.
float doomOf(const World world, const ref Unit unit) @safe
{
    double lost = 0;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.gathers && world.exists(aura.caster) && world.unit(aura.caster).alive)    // the dead open nothing, as with Living Bomb
                foreach (ref proc; world.rules.procsOf(aura.spell))
                    if (proc.on.has(ProcOn.expired))
                        foreach (ref blow; world.rules.effectsOf(proc.trigger))
                            if (blow.kind == EffectKind.schoolDamage)
                            {
                                const spell = world.rules.spell(proc.trigger);
                                lost += amountRange(world.rules, world.unit(aura.caster), spell, blow, aura.stacks, Flags!TargetState.init).low
                                    * (spell.openFactor && hasWeakPoint(world, world.unit(aura.caster), unit, spell) ? spell.openFactor : 1);
                            }
    return cast(float) min(1.0, lost / unit.stat(Stat.maxHealth));
}
