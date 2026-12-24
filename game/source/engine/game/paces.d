/// How long a held spell lasts and how often it strikes. What changes a cast time changes a channel too, and its beats with it, so that none is lost.
/// TrinityCore does so where haste reaches a channel: ModSpellDurationTime for its time and for each period. Ours: no stat does it, only modifiers of the cast time.
module engine.game.paces;

import engine.core.time : fromMs, Ticks;
import engine.game.amounts : periods;
import engine.game.defs;
import engine.game.modifiers : lastingMs, modified;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import std.algorithm : max;

@safe:

/// From one strike of this row to the next.
Ticks beatOf(const Rules rules, const ref Unit caster, const ref SpellDef spell, const ref SpellEffectDef row)
{
    const beat = fromMs(row.periodMs);
    if (!row.periodMs || !spell.flags.has(SpellFlag.channelled))
        return beat;
    return max(Ticks(1), fromMs(cast(uint) max(0, modified(rules, caster, spell, SpellProperty.castTime, row.periodMs))));
}

/// The time of its aura, before the target makes that shorter. A channel that strikes lasts for whole beats: as many as its rows say.
Ticks lastingOf(const Rules rules, const ref Unit caster, const ref SpellDef spell, ubyte points)
{
    if (spell.flags.has(SpellFlag.channelled))
        foreach (ref row; rules.effectsOf(spell.id))
            if (row.periodMs)
                return Ticks(beatOf(rules, caster, spell, row).count * periods(spell, row, points));
    return fromMs(lastingMs(rules, caster, spell, points));
}
