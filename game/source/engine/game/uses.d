/// Stored spell uses are independent of charges on auras. No entry means a full store.
module engine.game.uses;

import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.modifiers : modified;
import engine.game.rules : Rules;
import engine.game.unit : Stored, Unit;
import engine.game.world : World;

@safe:

/// How many the unit can store. Like its stats this is worked out again when an aura comes or goes.
ubyte mostUses(const ref Unit unit, const ref SpellDef spell)
{
    return cast(ubyte)(spell.maxUses + unit.moreUses.get(baseOf(spell), ubyte(0)));
}

ubyte[SpellId] countMoreUses(const Rules rules, const ref Unit unit)
{
    ubyte[SpellId] more;
    foreach (ref spell; rules.tables.spells)
        if (spell.maxUses && spell.tags.length && !spell.formOf)
            if (const extra = cast(ubyte) modified(rules, unit, spell, SpellProperty.maxUses, 0))
                more[spell.id] = extra;
    return more;
}

Stored stored(const ref Unit unit, const ref SpellDef spell)
{
    return unit.uses.get(baseOf(spell), Stored(mostUses(unit, spell)));
}

private Ticks rechargeOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return fromMs(cast(uint) modified(world.rules, unit, spell, SpellProperty.cooldown, spell.rechargeMs));
}

void spendUse(World world, ref Unit unit, const ref SpellDef spell)
{
    if (!spell.maxUses || !spell.takesUses)
        return;
    auto left = stored(unit, spell);
    assert(left.count >= spell.takesUses);
    if (left.count == mostUses(unit, spell))
        left.next = world.now + rechargeOf(world, unit, spell);
    left.count -= spell.takesUses;
    unit.uses[baseOf(spell)] = left;
}

/// An extra use leaves a running timer alone unless it fills the store.
void restoreUse(ref Unit unit, const ref SpellDef spell, uint number = 1)
{
    const most = mostUses(unit, spell);
    if (auto left = baseOf(spell) in unit.uses)
        foreach (_; 0 .. number)
            if (left.count < most && ++left.count == most)
                left.next = Tick.init;
}

/// Whenever it can store fewer than before: nothing is kept above that, and a full store has no timer. What it can store more later comes back one by one.
void limitUses(const Rules rules, ref Unit unit)
{
    foreach (id, ref left; unit.uses)
    {
        const most = mostUses(unit, rules.spell(id));
        if (left.count >= most)
            left = Stored(most);
    }
}

/// Before this tick's commands, like an ordinary cooldown ending now.
void recharge(World world, ref Unit unit)
{
    limitUses(world.rules, unit);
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
