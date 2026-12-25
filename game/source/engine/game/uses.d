/// Stored spell uses are independent of charges on auras. No entry means a full store.
module engine.game.uses;

import engine.core.time : fromMs, Tick, Ticks, toMs;
import engine.game.defs;
import engine.game.forms : baseOf, cooldownKey;
import engine.game.modifiers : modified;
import engine.game.rules : Rules;
import engine.game.unit : Stored, Unit;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : max;

@safe:

/// How many the unit can store, at least one. Like its stats this is worked out again when an aura comes or goes.
ubyte mostUses(const ref Unit unit, const ref SpellDef spell)
{
    return spell.maxUses ? cast(ubyte) max(1, spell.maxUses + unit.moreUses.get(baseOf(spell), byte(0))) : ubyte(0);
}

byte[SpellId] countMoreUses(const Rules rules, const ref Unit unit)
{
    byte[SpellId] more;
    foreach (ref spell; rules.tables.spells)
        if (spell.maxUses && !spell.formOf)
            if (const extra = cast(byte) modified(rules, unit, spell, SpellProperty.maxUses, 0))
                more[spell.id] = extra;
    return more;
}

/// Those that come back together, and how long that takes.
Ticks[SpellId] countTogether(const Rules rules, const ref Unit unit)
{
    import engine.game.habits : habitOf;
    Ticks[SpellId] all;
    foreach (ref spell; rules.tables.spells)
        if (spell.maxUses && !spell.formOf)
        {
            const habit = habitOf(rules, unit, AuraKind.returnsTogether, spell);
            if (habit.there)
                all[spell.id] = habit.time;
        }
    return all;
}

Stored stored(const ref Unit unit, const ref SpellDef spell)
{
    return unit.uses.get(baseOf(spell), Stored(mostUses(unit, spell)));
}

/// Until the next use is back, or all of them if they come back together. What changes a cooldown changes both.
Ticks rechargeOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    const together = baseOf(spell) in unit.together;
    return fromMs(cast(uint) max(0, modified(world.rules, unit, spell, SpellProperty.cooldown, together ? toMs(*together) : spell.rechargeMs)));
}

void spendUse(World world, ref Unit unit, const ref SpellDef spell)
{
    if (!spell.maxUses || !spell.takesUses)
        return;
    auto left = stored(unit, spell);
    assert(left.count >= spell.takesUses);
    if (left.count == mostUses(unit, spell) || baseOf(spell) in unit.together)      // and then each one makes it wait anew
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
    import engine.game.habits : habitOf;

    limitUses(world.rules, unit);
    foreach (id, ref left; unit.uses)
    {
        const spell = world.rules.spell(id);
        const most = mostUses(unit, spell);
        if (left.next.number && left.next <= world.now)
        {
            if (id in unit.together)
                works(world, unit.id, habitOf(world.rules, unit, AuraKind.returnsTogether, spell).from, unit.id);
            left.count = id in unit.together ? most : cast(ubyte)(left.count + 1);
            left.next = left.count == most ? Tick.init : left.next + rechargeOf(world, unit, spell);
        }
        else if (!left.next.number && left.count < most)
            left.next = world.now + rechargeOf(world, unit, spell);       // there is room for more than before
    }
}

/// As if it had not been used, but for what it did. Marks stay used up.
void giveBack(World world, ref Unit unit, const ref SpellDef spell, int cost)
{
    import engine.game.powers : gain;
    foreach (ref entry; unit.cooldowns)
        if (entry.spell == cooldownKey(spell))
            entry.ends = world.now;
    if (spell.globalCooldownMs)
        unit.globalCooldownEnds = world.now;
    if (spell.maxUses)
        restoreUse(unit, spell, spell.takesUses);
    if (cost)
        gain(world, unit, spell.power, cost);
}
