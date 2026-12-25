/// How long a held spell lasts and how often it strikes. What changes a cast time changes a channel too, and its beats with it, so that none is lost.
/// TrinityCore does so where haste reaches a channel: ModSpellDurationTime for its time and for each period. Ours: no stat does it, only modifiers of the cast time.
module engine.game.paces;

import engine.core.time : fromMs, Ticks;
import engine.game.amounts : periods;
import engine.game.defs;
import engine.game.modifiers : lastingMs, modified;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import std.algorithm : clamp, max, min;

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

/// In ms, without what the aura of one spell changes if that is named. Nothing makes it shorter than the floor. Whose row is shorter keeps its row, as
/// Spell::TriggerGlobalCooldown in TrinityCore.
package double globalOf(const Rules rules, const ref Unit caster, const ref SpellDef spell, double speed, bool floored, SpellId without = SpellId.init)
{
    if (!spell.globalCooldownMs)
        return 0;
    const blows = spell.defense == Defense.melee ? 1 - caster.stat(Stat.blowHaste) / 100 : 1;
    const time = modified(rules, caster, spell, SpellProperty.globalCooldown, spell.globalCooldownMs, without: without) / speed * blows;
    return floored ? max(time, min(rules.combat.globalCooldownMinMs, spell.globalCooldownMs)) : max(0, time);
}

/// In ms, without the part in which it is held.
package double castOf(const Rules rules, const ref Unit caster, const ref SpellDef spell, double speed, SpellId without = SpellId.init)
{
    return max(0, modified(rules, caster, spell, SpellProperty.castTime, spell.castMs, without: without) / speed * (1 - caster.stat(Stat.castHaste) / 100));
}

/// Ours: whoever strikes weaker for striking faster pays only for the speed that they get. So much of the loss counts, from 0 to 1: the part of the time saved that the
/// floor of the global cooldown leaves. All of it for an aura that makes nothing faster.
package double lossShare(const Rules rules, const ref Unit caster, const ref SpellDef struck, SpellId aura)
{
    import engine.game.cast_ : speedOf;
    const button = &rules.spell(rules.partOf(struck.id));
    const speed = speedOf(caster, *button);
    double between(bool floored, SpellId without) => max(castOf(rules, caster, *button, speed, without), globalOf(rules, caster, *button, speed, floored, without));
    const before = between(true, aura), hoped = between(false, SpellId.init);
    if (between(false, aura) <= hoped)
        return 1;                       // it saves no time itself, though others may have brought it to the floor
    return hoped >= before ? 1 : clamp((before - between(true, SpellId.init)) / (before - hoped), 0, 1);
}
