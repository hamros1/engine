/// What a passive changes about a kind of button besides its numbers: when it strikes, what it takes, whether a stun stops it. Ours, for spirits and
/// vows. docs/PLANS.md, section 54. A row names the buttons by tags, and nothing here knows a spell or a class.
module engine.game.habits;

import engine.core.time : fromMs, Ticks;
import engine.game.buttons : isAny, mainPower;
import engine.game.defs;
import engine.game.modifiers : modified;
import engine.game.powers : spend;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : Impact, Late, World;
import std.algorithm : filter, max, min;
import std.array : array;

@safe:

struct Habit
{
    bool there;
    double amount = 0;
    Ticks time;
}

/// The first of this kind that the unit has for this spell. Two of one kind do not add up.
Habit habitOf(const Rules rules, const ref Unit unit, AuraKind kind, const ref SpellDef spell)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = &rules.effect(effect.def);
            if (def.aura == kind && isAny(rules, unit.class_, spell, def.affects))
                return Habit(true, effect.amount, fromMs(def.periodMs));
        }
    return Habit.init;
}

/// Part of a direct blow comes later. Gives what lands now.
double keepBack(World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell, const ref SpellEffectDef effect, const ref Impact impact, double amount)
{
    const habit = habitOf(world.rules, caster, AuraKind.splits, spell);
    if (!habit.there)
        return amount;
    const later = amount * habit.amount / 100;
    world.lates ~= Late(world.now + habit.time, caster.id, target.id, spell.id, effect.id, impact.outcome, later, impact.critBonus);
    return amount - later;
}

/// It has struck already, so nothing avoids it and no wall stops it. What the target has against damage counts as it is now.
void strikeLate(World world)
{
    import engine.game.effects : strike;
    const now = world.now;
    const due = world.lates.filter!(late => late.at <= now).array;
    if (!due.length)
        return;
    world.lates = world.lates.filter!(late => late.at > now).array;
    foreach (ref late; due)
        if (world.exists(late.caster) && world.exists(late.target) && world.unit(late.target).alive)
            strike(world, world.unit(late.caster), world.unit(late.target), world.rules.spell(late.spell), world.rules.effect(late.effect), late.outcome, late.amount, late.critBonus, false);
}

/// Does this spell of the unit take power from whom it strikes, and give none? Only one that is for enemies: a heal gives what it always gave.
bool robs(const World world, const ref Unit unit, const ref SpellDef spell, Power power)
{
    return power == mainPower(world.rules, unit.class_) && world.rules.isHarmful(spell.id) && habitOf(world.rules, unit, AuraKind.robs, spell).there;
}

/// It has landed. What it takes is the power that the target's ultimate needs, and no more than there is.
void rob(World world, const ref Unit caster, ref Unit target, const ref SpellDef spell)
{
    const power = mainPower(world.rules, target.class_);
    if (world.rules.isHarmful(spell.id))
        spend(world, target, power, min(cast(int) habitOf(world.rules, caster, AuraKind.robs, spell).amount, target.powers[power].whole));
}

/// Its cooldown after a feint, or 0 without one. Whatever is wound up can be made one by a passive.
uint feintOf(const Rules rules, const ref Unit unit, const ref SpellDef spell)
{
    return spell.castMs && !spell.holdMs ? cast(uint) max(0, modified(rules, unit, spell, SpellProperty.feint, spell.feintMs)) : 0;
}

/// Are enemies told when this spell of the unit is ready again? A row without tags means all.
bool isShown(const World world, const ref Unit unit, SpellId id)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = &world.rules.effect(effect.def);
            if (def.aura == AuraKind.revealed && (!def.affects.length || isAny(world.rules, unit.class_, world.rules.spell(id), def.affects)))
                return true;
        }
    return false;
}

/// How long a place of this spell stays.
Ticks staysFor(const World world, const ref Unit owner, const ref SpellZoneDef def)
{
    return fromMs(cast(uint) max(0, modified(world.rules, owner, world.rules.spell(def.spell), SpellProperty.duration, def.durationMs)));
}

package bool needsButtons(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.splits || kind == AuraKind.robs || kind == AuraKind.wakes || kind == AuraKind.returnsTogether;
}

package bool isRight(const ref SpellEffectDef row) pure nothrow @nogc
{
    const isShare = row.min > 0 && row.min < 100, isTimed = row.aura == AuraKind.splits || row.aura == AuraKind.returnsTogether;
    return (isTimed == (row.periodMs > 0)) && (row.aura == AuraKind.robs ? row.min > 0 : row.aura == AuraKind.returnsTogether ? !row.min : isShare);
}
