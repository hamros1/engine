/// Ours. What a class's power does to its unit by itself. Heat makes it faster step by step, and then too hot. A step that has a time of its own is an
/// alarm: what its aura leaves behind when it runs out is in spell_procs, and whoever spends the power before that gets away.
module engine.game.powersteps;

import engine.game.auras : removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.launch : trigger;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any;

@safe:

/// After all that adds to the power, and before it falls by itself.
void updatePowerSteps(World world, ref Unit unit)
{
    const steps = world.rules.stepsOf(unit.class_);
    if (!unit.alive || !steps.length)
        return;
    const power = steps[0].power;
    const whole = unit.powers[power].whole;
    SpellId spell;
    uint from;
    bool empties;
    foreach (ref row; steps)
        if (whole >= row.from && row.from >= from && (!row.fromWounds || unit.powers[power].wounds > unit.powers[power].deeds))
        {
            spell = row.spell;
            from = row.from;
            empties = row.empties;
        }
    if (empties)
    {
        unit.powers[power] = PowerPool.init;
        trigger(world, unit, spell, unit.id);
        spell = SpellId.init;
    }
    removeAuras(world, unit, AuraEnd.removed, (const ref aura) => aura.spell != spell
        && steps.any!(row => row.spell == aura.spell && !row.empties));
    if (spell && !unit.auras.any!(aura => aura.spell == spell))
        trigger(world, unit, spell, unit.id);
}
