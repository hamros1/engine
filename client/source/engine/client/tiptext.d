/// The parts of a description that depend on what changes the unit's spell: `[4:text]` holds while the spell has its fourth row, `[!4:text]` once
/// something has taken that row away, and `[anchor:text]` and `[hungry:text]` only with an aura that does this to the spell.
module engine.client.tiptext;

import engine.game.defs;
import engine.game.modifiers : isGone, shareTag;
import engine.game.rules : Rules;
import engine.game.unit : AuraEffect, Unit;
import std.algorithm : canFind, countUntil, findSplit, skipOver;
import std.conv : to;
import std.exception : enforce;

@safe:

/// Nobody's unit gets both sides of everything, so that a table is checked as a whole.
string chosen(string source, const Rules rules, const ref SpellDef spell, const ref Unit unit, bool aura, const(AuraEffect)[] applied, bool both)
{
    string result;
    while (source.length)
    {
        const part = source.findSplit("[");
        enforce(part[0].countUntil(']') < 0, "unmatched ]");
        result ~= part[0];
        if (!part[1].length)
            break;
        const inside = part[2].findSplit("]");
        enforce(inside[1].length, "unmatched [");
        auto when = inside[0].findSplit(":");
        enforce(when[1].length && when[2].length, "a part needs a condition and a text");
        const without = when[0].skipOver("!");
        const has = holds(when[0], rules, spell, unit, aura, applied);
        if (both || has != without)
            result ~= when[2];
        source = inside[2];
    }
    return result;
}

/// The row that does this to the spell, or null. Without a class anybody's row counts: then it is only asked whether there could be one.
const(SpellEffectDef)* changerOf(const Rules rules, const ref SpellDef spell, const ref Unit unit, AuraKind kind)
{
    foreach (i, ref row; rules.tables.effects)
        if (row.aura == kind && shareTag(row.affects, spell.tags)
            && (!unit.class_ || unit.auras.canFind!((ref const aura) => aura.effects.canFind!((ref const e) => e.def == row.id))))
            return &rules.tables.effects[i];
    return null;
}

/// How much an effect of an aura does now, with all its stacks.
double amountNow(const(AuraEffect)[] applied, const ref SpellEffectDef effect)
{
    foreach (ref const one; applied)
        if (one.def == effect.id)
            return one.amount;
    return 0;
}

/// How much one mark of this unit slows, or as many as there can be, in percent. Its own passives say so.
double weightOf(const Rules rules, const ref Unit unit, bool most)
{
    foreach (ref row; rules.tables.effects)
        if (row.aura == AuraKind.mark)
            if (const by = changerOf(rules, rules.spell(row.spell), unit, AuraKind.modifierFlat))
                if (by.property == SpellProperty.slow)
                    return by.min * (most ? rules.spell(row.spell).maxStacks : 1);
    enforce(false, "no mark of this unit slows");
    assert(false);
}

private bool holds(string key, const Rules rules, const ref SpellDef spell, const ref Unit unit, bool aura, const(AuraEffect)[] applied)
{
    if (key == "anchor" || key == "hungry")
        return changerOf(rules, spell, unit, key == "anchor" ? AuraKind.anchors : AuraKind.hungers) !is null;
    auto parts = key.findSplit(".");
    const rows = rules.effectsOf(spell.id);
    const at = parts[0].to!uint;
    enforce(at && at <= rows.length, "missing effect " ~ parts[0]);
    const row = rows[at - 1];
    if (parts[1].length)
    {
        enforce(parts[2].skipOver("triggers.") && row.triggerSpell, "nothing is set off");
        return holds(parts[2], rules, rules.spell(row.triggerSpell), unit, false, null);
    }
    return aura ? applied.canFind!((ref const e) => e.def == row.id) : !isGone(rules, unit, spell, row);
}
