/// Stored spell uses are independent of charges on auras. No entry means a full store.
module engine.game.uses;

import engine.core.time : fromMs, Tick;
import engine.game.defs : SpellDef, SpellId;
import engine.game.unit : Stored, Unit;
import engine.game.world : World;

Stored stored(const ref Unit unit, const ref SpellDef spell) @safe
{
    return unit.uses.get(spell.id, Stored(spell.maxUses));
}

void spendUse(World world, ref Unit unit, const ref SpellDef spell) @safe
{
    if (!spell.maxUses)
        return;
    auto left = stored(unit, spell);
    assert(left.count);
    if (left.count == spell.maxUses)
        left.next = world.now + fromMs(spell.rechargeMs);
    --left.count;
    unit.uses[spell.id] = left;
}

/// An extra use leaves a running timer alone unless it fills the store.
void restoreUse(ref Unit unit, const ref SpellDef spell) @safe
{
    if (auto left = spell.id in unit.uses)
        if (left.count < spell.maxUses && ++left.count == spell.maxUses)
            left.next = Tick.init;
}

/// Before this tick's commands, like an ordinary cooldown ending now.
void recharge(World world, ref Unit unit) @safe
{
    foreach (id, ref left; unit.uses)
        if (left.next.number && left.next <= world.now)
        {
            const spell = world.rules.spell(id);
            left.next = ++left.count == spell.maxUses ? Tick.init : left.next + fromMs(spell.rechargeMs);
        }
}
