/// What a passive changes about a kind of button besides its numbers: when it strikes, what it takes, whether a stun stops it. Ours, for spirits and
/// vows. docs/PLANS.md, section 54. A row names the buttons by tags, and nothing here knows a spell or a class.
module engine.game.habits;

import engine.core.flags : Flags;
import engine.core.time : fromMs, Ticks, toMs;
import engine.game.buttons : isAny, mainPower;
import engine.game.defs;
import engine.game.modifiers : modified;
import engine.game.powers : spend;
import engine.game.rules : Rules;
import engine.game.events : Outcome;
import engine.game.space : distance, mayAttack;
import engine.game.unit : Carried, Unit, UnitId;
import engine.game.workings : changedBy, works;
import engine.game.world : Impact, Late, World;
import std.algorithm : any, filter, max, min;
import std.array : array;

@safe:

struct Habit
{
    bool there;
    double amount = 0;
    Ticks time;
    float yards = 0;
    SpellId from;           /// the passive that brings it
}

/// The first of this kind that the unit has for this spell. Two of one kind do not add up.
Habit habitOf(const Rules rules, const ref Unit unit, AuraKind kind, const ref SpellDef spell)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = &rules.effect(effect.def);
            if (def.aura == kind && isAny(rules, unit.class_, spell, def.affects))
                return Habit(true, effect.amount, fromMs(def.periodMs), def.targets.radius, aura.spell);
        }
    return Habit.init;
}

struct Found
{
    const(SpellEffectDef)* row;
    SpellId from;           /// the passive that brings it
}

/// The row of this kind that the unit has for this spell, or none.
Found rowOf(const Rules rules, const ref Unit unit, AuraKind kind, const ref SpellDef spell)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = &rules.effect(effect.def);
            if (def.aura == kind && (!def.affects.length || isAny(rules, unit.class_, spell, def.affects)))
                return Found(def, aura.spell);
        }
    return Found.init;
}

/// The same for what names no button.
Found rowOfKind(const Rules rules, const ref Unit unit, AuraKind kind)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (rules.effect(effect.def).aura == kind)
                return Found(&rules.effect(effect.def), aura.spell);
    return Found.init;
}

/// May what strikes this enemy go on to that one? Not through a wall, and not to somebody whom a blow would wake.
bool goesOn(const World world, const ref Unit caster, const ref Unit from, const ref Unit other)
{
    import engine.game.helpless : isHelpless;
    import engine.game.space : canSee, isClear;
    return mayAttack(caster, other) && canSee(world, caster, other) && isClear(world, from, other)
        && !other.auras.any!((ref const aura) => world.rules.spell(aura.spell).auraBreaks.has(AuraBreak.damage)
            && aura.effects.any!((ref const e) => isHelpless(world.rules.effect(e.def).aura)));
}

/// What waits for the next use of a button, such as Stored Pain, waits on if that use strikes only later: for the first blow that comes of it. Before it is used up.
void carryOver(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.amounts : hasAmount;
    import engine.game.forms : baseOf;
    const rows = world.rules.effectsOf(spell.id);
    if (rows.any!((ref const row) => isDirect(row)) || !rows.any!((ref const row) => row.aura == AuraKind.periodicDamage || row.aura == AuraKind.periodicHeal
        || row.aura == AuraKind.periodicTrigger && hasAmount(world.rules, row.triggerSpell)))
        return;
    double extra = 0;
    foreach (ref aura; caster.auras)
        if (aura.charges)
            extra += modified(world.rules, caster, spell, SpellProperty.damage, 0) - modified(world.rules, caster, spell, SpellProperty.damage, 0, Flags!TargetState.init, aura.spell);
    if (extra > 0)
        caster.carried = Carried(baseOf(spell), extra, world.now + fromMs(spell.durationMs));
}

/// The first blow of that button takes all of it.
double withCarried(const World world, ref Unit caster, SpellId id, double amount)
{
    import engine.game.forms : baseOf;
    const carried = caster.carried;
    if (!carried.amount || world.now > carried.until || baseOf(world.rules.spell(id)) != carried.button && world.rules.partOf(id) != carried.button)
        return amount;
    caster.carried = Carried.init;
    return amount + carried.amount;
}

private bool isDirect(const ref SpellEffectDef row) pure nothrow @nogc
{
    return row.kind == EffectKind.schoolDamage || row.kind == EffectKind.weaponDamage || row.kind == EffectKind.heal || row.aura == AuraKind.absorb;
}

/// Does this button strike somebody, itself or by what it sets off, and not only heal or hurt again and again?
bool strikes(const Rules rules, SpellId id) pure
{
    return rules.effectsOf(id).any!((ref const row) => row.kind == EffectKind.schoolDamage || row.kind == EffectKind.weaponDamage
        || row.aura == AuraKind.periodicTrigger && strikes(rules, row.triggerSpell));
}

/// A direct blow goes to several who stand close together, the same part to each. Gives the part of the target. The others feel only the blow.
double spreadOut(World world, ref Unit caster, const ref Unit target, const ref SpellDef spell, const ref SpellEffectDef effect, const ref Impact impact, double amount)
{
    import engine.game.effects : strike;
    import std.algorithm : sort;
    const wide = rowOf(world.rules, caster, AuraKind.spreads, spell);
    if (!wide.row)
        return amount;
    UnitId[] others;
    foreach (ref other; world.units)
        if (other.id != target.id && distance(target, other) <= wide.row.targets.radius && goesOn(world, caster, target, other))
            others ~= other.id;
    const middle = target.id;
    others.sort!((a, b) => distance(world.unit(middle), world.unit(a)) < distance(world.unit(middle), world.unit(b)));
    others = others[0 .. min($, cast(size_t) wide.row.min - 1)];
    const part = amount / (others.length + 1);
    foreach (id; others)
    {
        works(world, id, wide.from, target.id);
        strike(world, caster, world.unit(id), spell, effect, impact.outcome, part, impact.critBonus, false);
    }
    return part;
}

/// Part of a blow, a heal or one of its ticks comes later. Gives what lands now.
double keepBack(World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell, const ref SpellEffectDef effect, Outcome outcome, double critBonus, double amount)
{
    const habit = habitOf(world.rules, caster, AuraKind.splits, spell);
    if (!habit.there)
        return amount;
    const later = amount * habit.amount / 100;
    world.lates ~= Late(world.now + habit.time, caster.id, target.id, spell.id, effect.id, outcome, later, critBonus, habit.from);
    return amount - later;
}

/// It has struck already, so nothing avoids it and no wall stops it. What the target has against damage counts as it is now.
void strikeLate(World world)
{
    import engine.game.answers : answer;
    const now = world.now;
    const due = world.lates.filter!(late => late.at <= now).array;
    if (!due.length)
        return;
    world.lates = world.lates.filter!(late => late.at > now).array;
    foreach (ref late; due)
        if (world.exists(late.caster) && world.exists(late.target) && world.unit(late.target).alive)
        {
            works(world, late.target, late.from, late.caster);
            answer(world, world.unit(late.caster), Moment.late, world.rules.spell(late.spell), late.target);
            strikeLate(world, late);
        }
}

/// Whoever uses this while stunned was allowed to, so it ends the stun. Gives by how many percent the spell then holds shorter.
double wakes(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.answers : answer;
    import engine.game.auras : hasAura;
    if (!hasAura(world, caster, AuraKind.stun))
        return 0;
    const habit = habitOf(world.rules, caster, AuraKind.wakes, spell);
    works(world, caster.id, habit.from, caster.id);
    if (habit.there)
        answer(world, caster, Moment.wakes, spell, UnitId.init);
    return habit.amount;
}

private void strikeLate(World world, const ref Late late)
{
    import engine.game.damage : apply, Hit;
    import engine.game.effects : strike;
    import engine.game.heal : heal;
    const spell = world.rules.spell(late.spell), effect = world.rules.effect(late.effect);
    if (effect.kind == EffectKind.heal || effect.aura == AuraKind.periodicHeal)
        heal(world, late.caster, world.unit(late.target), late.spell, late.amount, late.outcome, effect.aura == AuraKind.periodicHeal);
    else if (effect.aura == AuraKind.periodicDamage)
    {
        Hit hit = {source: late.caster, target: late.target, spell: late.spell, schools: spell.schools, defense: spell.defense, periodic: true,
            ignoresArmour: spell.mechanic == Mechanic.bleed, amount: late.amount};
        apply(world, hit);
    }
    else
        strike(world, world.unit(late.caster), world.unit(late.target), spell, effect, late.outcome, late.amount, late.critBonus, false);
}

/// Does this spell of the unit take power from enemies, and give none?
bool robs(const World world, const ref Unit unit, const ref SpellDef spell, Power power)
{
    return power == mainPower(world.rules, unit.class_) && habitOf(world.rules, unit, AuraKind.robs, spell).there;
}

/// It has landed. What it takes is the power that the target's ultimate needs, and no more than there is. One that helps a friend takes it from the enemy
/// who is nearest to them, if one is near.
void rob(World world, const ref Unit caster, ref Unit target, const ref SpellDef spell)
{
    const habit = habitOf(world.rules, caster, AuraKind.robs, spell);
    if (!habit.there)
        return;
    const victim = caster.side != target.side ? target.id : world.rules.isHarmful(spell.id) ? UnitId.init : nearestEnemy(world, caster, target, habit.yards);
    if (!victim)
        return;
    const power = mainPower(world.rules, world.unit(victim).class_), taken = min(cast(int) habit.amount, world.unit(victim).powers[power].whole);
    if (!taken)
        return;
    works(world, victim, habit.from, caster.id);
    spend(world, world.unit(victim), power, taken);
}

private UnitId nearestEnemy(const World world, const ref Unit caster, const ref Unit friend, float yards)
{
    UnitId nearest;
    float least = yards;
    foreach (ref unit; world.units)
        if (mayAttack(caster, unit) && distance(friend, unit) <= least)
        {
            nearest = unit.id;
            least = distance(friend, unit);
        }
    return nearest;
}

/// A button that stores nothing pays with a short rest instead: how long until it is ready again, from its launch. 0 without such a passive, and where uses are stored.
uint restMs(const Rules rules, const ref Unit unit, const ref SpellDef spell)
{
    if (spell.maxUses)
        return 0;
    const habit = habitOf(rules, unit, AuraKind.rests, spell);
    if (!habit.there)
        return 0;
    const busy = spell.flags.has(SpellFlag.channelled) ? spell.durationMs : spell.castMs ? 0 : modified(rules, unit, spell, SpellProperty.globalCooldown, spell.globalCooldownMs);
    return cast(uint) max(0, busy) + toMs(habit.time);
}

/// Nobody was touched by it. What an enemy got away from is ready again as after a feint, if a passive says so.
void comeBackSoon(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.forms : cooldownKey;
    import engine.game.resting : startCooldown;
    const soon = cast(uint) max(0, modified(world.rules, caster, spell, SpellProperty.feint, 0));
    if (!soon)
        return;
    works(world, caster.id, changedBy(world.rules, caster, spell, SpellProperty.feint), caster.id);
    const key = cooldownKey(spell);
    caster.cooldowns = caster.cooldowns.filter!(entry => entry.spell != key).array;
    startCooldown(world, caster, spell, soon);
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

/// Does the unit tell its enemies when a certain button can be used, with the power that it needs? Whoever shows every cooldown shows no more than those.
bool tellsWhenReady(const World world, const ref Unit unit)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.revealed && world.rules.effect(effect.def).affects.length)
                return true;
    return false;
}

/// Does the unit show its enemies all its cooldowns, and not only those of one button?
bool showsAll(const World world, const ref Unit unit)
{
    return unit.auras.any!((ref const aura) => aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.revealed && !world.rules.effect(e.def).affects.length));
}

/// How long a place of this spell stays.
Ticks staysFor(const World world, const ref Unit owner, const ref SpellZoneDef def)
{
    return fromMs(cast(uint) max(0, modified(world.rules, owner, world.rules.spell(def.spell), SpellProperty.duration, def.durationMs)));
}

package bool needsButtons(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.splits || kind == AuraKind.robs || kind == AuraKind.wakes || kind == AuraKind.returnsTogether || kind == AuraKind.rests;
}

package bool isRight(const ref SpellEffectDef row) pure nothrow @nogc
{
    const isShare = row.min > 0 && row.min < 100, isTimed = row.aura == AuraKind.splits || row.aura == AuraKind.returnsTogether || row.aura == AuraKind.rests;
    return (isTimed == (row.periodMs > 0)) && (row.aura == AuraKind.robs ? row.min > 0 : row.aura == AuraKind.returnsTogether || row.aura == AuraKind.rests ? !row.min : isShare);
}
