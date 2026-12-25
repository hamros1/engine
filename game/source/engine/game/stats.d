/// Turns class, gear and auras into the numbers that the rules use.
module engine.game.stats;

import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit;
import std.algorithm : max, min, sort, sum;
import std.traits : EnumMembers;

/// Call after anything changed that a stat depends on.
void refreshStats(const Rules rules, ref Unit unit) @safe
{
    import engine.game.uses : countMoreUses, countTogether, limitUses;
    unit.stats = computeStats(rules, unit);
    unit.moreUses = countMoreUses(rules, unit);
    limitUses(rules, unit);
    unit.together = countTogether(rules, unit);
    unit.health = min(unit.health, cast(int) unit.stat(Stat.maxHealth));
}

/// The result does not depend on the order of the auras.
double[Stat.max + 1] computeStats(const Rules rules, const ref Unit unit) @safe
{
    double[Stat.max + 1] own = 0, bonus = 0;
    foreach (stat; EnumMembers!Stat)
    {
        own[stat] = rules.classStat(unit.class_, unit.level, stat);
        foreach (ref row; rules.tables.loadoutStats)
            if (row.class_ == unit.class_ && row.stat == stat)
                bonus[stat] += row.value;

        double diminished = 0;
        foreach (ref row; rules.tables.statConversions)
        {
            if (row.to != stat || row.class_ && row.class_ != unit.class_)
                continue;
            double source = 0;
            if (row.part != StatPart.bonus)
                source += own[row.from];
            if (row.part != StatPart.own)
                source += bonus[row.from];
            const gain = (row.around ? source ? source - row.around : 0 : max(0.0, source - row.above)) * row.perPoint;
            (row.diminished ? diminished : bonus[stat]) += gain;
        }
        if (diminished > 0)
            bonus[stat] += diminish(rules, unit.class_, stat, diminished);

        bonus[stat] += auraAmounts(rules, unit, AuraKind.modStat, stat).sum(0.0);
        foreach (percent; auraAmounts(rules, unit, AuraKind.modStatPercent, stat))
        {
            own[stat] *= 1 + percent / 100;
            bonus[stat] *= 1 + percent / 100;
        }
    }
    own[] += bonus[];
    return own;
}

private double diminish(const Rules rules, ClassId class_, Stat stat, double gain) @safe
{
    foreach (ref row; rules.tables.statLimits)
        if (row.class_ == class_ && row.stat == stat)
            return row.limit * gain / (gain + row.limit * row.k);
    return gain;
}

/// Sorted, because adding the same numbers in another order can give another last digit.
private double[] auraAmounts(const Rules rules, const ref Unit unit, AuraKind kind, Stat stat) @safe
{
    double[] amounts;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.aura == kind && def.stat == stat)
                amounts ~= effect.amount;
        }
    amounts.sort;
    return amounts;
}
