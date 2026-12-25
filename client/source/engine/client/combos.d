/// Which abilities set up which, for the light in the spellbook. Read from the rules: what an ability leaves on somebody, what it changes for its
/// owner's other buttons, whom it opens, what it fills and which marks it leaves. A row of `spell_combos` only says what no rule does. Ours.
module engine.client.combos;

import engine.client.bookrows : BookRows;
import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.modifiers : shareTag;
import engine.game.rules : Rules;
import std.algorithm : any, canFind, count, filter, map, sort, SwapStrategy;
import std.array : array;

@safe:

/// How closely two belong together. What matters more is lit first.
enum Bond : ubyte { none, marks, fills, opens, changes, needs, told }

/// More than so many lights say nothing.
enum size_t mostLit = 5;

/// Whom one button belongs to: those that come before it and those that come after. One can do both.
struct Combo
{
    SpellId[] first, then;
}

/// Of a unit with these passives, for each of its buttons, in their order.
Combo[SpellId] combosOf(const Rules rules, const BookRows book, const SpellId[] passives, const SpellId[] buttons)
{
    auto finder = Finder(rules, passives, buttons);
    foreach (button; buttons)
        finder.reach[button] = finder.reachOf(button);
    foreach (button; buttons)
        finder.forms[button] = finder.formsOf(button);
    Bond bond(SpellId first, SpellId then)
    {
        return first == then ? Bond.none : book.combos.any!(row => row.first == first && row.then == then) ? Bond.told : finder.bond(first, then);
    }
    static struct Lit
    {
        SpellId button;
        Bond before, after;
    }
    Combo[SpellId] all;
    foreach (button; buttons)
    {
        auto lit = buttons.map!(other => Lit(other, bond(other, button), bond(button, other))).filter!(one => one.before || one.after).array;
        lit.sort!((a, b) => strongest(a.before, a.after) > strongest(b.before, b.after), SwapStrategy.stable);
        if (lit.length > mostLit)
            lit = lit[0 .. mostLit];
        all[button] = Combo(lit.filter!(one => one.before).map!(one => one.button).array, lit.filter!(one => one.after).map!(one => one.button).array);
    }
    return all;
}

private Bond strongest(Bond a, Bond b) pure nothrow @nogc
{
    return a > b ? a : b;
}

private struct Finder
{
    const Rules rules;
    const SpellId[] passives;       /// what the unit always has
    const SpellId[] buttons;
    SpellId[][SpellId] reach;       /// by button: all that comes of it, itself first
    SpellId[][SpellId] forms;       /// by button: what it can be, but for the quick form of one that is empty

@safe:

    /// All that comes of pressing it, without anybody else's doing. What a wall would do is left out.
    SpellId[] reachOf(SpellId button) const
    {
        SpellId[] all;
        void add(SpellId id)
        {
            if (!id || all.canFind(id))
                return;
            all ~= id;
            const spell = rules.spell(id);
            const pressed = baseOf(spell) == button;
            foreach (ref row; rules.effectsOf(id))
                if (row.aura == AuraKind.overrides ? isFormOf(row, button) : row.direction == DisplaceDirection.none && row.aura != AuraKind.absorb)
                    add(row.triggerSpell);
            foreach (ref zone; rules.zonesOf(id))
                foreach (its; [zone.enemySpell, zone.endSpell, zone.restSpell, zone.caughtSpell, zone.crossSpell, zone.touchSpell, zone.ownerSpell])
                    add(its);
            foreach (ref row; rules.procsOf(id))
                if (row.on.has(ProcOn.expired) || row.on.has(ProcOn.broken))
                    add(row.trigger);
            foreach (passive; passives)
            {
                foreach (ref row; rules.effectsOf(passive))
                    if (row.aura == AuraKind.stores && shareTag(row.affects, spell.tags))
                        add(row.triggerSpell);
                foreach (ref row; rules.procsOf(passive))
                    if (row.on.has(ProcOn.spell) && shareTag(row.tags, spell.tags) && (pressed || row.fromTriggered) || row.on.has(ProcOn.periodic) && row.requiresAura == id)
                        add(row.trigger);
            }
        }
        add(button);
        foreach (passive; passives)
            foreach (ref row; rules.effectsOf(passive))
                if (isFormOf(row, button))
                    add(row.triggerSpell);
        return all;
    }

    SpellId[] formsOf(SpellId button) const
    {
        SpellId[] all = [button];
        void look(SpellId from)
        {
            foreach (ref row; rules.effectsOf(from))
                if (isFormOf(row, button) && !all.canFind(row.triggerSpell))
                    all ~= row.triggerSpell;
        }
        foreach (passive; passives)
            look(passive);
        foreach (other; buttons)
            foreach (id; reach[other])
                look(id);
        return all;
    }

    private bool isFormOf(ref const SpellEffectDef row, SpellId button) const
    {
        return row.aura == AuraKind.overrides && !row.whenEmpty && baseOf(rules.spell(row.triggerSpell)) == button;
    }

    Bond bond(SpellId first, SpellId then) const
    {
        Bond best;
        foreach (left; reach[first])
            foreach (form; forms[then])
                best = strongest(best, bond(rules.spell(left), rules.spell(form), then));
        return best;
    }

    private Bond bond(const ref SpellDef left, const ref SpellDef form, SpellId then) const
    {
        const leaves = rules.effectsOf(left.id), does = rules.effectsOf(form.id);
        if (needs(left, form))
            return Bond.needs;
        if (leaves.any!((ref const row) => isFormOf(row, then) || helps(row, form)) || rules.procsOf(left.id).any!((ref const row) => row.on.has(ProcOn.spell) && shareTag(row.tags, form.tags)))
            return Bond.changes;
        if (leaves.any!((ref const row) => row.targets.shape != Shape.caster && (row.aura == AuraKind.stun || row.aura == AuraKind.puppet)) && isHeavierOnOpen(form))
            return Bond.opens;
        if (form.flags.has(SpellFlag.usesAllPower) && leaves.any!((ref const row) => row.kind == EffectKind.energize && row.min > 0 && row.power == form.power))
            return Bond.fills;
        return form.marks && leaves.any!((ref const row) => row.aura == AuraKind.mark) ? Bond.marks : Bond.none;
    }

    /// It asks for the aura or the place that the other leaves, uses it up, or does more with it.
    private bool needs(const ref SpellDef left, const ref SpellDef form) const
    {
        if (form.flags.has(SpellFlag.needsBleeding) && left.state == TargetState.bleeding)
            return true;
        foreach (ref row; rules.effectsOf(form.id))
            if ((row.kind == EffectKind.spendAura || row.kind == EffectKind.heal || row.kind == EffectKind.moveShield || row.healsFriends || row.aura == AuraKind.sharesFate)
                && shareTag(row.affects, left.tags))
                return true;
        foreach (ref zone; rules.zonesOf(left.id))
            if (shareTag(zone.litBy, form.tags) || shareTag(zone.echoes, form.tags))
                return true;
        foreach (passive; passives)
        {
            foreach (ref row; rules.effectsOf(passive))
                if (row.against != TargetState.any && row.against == left.state && shareTag(row.affects, form.tags))
                    return true;
            foreach (ref row; rules.procsOf(passive))
                if (row.on.has(ProcOn.spell) && row.requiresAura == left.id && shareTag(row.tags, form.tags))
                    return true;
        }
        return false;
    }

    /// Its aura makes the other faster, stronger or sure, or it is ready again. What is good for nearly everything sets up nothing.
    private bool helps(ref const SpellEffectDef row, const ref SpellDef form) const
    {
        enum few = 3;
        const its = row.kind == EffectKind.resetCooldown || row.aura == AuraKind.sure || row.aura == AuraKind.treatsFrozen
            || (row.aura == AuraKind.modifierFlat || row.aura == AuraKind.modifierPercent) && row.property != SpellProperty.globalCooldown;
        return its && shareTag(row.affects, form.tags) && buttons.count!(button => shareTag(row.affects, rules.spell(button).tags)) <= few;
    }

    /// Itself, or what falls where it was aimed.
    private bool isHeavierOnOpen(const ref SpellDef form) const
    {
        bool heavier(SpellId id)
        {
            return rules.spell(id).openFactor != 1 && rules.effectsOf(id).any!((ref const row) => row.kind == EffectKind.schoolDamage && row.targets.shape != Shape.caster);
        }
        return heavier(form.id) || rules.zonesOf(form.id).any!((ref const zone) => zone.endSpell && heavier(zone.endSpell));
    }
}
