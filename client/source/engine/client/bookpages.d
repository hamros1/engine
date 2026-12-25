/// What the spellbook shows of a unit: its abilities under their headings, the signs for what else they do, and which belong together. Ours.
module engine.client.bookpages;

import engine.client.bookrows : Category;
import engine.client.combos : Combo, combosOf;
import engine.client.looks : Looks;
import engine.client.tooltips : Tooltips;
import engine.client.turns : noteOf, turnsOf;
import engine.game.defs;
import engine.game.forms : baseOf, hasButton;
import engine.game.rules : Rules;
import engine.game.spirits : isPart;
import engine.game.talents : isFor, isPlain;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.uimodel.views : BookHeading, BookSign, BookView;
import std.algorithm : canFind, filter, map, sort, SwapStrategy;
import std.array : array;
import std.traits : EnumMembers;

@safe:

/// Keeps the pages of the last class and talents that were asked for: the window asks for every picture.
package struct BookPages
{
    private ClassId class_;
    private ubyte level;
    private const(TalentId)[] talents;
    private BookView[] pages;

@safe:

    /// Without tips there are no notes, signs and combos.
    BookView[] of(const Looks looks, Tooltips tips, const World world, const ref Unit unit)
    {
        if (unit.class_ != class_ || unit.level != level || unit.talents != talents)
        {
            class_ = unit.class_;
            level = unit.level;
            talents = unit.talents.dup;
            pages = pagesOf(looks, tips, world, unit);
        }
        return pages;
    }
}

/// By category, and in each in the order of the rows, first those of the class and then every button that a talent can give. Of passives only those that
/// the unit has, and of what a spirit borrows from another class too. An ability without a look is not shown.
private BookView[] pagesOf(const Looks looks, Tooltips tips, const World world, const ref Unit unit)
{
    const rules = world.rules;
    const passives = passivesOf(rules, unit);
    SpellId[] spells;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == unit.class_ && row.level <= unit.level)
            spells ~= row.spell;
    foreach (ref row; rules.tables.talents)
        if (isFor(row, unit.class_) && (rules.isPassive(row.spell) || isPart(rules, row.id) ? unit.talents.canFind(row.id) && !isPlain(rules, row.id) : true))
            spells ~= row.spell;
    Combo[SpellId] combos;
    if (tips)
        combos = combosOf(rules, looks.book, passives, spells.filter!(id => hasButton(world, unit, id)).array);
    BookView[] book;
    ubyte[] places;
    foreach (id; spells)
        if (const look = looks.spell(id))
        {
            const category = categoryOf(looks, rules, id);
            BookView one = {spell: id.value, title: look.title, picture: look.picture, passive: rules.isPassive(id),
                ownKey: rules.directionalSpell(unit.class_, unit.level) == id, missing: !rules.isPassive(id) && !hasButton(world, unit, id)};
            if (category != Category.none)
            {
                const words = &looks.book.look(category);
                one.heading = BookHeading(words.title, words.question, words.sign);
            }
            if (tips && !one.passive)
            {
                one.note = tips.noteOf(world, unit, id);
                one.signs = signsOf(looks, world, unit, passives, id);
            }
            if (const combo = id in combos)
            {
                one.first = combo.first.map!(other => other.value).array;
                one.then = combo.then.map!(other => other.value).array;
            }
            book ~= one;
            places ~= category;
        }
    size_t[] order;
    foreach (i; 0 .. book.length)
        order ~= i;
    order.sort!((a, b) => places[a] < places[b], SwapStrategy.stable);
    return order.map!(i => book[i]).array;
}

private SpellId[] passivesOf(const Rules rules, const ref Unit unit)
{
    SpellId[] all;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == unit.class_ && row.level <= unit.level && rules.isPassive(row.spell))
            all ~= row.spell;
    foreach (id; unit.talents)
        if (rules.isPassive(rules.talent(id).spell))
            all ~= rules.talent(id).spell;
    return all;
}

private Category categoryOf(const Looks looks, const Rules rules, SpellId id)
{
    if (rules.isPassive(id))
        return Category.always;
    const row = looks.book.of(id);
    return row ? row.category : Category.none;
}

/// What the ability does besides its main job, by its row and by what its button can become. A form that a passive has put there for good is the ability itself.
private BookSign[] signsOf(const Looks looks, const World world, const ref Unit unit, const SpellId[] passives, SpellId id)
{
    const own = looks.book.of(id);
    if (!own)
        return null;
    string[Category] by;                /// whose doing it is
    void add(Category category, SpellId whose)
    {
        if (category != own.category && category !in by)
            by[category] = looks.spell(whose).title;
    }
    void addAll(SpellId whose)
    {
        if (const row = looks.book.of(whose))
            foreach (category; EnumMembers!Category)
                if (row.also.has(category) || row.category == category)
                    add(category, whose);
    }
    addAll(id);
    foreach (passive; passives)
        foreach (ref row; world.rules.effectsOf(passive))
            if (row.aura == AuraKind.overrides && !row.needsPower && !row.whenEmpty && baseOf(world.rules.spell(row.triggerSpell)) == id)
                addAll(row.triggerSpell);
    foreach (turn; turnsOf(world, looks, unit, id))
        if (const row = looks.book.of(turn.into))
            add(row.category, turn.into);
    BookSign[] signs;
    foreach (category; EnumMembers!Category)
        if (const whose = category in by)
        {
            const words = &looks.book.look(category);
            signs ~= BookSign(words.title, words.sign, *whose ~ " " ~ words.also);
        }
    return signs;
}
