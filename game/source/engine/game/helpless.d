/// Who can do nothing at all. A stun keeps its unit from acting whatever happens to it. Whoever is `lost` is as helpless, but it is no stun: no great
/// blow finds an opening, and what may be used in a stun may not be used here unless it ends it. What ends it early is up to the spell, see auraBreaks.
/// Somebody who is also `shutOut` is out of the fight: nothing that others do reaches them, for good or ill, but what takes auras away.
module engine.game.helpless;

import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : canFind;

@safe:

/// Does an aura of this kind take everything from its unit: steps, turning, blows, casts?
bool isHelpless(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.stun || kind == AuraKind.lost;
}

bool isHelpless(const World world, const ref Unit unit)
{
    return hasAura(world, unit, AuraKind.stun) || hasAura(world, unit, AuraKind.lost);
}

/// WoW's Cyclone 33786 has aura 39 for all schools, and aura 118 with -100% for healing. Both are this one here.
bool isShutOut(const World world, const ref Unit unit)
{
    return hasAura(world, unit, AuraKind.shutOut);
}

/// Can the unit use this in spite of what keeps it helpless? As in TrinityCore and AzerothCore (Spell::CheckCasterAuras), WoW's flag for use in a stun
/// is for stuns alone. Of what bears that flag, only what frees from the other kind works there.
bool worksHelpless(const World world, const ref Unit unit, const ref SpellDef spell)
{
    if (!isHelpless(world, unit))
        return true;
    return spell.flags.has(SpellFlag.usableWhileStunned) && (!hasAura(world, unit, AuraKind.lost) || frees(world.rules, spell.id, Mechanic.lost));
}

/// Does this spell take such auras away?
bool frees(const Rules rules, SpellId spell, Mechanic mechanic) pure
{
    return rules.effectsOf(spell).canFind!((ref const row) => row.kind == EffectKind.removeMechanics && row.mechanics.has(mechanic));
}

/// Does this spell take harm off a friend one by one? That reaches somebody who is shut out.
bool cleanses(const Rules rules, SpellId spell) pure
{
    return rules.effectsOf(spell).canFind!((ref const row) => row.kind == EffectKind.dispel);
}
