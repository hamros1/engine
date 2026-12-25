/// Who has sworn away their defence takes every blow in full, but what the defence does with a blow their body still does, and what luck gives
/// for once goes off by itself. Ours, docs/PLANS.md, section 54.
module engine.game.bareness;

import engine.core.time : fromMs;
import engine.game.auras : useCharges;
import engine.game.buttons : isAny;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.forms : current, isLit;
import engine.game.unit : Unit;
import engine.game.wards : store;
import engine.game.world : World;

@safe:

/// The blow has taken so much health. Back gets what the shield would have sent, and what stores a part of what the shield takes gets this instead. Once in periodMs.
/// A free one comes at any time, after this blow.
void feelBare(World world, ref Unit unit, const ref Hit hit, int lost, ref SpellId[] back)
{
    if (lost <= 0 || hit.periodic || !world.exists(hit.source) || world.unit(hit.source).side == unit.side)
        return;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const row = &world.rules.effect(effect.def);
            if (row.aura != AuraKind.bares)
                continue;
            if (const free = litOf(world, unit, row.affects))
            {
                back ~= free;
                useCharges(world, unit, world.rules.spell(free));
                return;                 // the auras are others now
            }
            if (effect.nextPeriod > world.now)
                continue;
            effect.nextPeriod = world.now + fromMs(row.periodMs);
            foreach (ref button; world.rules.tables.classButtons)
                if (button.class_ == unit.class_ && isAny(world.rules, unit.class_, world.rules.spell(button.spell), row.affects))
                    return answerFor(world, unit, current(world, unit, button.spell), lost, back);
        }
}

/// The form of the closed button that luck has given for once, or none. The body takes it by itself.
private SpellId litOf(const World world, const ref Unit unit, const TagId[] kinds)
{
    foreach (ref button; world.rules.tables.classButtons)
        if (button.class_ == unit.class_ && isAny(world.rules, unit.class_, world.rules.spell(button.spell), kinds))
        {
            const form = current(world, unit, button.spell);
            return isLit(world, unit, form) ? form : SpellId.init;
        }
    return SpellId.init;
}

private void answerFor(World world, ref Unit unit, SpellId defence, int lost, ref SpellId[] back)
{
    foreach (ref row; world.rules.effectsOf(defence))
        if (row.aura == AuraKind.absorb && row.triggerSpell)
            back ~= row.triggerSpell;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const row = &world.rules.effect(effect.def);
            if (row.aura == AuraKind.strikesBack && isAny(world.rules, unit.class_, world.rules.spell(defence), row.affects))
                back ~= row.triggerSpell;
        }
    store(world, unit, unit.id, defence, lost);
}
