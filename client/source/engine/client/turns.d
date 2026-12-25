/// What a button can become, and when, in words that a player reads. From the same rows that change the button. Ours.
module engine.client.turns;

import engine.client.looks : Looks;
import engine.client.tooltips : Tooltips;
import engine.game.defs;
import engine.game.forms : baseOf, buttonsOf, hasButton;
import engine.game.modifiers : isGone;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : any, filter, map;
import std.array : array, join;

@safe:

struct Turn
{
    SpellId into;
    uint from;              /// so much power. 0: something else changes it
    bool whenEmpty;         /// nothing left to pay with does
    string cause;           /// what does, by its name. Empty: the button itself, once it has been used
}

/// In the order of the rows. A form without a name, or with the same one, is left out: the button lights up for it. So is what the unit cannot come to.
Turn[] turnsOf(const World world, const Looks looks, const ref Unit unit, SpellId base)
{
    const rules = world.rules;
    const own = looks.spell(base);
    Turn[] all;
    if (!own)
        return all;
    foreach (ref effect; rules.tables.effects)
    {
        if (effect.aura != AuraKind.overrides || effect.insteadOf || rules.spell(effect.triggerSpell).formOf != base)
            continue;
        const look = looks.spell(effect.triggerSpell), cause = looks.spell(effect.spell);
        const itself = baseOf(rules.spell(effect.spell)) == base;
        if (!look || look.title == own.title || all.any!(turn => looks.spell(turn.into).title == look.title))
            continue;
        if (!holds(unit, effect.spell) && (rules.isPassive(effect.spell) || !itself && !comesTo(world, unit, effect.spell)))
            continue;
        if (isGone(rules, unit, rules.spell(effect.spell), effect))     // an extension has taken it away
            continue;
        all ~= Turn(effect.triggerSpell, effect.needsPower, effect.whenEmpty, itself || effect.needsPower || !cause ? "" : cause.title);
    }
    return all;
}

private bool holds(const ref Unit unit, SpellId spell)
{
    return unit.auras.any!((ref const aura) => aura.spell == spell);
}

/// A button of the unit gives it, or something that it always has.
private bool comesTo(const World world, const ref Unit unit, SpellId spell)
{
    const rules = world.rules;
    bool has(SpellId id) { return holds(unit, id) || hasButton(world, unit, baseOf(rules.spell(id))); }
    return hasButton(world, unit, baseOf(rules.spell(spell)))
        || rules.tables.effects.any!((ref const row) => row.triggerSpell == spell && has(row.spell))
        || rules.tables.procs.any!((ref const row) => row.trigger == spell && has(row.spell));
}

/// The notes of the last class and talents that were asked for: the window asks for every picture.
package struct Noted
{
    ClassId class_;
    const(TalentId)[] talents;
    string[SpellId] notes;
}

/// What else this button can be, in one short line for the spellbook. Nothing if it is always the same.
string noteOf(Tooltips tips, const World world, const ref Unit unit, SpellId id)
{
    if (unit.class_ != tips.noted.class_ || unit.talents != tips.noted.talents)
    {
        tips.noted = Noted(unit.class_, unit.talents.dup);
        foreach (button; buttonsOf(tips.rules, unit.class_, unit.level))
        {
            auto turns = turnsOf(world, tips.looks, unit, button);
            if (turns.length > 1)                   // there is no room for all. The tooltip names every one, and when
                turns = turns.filter!(turn => !turn.whenEmpty).array;
            if (turns.length == 1)
                tips.noted.notes[button] = tips.shortly(unit, turns[0]);
            else if (turns.length)
                tips.noted.notes[button] = tips.line("formAlso", "form", turns.map!(turn => tips.looks.spell(turn.into).title).join(", "));
        }
    }
    return tips.noted.notes.get(id, "");
}

/// "50 Heat: Barrage"
private string shortly(Tooltips tips, const ref Unit unit, Turn turn)
{
    return turn.from ? tips.powerText(tips.rules.class_(unit.class_).power, turn.from) ~ ": " ~ tips.looks.spell(turn.into).title : tips.whenTo(unit, turn);
}

/// "From 50 Heat: Barrage"
package string whenTo(Tooltips tips, const ref Unit unit, Turn turn)
{
    const when = turn.from ? tips.line("formFrom", "power", tips.powerText(tips.rules.class_(unit.class_).power, turn.from))
        : turn.whenEmpty ? tips.lines["formEmpty"] : turn.cause.length ? tips.line("formWith", "cause", turn.cause) : tips.lines["formThen"];
    return when ~ ": " ~ tips.looks.spell(turn.into).title;
}
