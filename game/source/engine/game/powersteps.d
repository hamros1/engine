/// Ours. What a class's power does to its unit by itself. Heat makes it faster step by step, and then too hot.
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
    const power = world.rules.class_(unit.class_).power;
    if (!unit.alive || !world.rules.tables.powerSteps.any!(row => row.power == power))
        return;
    const whole = unit.powers[power].whole;
    SpellId spell;
    uint from;
    bool empties;
    foreach (ref row; world.rules.tables.powerSteps)
        if (row.power == power && whole >= row.from && row.from >= from)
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
        && world.rules.tables.powerSteps.any!(row => row.spell == aura.spell && row.power == power && !row.empties));
    if (spell && !unit.auras.any!(aura => aura.spell == spell))
        trigger(world, unit, spell, unit.id);
}
