/// Auras that answer to the spells of the unit they are on.
module engine.game.procs;

import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.modifiers : shareTag;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : map;
import std.array : array;

void runProcs(World world, ref Unit caster, UnitId target, const ref SpellDef spell, ubyte comboPoints) @safe
{
    foreach (aura; caster.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
        {
            if (!shareTag(proc.tags, spell.tags) || proc.harmfulOnly && target == caster.id)
                continue;
            if (world.random.percent(proc.chance + proc.chancePerComboPoint * comboPoints))
                trigger(world, caster, proc.trigger, target);
        }
}
