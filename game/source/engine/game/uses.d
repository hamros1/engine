/// Stored spell uses are independent of charges on auras. No entry means a full store.
module engine.game.uses;

import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs;
import engine.game.modifiers : modified;
import engine.game.rules : Rules;
import engine.game.unit : Stored, Unit;
import engine.game.world : World;

@safe:

/// How many the unit can store. Like its stats this is worked out again when an aura comes or goes.
ubyte mostUses(const ref Unit unit, const ref SpellDef spell)
{
    return cast(ubyte)(spell.maxUses + unit.moreUses.get(spell.id, ubyte(0)));
}

ubyte[SpellId] countMoreUses(const Rules rules, const ref Unit unit)
{
    ubyte[SpellId] more;
    foreach (ref spell; rules.tables.spells)
        if (spell.maxUses && spell.tags.length)
            if (const extra = cast(ubyte) modified(rules, unit, spell, SpellProperty.maxUses, 0))
                more[spell.id] = extra;
    return more;
}

Stored stored(const ref Unit unit, const ref SpellDef spell)
{
    return unit.uses.get(spell.id, Stored(mostUses(unit, spell)));
}

private Ticks rechargeOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return fromMs(cast(uint) modified(world.rules, unit, spell, SpellProperty.cooldown, spell.rechargeMs));
}

void spendUse(World world, ref Unit unit, const ref SpellDef spell)
{
    if (!spell.maxUses)
        return;
    auto left = stored(unit, spell);
    assert(left.count);
    if (left.count == mostUses(unit, spell))
        left.next = world.now + rechargeOf(world, unit, spell);
    --left.count;
    unit.uses[spell.id] = left;
}

/// An extra use leaves a running timer alone unless it fills the store.
void restoreUse(ref Unit unit, const ref SpellDef spell)
{
    const most = mostUses(unit, spell);
    if (auto left = spell.id in unit.uses)
        if (left.count < most && ++left.count == most)
            left.next = Tick.init;
}

/// Before this tick's commands, like an ordinary cooldown ending now.
void recharge(World world, ref Unit unit)
{
    foreach (id, ref left; unit.uses)
    {
        const spell = world.rules.spell(id);
        const most = mostUses(unit, spell);
        if (left.next.number && left.next <= world.now)
            left.next = ++left.count == most ? Tick.init : left.next + rechargeOf(world, unit, spell);
        else if (!left.next.number && left.count < most)
            left.next = world.now + rechargeOf(world, unit, spell);       // there is room for more than before
    }
}
