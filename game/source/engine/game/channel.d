/// What lasts only under a condition: a spell that its caster holds on somebody, WoW's channel, and a shield that ends when an enemy comes near.
/// The aura is the whole state, so a client that knows the auras knows the channel too.
module engine.game.channel;

import engine.game.auras : hasAura, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.helpless : isHelpless;
import engine.game.space;
import engine.game.unit;
import engine.game.world : World;

@safe:

private enum float slack = 5;       /// ours, yards beyond its range before a held spell tears

/// What this unit holds now, and on whom.
struct Held
{
    SpellId spell;
    UnitId target;
    uint aura;
}

Held heldBy(const World world, UnitId caster)
{
    foreach (ref unit; world.units)
        foreach (ref aura; unit.auras)
            if (!unit.gone && aura.caster == caster && world.rules.spell(aura.spell).flags.has(SpellFlag.channelled))
                return Held(aura.spell, unit.id, aura.id);
    return Held.init;
}

void letGo(World world, UnitId caster)
{
    const held = heldBy(world, caster);
    if (held.spell)
        removeAuras(world, world.unit(held.target), AuraEnd.removed, (const ref aura) => aura.id == held.aura);
}

/// After everybody has moved and begun what they begin.
void updateHeld(World world, ref Unit unit)
{
    if (const held = heldBy(world, unit.id).spell)
    {
        const spell = world.rules.spell(held);
        const target = &world.unit(heldBy(world, unit.id).target);
        // Ours: whoever may walk while holding must keep looking there.
        const slipped = spell.castBreaks.has(CastBreak.move) ? isMoving(world, unit) || unit.tookOff || unit.travelled
            : spell.flags.has(SpellFlag.facesTarget) && !faces(unit, *target, world.rules.combat.castArc);
        if (!unit.alive || !target.alive || unit.isCasting || slipped
            || isHelpless(world, unit) || hasAura(world, unit, AuraKind.pacifySilence)
            || hasAura(world, unit, AuraKind.silence) && spell.flags.has(SpellFlag.silenceable)
            || !canSee(world, unit, *target) || !isClear(world, unit, *target)
            || distance(unit, *target) > rangeOf(world, unit, spell) + 2 * world.rules.combat.combatReach + world.rules.moreReach(target.class_) + slack)
            letGo(world, unit.id);
    }
    bool touched;
    foreach (ref other; world.units)
        touched |= mayAttack(unit, other) && inMeleeReach(world, unit, other) && isClear(world, unit, other);
    if (touched)
        removeAuras(world, unit, AuraEnd.broken, (const ref aura) => world.rules.spell(aura.spell).flags.has(SpellFlag.endsWhenTouched));
}
