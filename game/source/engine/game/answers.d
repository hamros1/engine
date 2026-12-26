/// Something that a unit does sets something off because of what it wears. Ours, docs/PLANS.md, section 54.
module engine.game.answers;

import engine.game.buttons : isAny;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.launch : trigger;
import engine.game.spirits : wearsBoth;
import engine.game.unit : Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;

@safe:

/// The moments: a button goes off, or is only a feint, its second half lands, it ends a stun, a stun takes hold, somebody breaks out of what held them.
/// Other is whom that happens to. A row without tags is for every spell.
void answer(World world, ref Unit unit, Moment moment, const ref SpellDef spell, UnitId other)
{
    foreach (aura; unit.auras.dup)
        foreach (ref effect; aura.effects)
        {
            const row = &world.rules.effect(effect.def);
            if (row.aura != AuraKind.answers || row.moment != moment || row.affects.length && !isAny(world.rules, unit.class_, spell, row.affects))
                continue;
            works(world, other ? other : unit.id, aura.spell, unit.id);
            trigger(world, unit, row.triggerSpell, other);
        }
    foreach (ref pair; world.rules.tables.resonances)
        if (pair.moment == moment && wearsBoth(unit, pair))
        {
            works(world, other ? other : unit.id, pair.spell, unit.id);         // from then on the player knows its name
            trigger(world, unit, pair.spell, other);
        }
}

/// Does this end what held somebody before its time?
bool isEscape(AuraEnd reason) pure nothrow @nogc
{
    return reason == AuraEnd.removed || reason == AuraEnd.broken;
}

bool isControl(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.stun || kind == AuraKind.root || kind == AuraKind.pacifySilence;
}
