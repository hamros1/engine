/// Auras that answer to what the unit they are on does.
module engine.game.procs;

import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.modifiers : shareTag;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : map;
import std.array : array;

/// A spell landed. One that was itself triggered sets off only what asks for it.
void runSpellProcs(World world, ref Unit caster, UnitId target, const ref SpellDef spell, ubyte comboPoints,
    bool triggered) @safe
{
    foreach (aura; caster.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
        {
            if (!proc.on.has(ProcOn.spell) || !shareTag(proc.tags, spell.tags) || triggered && !proc.fromTriggered
                || proc.harmfulOnly && target == caster.id)
                continue;
            if (world.random.percent(proc.chance + proc.chancePerComboPoint * comboPoints))
                trigger(world, caster, proc.trigger, target);
        }
}

/// A weapon landed, by itself or through an ability.
void runHandProcs(World world, ref Unit attacker, UnitId victim, Hand hand) @safe
{
    const weapon = world.rules.weapon(attacker.class_, hand);
    if (weapon.length == 0)
        return;
    foreach (aura; attacker.auras.map!(aura => aura.spell).array)
        foreach (ref proc; world.rules.procsOf(aura))
            if (proc.on.has(hand == Hand.main ? ProcOn.mainHand : ProcOn.offHand)
                && world.random.percent(handChance(proc, weapon[0])))
                trigger(world, attacker, proc.trigger, victim);
}

/// In percent. A slow weapon lands less often, so each hit counts for more.
double handChance(const ref SpellProcDef proc, const ref WeaponDef weapon) pure nothrow @nogc @safe
{
    return proc.perMinute > 0 ? proc.perMinute * weapon.speedMs / 60_000 * 100 : proc.chance;
}
