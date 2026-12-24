/// Answers for the two hover queries. No game state is owned or changed here.
module engine.client.tooltips;

import engine.client.bookrows : checkBook;
import engine.client.figures : figure;
import engine.client.lighting : isBetter;
import engine.client.looks : Looks;
import engine.client.models : Models;
import engine.client.tiptext : amountNow, changerOf, chosen, weightOf;
import engine.client.turns : Noted, turnsOf, whenTo;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.core.flags : Flags;
import engine.core.time : toMs;
import engine.game.amounts : AmountRange, amountRange, cooldownMs, baseAuraAmount, periods;
import engine.game.auras : durationMs;
import engine.game.cast_ : freeFrom, timesOf;
import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.modifiers : healingDoneFactor, lastingMs, modified, modifiedRow, shareTag;
import engine.game.powers : costOf;
import engine.game.rules : Rules;
import engine.game.space : rangeOf;
import engine.game.unit : Aura, AuraEffect, forever, Unit, UnitId;
import engine.game.world : World;
import engine.ui.defs : ColourDef, ColourId;
import engine.uimodel.views : TooltipView;
import std.algorithm : countUntil, findSplit;
import std.array : replace;
import std.conv : text, to;
import std.exception : enforce;
import std.format : format;
import std.math : round;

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
    private AmountRange[EffectId] fixed;
    private bool checked;       /// every text has been read once, with all its parts

@safe:

    this(const Rules rules, const Looks looks)
    {
        this.rules = rules;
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
                    enforce(stacks(spell).maxStacks > 1, "no stack bonus");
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

    /// The stack spell itself, a qualifying hit or the recipient of its modifier.
    private ref const(SpellDef) stacks(const ref SpellDef spell) return
    {
        SpellId found;
        void accept(SpellId id)
        {
            enforce(!found || found == id, "ambiguous stack bonus");
            found = id;
        }
        if (spell.maxStacks > 1)
            accept(spell.id);
        foreach (ref proc; rules.tables.procs)
            if (proc.requiresAura && shareTag(proc.tags, spell.tags))
                accept(proc.trigger);
        foreach (ref effect; rules.tables.effects)
            if (effect.atMaxStacks && shareTag(effect.affects, spell.tags))
                accept(effect.spell);
        enforce(found && rules.spell(found).maxStacks > 1, "missing stack bonus");
        return rules.spell(found);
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
            result ~= value(token[0], spell, unit, aura, applied);
            source = token[2];
        }
        return result;
    }

    private static string seconds(uint ms)
    {
        enforce(ms, "no duration");
        return text(ms / 1000.0, ms == 1000 ? " second" : " seconds");
    }

    private string value(string key, const ref SpellDef spell, const ref Unit unit, bool aura, const(AuraEffect)[] applied = null)
    {
        const points = spell.flags.has(SpellFlag.finisher) ? unit.comboPoints : ubyte(0);
        switch (key)
        {
            case "duration": return seconds(lastingMs(rules, unit, spell, points));
            case "cost": return text(modified(rules, unit, spell, SpellProperty.cost, spell.cost));
            case "anchor", "hungry":
                const row = changerOf(rules, spell, unit, key == "anchor" ? AuraKind.anchors : AuraKind.hungers);
                enforce(row, "nothing does that to it");
                return key == "anchor" ? text(row.travelDistance, " yards") : seconds(cast(uint) row.min);
            case "maxStacks": return text(stacks(spell).maxStacks);
            case "stackDuration": return seconds(durationMs(stacks(spell), 0));
            case "zone.lead", "zone.width", "zone.count", "zone.duration":
                const zones = rules.zonesOf(spell.id);
                enforce(zones.length == 1, "no zone");
                return key == "zone.lead" ? seconds(zones[0].leadMs) : key == "zone.duration" ? seconds(zones[0].durationMs)
                    : key == "zone.width" ? text(zones[0].width, " yards") : text(zones[0].count);
            case "marks.gain":
                enforce(spell.gainsPerMark > 0, "gives nothing for marks");
                return text(spell.gainsPerMark);
            case "openFactor":
                enforce(spell.openFactor > 1, "no more on an opening");
                return text(spell.openFactor);
            case "reach":
                enforce(spell.range > 0, "no reach");
                return text(spell.range, " yards");
            case "weight", "weight.most": return text(weightOf(rules, unit, key == "weight.most"), "%");
            case "charges":
                enforce(spell.charges > 0, "no charges");
                return text(spell.charges);
            case "zone.breaksAt":
                enforce(rules.zonesOf(spell.id).length && rules.zonesOf(spell.id)[0].breaksAt, "nothing breaks it");
                return text(rules.zonesOf(spell.id)[0].breaksAt, "%");
            case "feint": return seconds(spell.feintMs);
            case "zone.softens":
                enforce(rules.zonesOf(spell.id).length && rules.zonesOf(spell.id)[0].softens, "softens nothing");
                return text(rules.zonesOf(spell.id)[0].softens, "%");
            case "leapsFrom":
                enforce(spell.leapsFrom > 0, "does not leap");
                return text(spell.leapsFrom, " yards");
            case "zone.luck":
                enforce(rules.zonesOf(spell.id).length && rules.zonesOf(spell.id)[0].luck, "no luck");
                return text(rules.zonesOf(spell.id)[0].luck, "%");
            case "zone.returns":
                enforce(rules.zonesOf(spell.id).length && rules.zonesOf(spell.id)[0].returns, "no way back");
                return text(rules.zonesOf(spell.id)[0].returns, " yards");
            case "zone.radius":
                foreach (ref zone; rules.zonesOf(spell.id))
                    return text(zone.radius, " yards");
                break;
            case "maxUses":
                if (spell.maxUses)
                    return text(spell.maxUses);
                break;
            case "missiles":
                if (spell.missiles)
                    return text(spell.missiles);
                break;
            case "recharge": return seconds(spell.rechargeMs);
            case "spreadRadius":
                if (spell.spreadRadius)
                    return text(spell.spreadRadius, " yards");
                break;
            case "restoreChance":
                foreach (ref effect; rules.effectsOf(spell.id))
                    if (effect.kind == EffectKind.restoreUse)
                        foreach (ref proc; rules.procsOf(spell.id))
                            if (proc.on.has(ProcOn.periodic))
                                return text(proc.chance);
                break;
            case "castReduction":
                foreach (ref effect; rules.effectsOf(stacks(spell).id))
                    if (effect.atMaxStacks && effect.property == SpellProperty.castTime && effect.aura == AuraKind.modifierPercent)
                        return text(-effect.min, "%");
                break;
            default:
                const parts = key.findSplit(".");
                if (parts[0] == "sets")         // what its proc sets off
                {
                    enforce(rules.procsOf(spell.id).length, "no proc");
                    return value(parts[2], rules.spell(rules.procsOf(spell.id)[0].trigger), unit, false);
                }
                if (parts[0] == "later")        // what a talent turns into
                {
                    foreach (ref talent; rules.tables.talents)
                        if (talent.spell == spell.id && talent.laterSpell)
                            return parts[2] == "time" ? seconds(talent.laterMs) : value(parts[2], rules.spell(talent.laterSpell), unit, false);
                    throw new Exception("nothing later");
                }
                if (key.length > 9 && key[0 .. 9] == "zone.lit.")
                {
                    enforce(rules.zonesOf(spell.id).length == 1 && rules.zonesOf(spell.id)[0].litSpell, "nothing is lit");
                    return value(key[9 .. $], rules.spell(rules.zonesOf(spell.id)[0].litSpell), unit, false);
                }
                if (parts[0] == "bursts")       // what another spell makes of its aura
                {
                    foreach (ref other; rules.tables.effects)
                        if (other.kind == EffectKind.spendAura && other.triggerSpell && shareTag(other.affects, spell.tags))
                            return value(parts[2], rules.spell(other.triggerSpell), unit, false);
                    throw new Exception("nothing sets it off");
                }
                if (key.length > 11 && key[0 .. 11] == "zone.harms.")
                {
                    enforce(rules.zonesOf(spell.id).length == 1 && rules.zonesOf(spell.id)[0].enemySpell, "harms nobody");
                    return value(key[11 .. $], rules.spell(rules.zonesOf(spell.id)[0].enemySpell), unit, false);
                }
                foreach (way; ["zone.cross.", "zone.use.", "zone.end.", "zone.touch.", "zone.friend."])
                    if (key.length > way.length && key[0 .. way.length] == way)
                    {
                        const zones = rules.zonesOf(spell.id);
                        SpellId set;            // of several places at once the last one that does it counts
                        foreach (ref zone; zones)
                            if (const its = way == "zone.use." ? zone.useSpell : way == "zone.end." ? zone.endSpell : way == "zone.touch." ? zone.touchSpell : way == "zone.friend." ? zone.friendSpell : zone.crossSpell)
                                set = its;
                        enforce(set, "nothing for " ~ way);
                        return value(key[way.length .. $], rules.spell(set), unit, false);
                    }
                if (parts[0] == "path")         // what it does to whom it passes
                {
                    enforce(rules.pathOf(spell.id), "no path");
                    return value(parts[2], rules.spell(rules.pathOf(spell.id).hits), unit, false);
                }
                const effects = rules.effectsOf(spell.id);
                const index = parts[0].to!uint;
                enforce(index && index <= effects.length, "missing effect " ~ parts[0]);
                const effect = effects[index - 1];
                enforce(!aura || effect.kind == EffectKind.applyAura, "not an aura effect " ~ parts[0]);
                const field = parts[2];
                import std.algorithm : skipOver;
                string inner = field;
                if (inner.skipOver("triggers.") && effect.triggerSpell)
                    return value(inner, rules.spell(effect.triggerSpell), unit, false);
                if (field == "most" && effect.kind == EffectKind.turnBack)
                    return figure(cast(long) effect.min);
                if (inner.skipOver("changes."))         // the spell that it changes, as that is with this aura alone
                {
                    import engine.game.auras : addPassive;
                    Unit probe;
                    uint last;
                    addPassive(rules, probe, spell.id, last);
                    foreach (ref other; rules.tables.spells)
                        if (shareTag(effect.affects, other.tags))
                            return value(inner, other, probe, false);
                }
                if (field == "percent" && (effect.aura == AuraKind.sharesPain || effect.aura == AuraKind.sharesFate))
                    return text(effect.min, "%");
                if (field == "now")
                    return text(amountNow(applied, effect), "%");
                if (field == "period")
                    return seconds(effect.periodMs);
                if (field == "change" && effect.min)
                {
                    // What a talent changes, without its sign: the sentence says which way.
                    const much = effect.min < 0 ? -effect.min : effect.min;
                    const flat = effect.aura == AuraKind.modifierFlat;
                    return flat && (effect.property == SpellProperty.castTime || effect.property == SpellProperty.cooldown) || effect.aura == AuraKind.hungers ? seconds(cast(uint) much)
                        : flat && effect.property >= SpellProperty.effect1 ? text(much)
                        : effect.property == SpellProperty.range ? text(much, " yards")
                        : effect.property == SpellProperty.maxUses ? text(much) : text(much, "%");
                }
                if (field == "travelDistance" && effect.travelDistance)
                    return text(effect.travelDistance, " yards");
                if (field == "snapsAt" && effect.snapsAt)
                    return text(effect.snapsAt, " yards");
                if (field == "beyond" && effect.beyond)
                    return text(effect.beyond, " yards");
                if (field == "held" && spell.holdMs)
                    return seconds(spell.holdMs);
                if (field == "most" && effect.heldMost)
                    return figure(cast(long) effect.heldMost);
                if (effect.aura == AuraKind.burns && (field == "burns" || field == "feeds"))
                    return text(field == "burns" ? effect.min : effect.feeds);
                if (field == "sooner" && (effect.kind == EffectKind.hastenPower || effect.kind == EffectKind.hastenCooldown))
                    return seconds(cast(uint) effect.min);
                if (field == "time" && effect.kind == EffectKind.jamLast)
                    return seconds(cast(uint) effect.min);
                if (field == "count" && effect.kind == EffectKind.dispel)
                    return text(effect.min);
                if (field == "locks" && effect.locksMs)
                    return seconds(effect.locksMs);
                if (field == "gain" && effect.kind == EffectKind.energize)
                    return text(modifiedRow(rules, unit, spell, effect, effect.min));
                if (field == "grows" && effect.grows)
                    return figure(cast(long) effect.grows);
                if (field == "plus" && effect.perAura)
                    return figure(cast(long) round(effect.perAura * healingDoneFactor(rules, unit)));
                if (field == "catch" && effect.catchMs)
                    return seconds(effect.catchMs);
                if (field == "ownMost" && effect.mostOnSelf)
                    return figure(cast(long) effect.mostOnSelf);
                if (field == "share" && effect.aura == AuraKind.sharesHealing || field == "percent" && (effect.kind == EffectKind.raise || effect.kind == EffectKind.keepsOnly))
                    return text(effect.min, "%");
                if (field == "yards" && effect.aura == AuraKind.noSteps)
                    return text(effect.min, " yards");
                if (field == "mark" && effect.perComboPoint)
                {
                    double least(ubyte marks) => amountRange(rules, unit, spell, effect, marks, Flags!TargetState.init, false).low;
                    return figure(cast(long) round(least(1) - least(0)));
                }
                if (field == "each" && effect.perPowerPoint)
                    return figure(cast(long) effect.perPowerPoint);
                if (field == "radius" && effect.targets.radius)
                    return text(effect.targets.radius, " yards");
                if (field == "innerRadius" && effect.targets.innerRadius)
                    return text(effect.targets.innerRadius, " yards");
                const heals = effect.kind == EffectKind.heal || effect.aura == AuraKind.periodicHeal;
                const periodic = effect.aura == AuraKind.periodicDamage || effect.aura == AuraKind.periodicHeal;
                if (field == "bonus" && effect.kind == EffectKind.weaponDamage && !aura
                    || field == "heal" && heals || field == "damage" && !heals && (periodic || !aura && effect.kind == EffectKind.schoolDamage)
                    || field == "total" && periodic && effect.periodMs
                    || field == "amount" && !aura && (effect.aura == AuraKind.absorb || effect.aura == AuraKind.healWhenHit)
                    || field == "percent" && (effect.aura == AuraKind.speedDown || effect.aura == AuraKind.leech || effect.aura == AuraKind.savesFromDeath
                        || effect.aura == AuraKind.modDamageDonePercent || effect.aura == AuraKind.modDamageTakenPercent))
                {
                    AmountRange amount;
                    if (aura)
                    {
                        if (effect.id !in fixed)
                            fixed[effect.id] = baseAuraAmount(rules, spell, effect);
                        amount = fixed[effect.id];
                        if (periodic)
                        {
                            import std.algorithm : count;
                            enforce(rules.effectsOf(spell.id).count!(e => e.aura == AuraKind.periodicDamage || e.aura == AuraKind.periodicHeal) == 1,
                                "ambiguous periodic amount");
                            foreach (ref actual; applied)
                                if (actual.def == effect.id)
                                    amount = AmountRange(actual.amount, actual.amount);
                        }
                    }
                    else
                        amount = amountRange(rules, unit, spell, effect, points, Flags!TargetState.init, field == "bonus");
                    const count = field == "total" ? periods(spell, effect, points) : 1;
                    const low = cast(int) amount.low * count, high = cast(int) amount.high * count;
                    return text(figure(low), high == low ? "" : " to " ~ figure(high), field == "percent" ? "%" : "");
                }
                break;
        }
        throw new Exception("unavailable value {" ~ key ~ "}");
    }
}
