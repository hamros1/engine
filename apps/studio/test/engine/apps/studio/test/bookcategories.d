/// Where each ability stands in the spellbook, and that it is true: on the real rows of both sets.
module engine.apps.studio.test.bookcategories;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.bookrows : Category, checkBook;
import engine.core.flags : Flags;
import engine.game.defs;
import engine.game.forms : buttonsOf;
import engine.game.modifiers : shareTag;
import engine.game.rules : Rules;
import std.algorithm : any, canFind, filter, map;
import std.array : array;
import std.conv : text;
import std.exception : collectExceptionMsg;
import std.range : iota;

/// The ten specs that are ours.
package enum ourClasses = iota(3u, 13u).map!(id => ClassId(id)).array;

unittest // An ability without a category is refused, in both sets, and so is a form of one, and a category for what is always active.
{
    foreach (set; ["wow", "free"])
    {
        const content = Content.named("../..", set);
        const rules = new Rules(content.load!Tables);
        auto rows = content.load!LookTables;
        checkBook(rules, looksOf(rows));
        const all = rows.spellCategories;
        rows.spellCategories = all[1 .. $].dup;
        assert(collectExceptionMsg(checkBook(rules, looksOf(rows))).canFind("has no category"));
    }
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    auto rows = content.load!LookTables;
    const all = rows.spellCategories.dup;
    const reel = rules.tables.spells.filter!(spell => rows.spellLooks.any!(look => look.spell == spell.id && look.title == "Reel")).front.id;
    rows.spellCategories = all.filter!(row => row.spell != reel).array.dup;
    assert(collectExceptionMsg(checkBook(rules, looksOf(rows))).canFind("Reel"));
    rows.spellCategories = all.dup;
    rows.spellCategories[0].category = Category.none;       // a row that does not say it
    assert(collectExceptionMsg(checkBook(rules, looksOf(rows))).canFind("has no category"));
    // Harden defends. One that does four other things too has no place for the fourth sign, also when a form of it does them.
    const harden = rules.tables.spells.filter!(spell => rows.spellLooks.any!(look => look.spell == spell.id && look.title == "Harden") && !spell.formOf).front.id;
    foreach (four; [false, true])
    {
        rows.spellCategories = all.dup;
        foreach (ref row; rows.spellCategories)
            if (row.spell == harden)
            {
                row.also = Flags!Category(Category.attack, Category.burst, Category.control);
                if (four)
                    row.also.add(Category.movement);
            }
        const reason = collectExceptionMsg(checkBook(rules, looksOf(rows)));
        assert(four ? reason.canFind("4 other things") : reason is null, reason);
    }
    rows.spellCategories = all.dup;
    rows.spellCategories[0].spell = rules.tables.talents.filter!(row => rules.isPassive(row.spell)).front.spell;
    assert(collectExceptionMsg(checkBook(rules, looksOf(rows))).length);
}

unittest // Every one of our specs has an attack, a burst, control, a defence and a way to move. Only the three healers save friends.
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    const looks = looksOf(content.load!LookTables);
    foreach (class_; ourClasses)
    {
        bool has(Category category) => buttonsOf(rules, class_, 80).any!(id => looks.spell(id) && looks.book.of(id).category == category);
        foreach (category; [Category.attack, Category.burst, Category.control, Category.defence, Category.movement])
            assert(has(category), text(class_.value, " has no ", category));
        assert(has(Category.healing) == [6, 11, 12].canFind(class_.value), text(class_.value));
    }
}

unittest // What one presses all the time has no cooldown, and what an ability is said to do besides, the rules do too.
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    const looks = looksOf(content.load!LookTables);
    string[] wrong;
    foreach (class_; ourClasses)
        foreach (id; buttonsOf(rules, class_, 80).filter!(id => looks.spell(id)))
        {
            const row = looks.book.of(id);
            const title = looks.spell(id).title;
            assert(row.category != Category.attack || !rules.spell(id).cooldownMs, title);
            foreach (category; [Category.control, Category.defence, Category.movement, Category.healing])
                if ((row.category == category || row.also.has(category)) && !does(rules, class_, id, category))
                    wrong ~= text(title, " is no ", category);
        }
    assert(!wrong.length, text(wrong));
}

/// A ring that hurts whoever crosses it holds them in. By its own rows, by what those and the passives of the class set off, and by its places.
private bool does(const Rules rules, ClassId class_, SpellId id, Category category)
{
    SpellId[] all;
    void add(SpellId spell)
    {
        if (!spell || all.canFind(spell))
            return;
        all ~= spell;
        foreach (ref row; rules.effectsOf(spell))
            if (row.aura != AuraKind.overrides)
                add(row.triggerSpell);
        foreach (ref row; rules.procsOf(spell))
            add(row.trigger);
        foreach (ref zone; rules.zonesOf(spell))
            foreach (its; [zone.enemySpell, zone.litSpell, zone.endSpell, zone.crossSpell, zone.friendSpell])
                add(its);
    }
    add(id);
    foreach (ref known; rules.tables.classSpells)
        if (known.class_ == class_ && rules.isPassive(known.spell))
            foreach (ref row; rules.procsOf(known.spell))
                if (row.on.has(ProcOn.spell) && shareTag(row.tags, rules.spell(id).tags))
                    add(row.trigger);
    bool zoneDoes(ref const SpellZoneDef zone)
    {
        return category == Category.control && (zone.pushYards || zone.pullSpeed || zone.crossSpell) || category == Category.movement && zone.returns
            || (category == Category.defence || category == Category.healing) && (zone.softens || zone.hides);
    }
    return all.any!(spell => rules.zonesOf(spell).any!zoneDoes || rules.effectsOf(spell).any!((ref const row) => does(row, category)));
}

private bool does(ref const SpellEffectDef row, Category category)
{
    const others = row.targets.shape != Shape.caster, friends = row.targets.shape == Shape.ally || row.targets.shape == Shape.allies;
    with (EffectKind) with (AuraKind) switch (category)
    {
    case Category.control:
        return others && !friends && ([stun, lost, root, hold, speedDown, silence, pacifySilence, blind, puppet, eats, tether, noSteps, noUse, grounded].canFind(row.aura)
            || [interruptCast, jamLast, knockBack, pull].canFind(row.kind) || row.direction == DisplaceDirection.awayFromCaster)
            || row.aura == brands || row.aura == counter && row.locksMs;
    case Category.defence:
        return [absorb, schoolImmunity, counter, fends, aloft, stealth, sharesFate].canFind(row.aura) || row.kind == removeMechanics;
    case Category.movement:
        return !friends && ([displace, pull, stepBack, stepBehind, swapPlaces].canFind(row.kind) || [speedUp, unslowed, anchors].canFind(row.aura) || row.aura == modStat && row.stat == Stat.runBonus);
    case Category.healing:
        return row.healsBack || row.healsFriends || friends && ([heal, moveShield, dispel, turnBack, raise, pull].canFind(row.kind)
            || [periodicHeal, absorb, savesFromDeath, sharesPain, healWhenHit].canFind(row.aura)) || row.aura == leech;
    default:
        return false;
    }
}
