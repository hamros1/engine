/// Whether what is lucky comes now: by dice, or by a count. Ours. WoW rolls each time, and lets its modifiers change the chance (SPELLMOD_CHANCE_OF_SUCCESS).
module engine.game.luck;

import engine.game.auras : strongest;
import engine.game.defs;
import engine.game.modifiers : concerns, modified;
import engine.game.rules : Rules, RulesException;
import engine.game.unit : Tally, Unit;
import engine.game.world : World;
import std.algorithm : canFind, countUntil, max, min;
import std.conv : text;
import std.math : round;

@safe:

/// In percent, with what its owner has that changes it. What always happens stays so. A modifier concerns it by what it sets off or, ours, by the spell that struck:
/// a stronger and rarer blow is luckier each time. The two multiply each other.
double chanceOf(const Rules rules, const ref Unit owner, SpellId lucky, double chance, SpellId struck = SpellId.init)
{
    if (chance >= 100)
        return chance;
    double percent = 100;
    if (struck)
        foreach (ref aura; owner.auras)
            foreach (ref effect; aura.effects)
            {
                const def = rules.effect(effect.def);
                if (def.property == SpellProperty.procChance && def.aura == AuraKind.modifierPercent && def.affects.length && concerns(rules, owner.class_, def, rules.spell(rules.partOf(struck)))
                    && !concerns(rules, owner.class_, def, rules.spell(lucky)))
                    percent += effect.amount;
            }
    return min(100, max(0, modified(rules, owner, rules.spell(lucky), SpellProperty.procChance, chance) * percent / 100));
}

/// At which one it comes at the latest for whoever counts, or 0 for whoever only rolls. An amount of 1 is the number that the chance makes on average, 2 twice that.
uint latestOf(const World world, const ref Unit owner, double chance)
{
    const times = strongest(world, owner, AuraKind.countsLuck);
    return times && chance > 0 && chance < 100 ? cast(uint) max(1, round(round(100 / chance) * times)) : 0;
}

/// The same of a row of procs.
bool comes(World world, ref Unit owner, const ref SpellProcDef proc, double chance, SpellId struck = SpellId.init)
{
    return comes(world, owner, proc.trigger, chance, struck);
}

/// One more time that it could come. Trigger is the spell that is then set off, or that has the luck. Whoever counts by the average number has no luck at all; whoever counts longer than that still rolls.
bool comes(World world, ref Unit owner, SpellId trigger, double chance, SpellId struck = SpellId.init)
{
    const now = chanceOf(world.rules, owner, trigger, chance, struck), latest = latestOf(world, owner, now);
    if (!latest)
        return world.random.percent(now);
    auto at = owner.tallies.countUntil!(tally => tally.trigger == trigger);
    if (at < 0)
    {
        at = owner.tallies.length;
        owner.tallies ~= Tally(trigger);
    }
    auto tally = &owner.tallies[at];
    tally.latest = latest;
    const lucky = strongest(world, owner, AuraKind.countsLuck) > 1 && world.random.percent(now);
    tally.count = lucky || tally.count + 1 >= latest ? 0 : tally.count + 1;
    return !tally.count;
}

package void checkLuck(const Rules rules)
{
    foreach (ref row; rules.tables.buttonParts)
        if (rules.partOf(row.button) != row.button || row.spell == row.button || rules.spell(row.button).formOf || rules.tables.classSpells.canFind!(known => known.spell == row.spell))
            throw new RulesException(text("button_parts: spell ", row.spell.value, " belongs to one button, and is none itself"));
    foreach (ref row; rules.tables.effects)
        if (row.aura == AuraKind.countsLuck && (row.targets.shape != Shape.caster || row.min < 1 || row.min != row.max)
            || row.aura == AuraKind.modLitLastingPercent && (row.targets.shape != Shape.caster || row.min <= -100))
            throw new RulesException(text("spell_effects of spell ", row.spell.value, ": luck is counted by its own unit, and once or more times the number"));
}
