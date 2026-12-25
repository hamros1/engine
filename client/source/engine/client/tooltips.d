/// Answers for the two hover queries. No game state is owned or changed here.
module engine.client.tooltips;

import engine.client.bookrows : checkBook;
import engine.client.lighting : isBetter;
import engine.client.looks : Looks;
import engine.client.tipvalues : TipValues;
import engine.client.tiptext : chosen;
import engine.client.turns : Noted, turnsOf, whenTo;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.core.time : toMs;
import engine.game.amounts : cooldownMs;
import engine.game.cast_ : freeFrom, timesOf;
import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.powers : costOf;
import engine.game.rules : Rules;
import engine.game.space : rangeOf;
import engine.game.unit : Aura, AuraEffect, forever, Unit, UnitId;
import engine.game.world : World;
import engine.ui.defs : ColourDef, ColourId;
import engine.uimodel.views : TooltipView;
import std.algorithm : countUntil, findSplit;
import std.array : replace;
import std.conv : text;
import std.exception : enforce;
import std.format : format;

alias DispelTypeId = Id!"dispel type";

@Table("dispel_types") struct DispelTypeDef
{
    @Key @Numbered DispelTypeId id;
    @MaxLength(40) string text;
    @Ref!ColourDef ColourId border;
}

@Table("spell_texts") struct SpellTextDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @MaxLength(512) string text, auraText, readyText, readyAuraText; // ours, maximum bytes per description
}

@Table("tooltip_texts") struct TooltipTextDef
{
    @Key @Numbered uint id;
    @MaxLength(24) string line;
    @MaxLength(80) string text;
}

final class Tooltips
{
    package const Rules rules;
    package const Looks looks;
    package string[string] lines;
    package Noted noted;
    private TipValues values;
    private bool checked;       /// every text has been read once, with all its parts

@safe:

    this(const Rules rules, const Looks looks)
    {
        this.rules = rules;
        values = TipValues(rules);
        this.looks = looks;
        checkBook(rules, looks);
        foreach (ref row; looks.tooltipTexts)
        {
            enforce(row.line !in lines, "duplicate tooltip_texts line " ~ row.line);
            lines[row.line] = row.text;
        }
        void check(string marker, string[] names)
        {
            foreach (name; names)
            {
                enforce(name in lines && lines[name].length, "missing tooltip_texts line " ~ name);
                const rest = marker.length ? line(name, marker, "") : lines[name];
                enforce(rest.countUntil('{') < 0 && rest.countUntil('}') < 0
                    && (!marker.length || rest != lines[name]), "invalid tooltip_texts line " ~ name);
            }
        }
        check("", ["meleeRange", "instant", "instantMana", "growthsAll", "strainAll", "heatAll", "rubbleAll", "marks", "marksOne", "formThen", "formEmpty"]);
        check("cost", ["energy", "mana", "strain", "growths", "growthsOne", "rubble", "rubbleOne", "heat", "heatGain", "spite", "pressure", "pressureGain"]);
        check("form", ["formInstead", "formAlso"]);
        check("power", ["formFrom"]);
        check("cause", ["formWith"]);
        check("range", ["range"]);
        check("seconds", ["castSeconds", "cooldownSeconds", "remainingSeconds", "auraSecond", "auraSeconds"]);
        check("minutes", ["cooldownMinutes", "remainingMinutes", "auraMinute", "auraMinutes"]);
        Unit empty;
        foreach (i, ref row; looks.spellTexts)
        {
            const look = looks.spell(row.spell);
            enforce(look, text("spell_texts without spell_looks for ", row.spell.value));
            enforce(looks.spellTexts[0 .. i].countUntil!(r => r.spell == row.spell) < 0,
                "duplicate spell_texts for " ~ look.title);
            const spell = rules.spell(row.spell);
            try
            {
                expand(row.text, spell, empty, false);
                expand(row.auraText, spell, empty, true);
                if (row.readyText.length)
                {
                    enforce(values.stacks(spell).maxStacks > 1, "no stack bonus");
                    expand(row.readyText, spell, empty, false);
                }
                if (row.readyAuraText.length)
                {
                    enforce(spell.maxStacks > 1, "no maximum stacks");
                    expand(row.readyAuraText, spell, empty, true);
                }
            }
            catch (Exception problem)
                throw new Exception(text("spell_texts ", look.title, " (", row.spell.value, "): ", problem.msg));
        }
        checked = true;
    }

    string powerText(Power power, int value)
    {
        const one = text(power, "One");
        return line(value == 1 && one in lines ? one : text(power), "cost", text(value));
    }

    package string line(string key, string marker, string value)
    {
        return lines[key].replace("{" ~ marker ~ "}", value);
    }

    /// GetDurationString uses whole seconds below a minute, then rounds minutes up.
    private string remaining(uint ms, bool aura)
    {
        const minutes = ms >= 60_000;
        const count = minutes ? (ms - 1) / 60_000 + 1 : ms / 1000;
        string key = minutes ? "remainingMinutes" : "remainingSeconds";
        if (aura)
            key = (minutes ? "auraMinute" : "auraSecond") ~ (count == 1 ? "" : "s");
        return line(key, minutes ? "minutes" : "seconds", text(count));
    }

    TooltipView buttonTooltip(const World world, UnitId own, SpellId id)
    {
        const look = looks.spell(id);
        if (!look)
            return TooltipView.init;
        const spell = rules.spell(id);
        const unit = &world.unit(own);
        TooltipView tip;
        tip.title = look.title;
        const cost = costOf(world, *unit, spell);
        if (cost)
            tip.cost = spell.flags.has(SpellFlag.usesAllPower) ? lines[text(spell.power, "All")] : powerText(spell.power, cost);
        if (spell.marks && !spell.flags.has(SpellFlag.keepsMarks))
            tip.cost = lines[spell.marks == 1 ? "marksOne" : "marks"];
        if (spell.gains)
            tip.cost = line(text(spell.power, "Gain"), "cost", text(spell.gains));
        if (spell.flags.has(SpellFlag.meleeRange))
            tip.range = lines["meleeRange"];
        else if (spell.minRange)
            tip.range = line("range", "range", text(spell.minRange, "–", rangeOf(world, *unit, spell)));
        else if (spell.range)
            tip.range = line("range", "range", text(rangeOf(world, *unit, spell)));
        const whole = timesOf(world, *unit, spell).castMs, ms = whole > spell.holdMs ? whole - spell.holdMs : whole;     // not what one may add
        tip.cast_ = ms ? line("castSeconds", "seconds", format!"%.3g"(ms / 1000.0)) : lines[spell.power == Power.mana && cost ? "instantMana" : "instant"];
        const cooldown = cooldownMs(rules, *unit, spell);
        if (cooldown)
            tip.cooldown = cooldown >= 60_000 ? line("cooldownMinutes", "minutes", format!"%.3g"(cooldown / 60_000.0))
                : line("cooldownSeconds", "seconds", format!"%.3g"(cooldown / 1000.0));
        const left = toMs(freeFrom(world, *unit, id) - world.now);
        if (left)
            tip.remaining = remaining(left, false);
        foreach (ref row; looks.spellTexts)
            if (row.spell == id)
                tip.description = expand(row.readyText.length && isBetter(world, *unit, spell) ? row.readyText : row.text, spell, *unit, false);
        if (const other = looks.spell(baseOf(spell)))
            if (baseOf(spell) != id && other.title != look.title)
                tip.description ~= "\n" ~ line("formInstead", "form", other.title);
        foreach (turn; turnsOf(world, looks, *unit, id))
            foreach (ref row; looks.spellTexts)
                if (row.spell == turn.into)
                    tip.description ~= text("\n", this.whenTo(*unit, turn), ". ", expand(row.text, rules.spell(turn.into), *unit, false));
        return tip;
    }

    TooltipView auraTooltip(const World world, const ref Aura aura)
    {
        const look = looks.spell(aura.spell);
        if (!look)
            return TooltipView.init;
        TooltipView tip;
        tip.title = look.title;
        tip.aura = true;
        if (const kind = rules.spell(aura.spell).dispel)
            tip.kind = looks.dispelTypes[kind - 1].text;
        if (aura.ends != forever)
            tip.remaining = remaining(toMs(aura.ends - world.now), true);
        const spell = rules.spell(aura.spell);
        Unit empty;
        foreach (ref row; looks.spellTexts)
            if (row.spell == aura.spell)
                tip.description = expand(row.readyAuraText.length && aura.stacks == spell.maxStacks
                    ? row.readyAuraText : row.auraText, spell, empty, true, aura.effects);
        return tip;
    }

    private string expand(string source, const ref SpellDef spell, const ref Unit unit, bool aura, const(AuraEffect)[] applied = null)
    {
        string result;
        source = chosen(source, rules, spell, unit, aura, applied, !checked);
        while (source.length)
        {
            const part = source.findSplit("{");
            enforce(part[0].countUntil('}') < 0, "unmatched }");
            result ~= part[0];
            if (!part[1].length)
                break;
            const token = part[2].findSplit("}");
            enforce(token[1].length, "unmatched {");
            result ~= values.value(token[0], spell, unit, aura, applied);
            source = token[2];
        }
        return result;
    }
}
