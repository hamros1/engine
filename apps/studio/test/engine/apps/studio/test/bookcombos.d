/// What the spellbook shows of each of our specs: the order, the signs, and which abilities light up together. Every link was looked up in the rows.
module engine.apps.studio.test.bookcombos;

import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.bookcategories : ourClasses;
import engine.apps.studio.test.livingweapon : duel;
import engine.apps.studio.test.tooltips : testFonts, tipsOf;
import engine.assets.content : Content;
import engine.client.combos : mostLit;
import engine.client.models : Models, PlateChoice;
import engine.client.spellbook : SpellBook;
import engine.core.math : Vec4;
import engine.game.auras : addPassive;
import engine.game.defs;
import engine.game.spirits : isPart, SetFailure, whyNotWear;
import engine.game.unit : UnitId;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui;
import engine.uimodel.views : BookView;
import std.algorithm : any, canFind, count, filter, map, uniq;
import std.array : array, join;
import std.conv : text;
import std.typecons : tuple;

private const(LookTables) rowsOf()
{
    return Content.named("../..", "free").load!LookTables;
}

/// The book of somebody with these talents, by title. All: with every one that they can choose of each row, the passive one where there is one.
package const(BookView)[] bookOf(ClassId class_, const string[] chosen = null, bool all = false)
{
    auto w = duel(class_, 3, ClassId(3));
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    const looks = looksOf(rows), me = UnitId(1);
    void give(const TalentDef talent)
    {
        w.unit(me).talents ~= talent.id;
        if (w.rules.isPassive(talent.spell))
            addPassive(w.rules, w.unit(me), talent.spell, w.lastAuraId);
    }
    foreach (ref row; w.rules.tables.talentRows)
    {
        auto theirs = w.rules.tables.talents.filter!(one => (!one.class_ || one.class_ == class_) && one.row == row.id && looks.spell(one.spell)
            && (!isPart(w.rules, one.id) || whyNotWear(w.rules, class_, [one.id]) == SetFailure.none)).array;
        foreach (one; theirs.filter!(one => chosen.canFind(looks.spell(one.spell).title)))
            give(one);
        if (all && theirs.length)
        {
            const passive = theirs.filter!(one => w.rules.isPassive(one.spell)).array;
            give(passive.length ? passive[$ - 1] : theirs[0]);
        }
    }
    auto models = new Models(looks, hudOf(rows, content).colourNames, tipsOf(w), w);
    const bar = barOf(rows, class_);
    return models.view(w, me, UnitId(2), UnitId.init, bar, PlateChoice(false)).book.dup;
}

private const(BookView) named(const BookView[] book, string title)
{
    return book.filter!(one => one.title == title).front;
}

private string titles(const BookView[] book, const uint[] spells)
{
    return spells.map!(id => book.filter!(one => one.spell == id).front.title).join(", ");
}

unittest // Each spec: what sets this up, and what it sets up
{
    static struct Case
    {
        uint class_;
        string ability, first, then;
        string[] talents;
    }
    foreach (ref c; [
        Case(3, "Impale", "Slash, Lash, Harden, Change Shape, Bone Forest"),        // the third Slash, the meal, the stored blows, the shapes, the stun
        Case(3, "Half Monster", "", "Slash, Rend, Impale", ["Half Monster"]),
        Case(4, "Beam", "Shard, Pin"),                                              // its stacks, the stun
        Case(4, "Beam", "Infest, Shard, Pin", "", ["Hungry Beam"]),
        Case(4, "Lunge", "Tether"),                                                 // a row
        Case(5, "Core Shot", "Hamstring, Heat Sink"),                               // Shock Palm, the Heat
        Case(5, "Vent", "Launcher, Heat Sink"),                                     // a row, the Heat
        Case(5, "Strike", "", "Pile Bunker"),
        Case(6, "Regrow", "Graft"),
        Case(6, "Give Armour", "Harden"),
        Case(7, "Overload", "Virus, Oil, Puppet"),
        Case(7, "Puppet", "Virus", "Overload"),
        Case(8, "Execute", "Cut, Chain, Seal", "Cut"),                              // the marks, and Hundred Cuts after it
        Case(8, "Cursed Blade", "", "Cut"),
        Case(9, "Command", "Circle, Hex, Seal, Wreath"),                            // a row, the marks
        Case(9, "Circle", "Hex, Seal, Wreath", "Command, Shared Fate", ["Shared Fate"]),
        Case(10, "Meteor", "Gravity, Debris, Grip, Shockwave, Catch"),              // a row, the second Meteor, the hold, the rubble
        Case(11, "Detonate", "Seal, Hex, Ward, Tithe"),
        Case(12, "Push", "Pulse, Shield"),
        Case(12, "Slam", "Grip", "", ["Slam"]),
        ])
    {
        const book = bookOf(ClassId(c.class_), c.talents);
        const one = book.named(c.ability);
        assert(book.titles(one.first) == c.first && book.titles(one.then) == c.then, text(c, " but ", book.titles(one.first), " / ", book.titles(one.then)));
    }
}

unittest // Never more than five, never itself, never one that the unit does not have, and nothing for what is always active
{
    foreach (class_; ourClasses)
        foreach (all; [false, true])
        {
            const book = bookOf(class_, null, all);
            assert(book.any!(one => one.first.length > 0), text(class_.value));
            foreach (ref one; book)
            {
                auto lit = one.first ~ one.then.filter!(id => !one.first.canFind(id)).array;
                assert(lit.length <= mostLit && !lit.canFind(one.spell), one.title);
                assert(!one.passive || !lit.length, one.title);
            }
        }
    assert(!bookOf(ClassId(4)).named("Split Off").then.length);             // not chosen
}

unittest // The ability of a talent that one does not have can be neither used nor taken, and lights nothing. With the talent it is like the others.
{
    const plain = bookOf(ClassId(3));
    assert(plain.named("Half Monster").missing && !bookOf(ClassId(3), ["Half Monster"]).named("Half Monster").missing);
    foreach (class_; ourClasses)
        foreach (all; [false, true])
        {
            const book = bookOf(class_, null, all);
            assert(all || book.any!(one => one.missing), text(class_.value));
            foreach (ref one; book)
            {
                assert(one.movable == (!one.missing && !one.passive && !one.ownKey), one.title);
                if (one.missing)
                    assert(!one.passive && !one.first.length && !one.then.length
                        && !book.any!(other => other.first.canFind(one.spell) || other.then.canFind(one.spell)), one.title);
            }
        }
    // Paler, all but the line that says why
    const rows = rowsOf();
    auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
    ui.resize(1600, 900, testFonts(rows));
    auto window = new SpellBook(ui);
    window.open(ui, true);
    Vec4[3] colours = Vec4(1, 1, 1, 1);
    foreach (ref c; [tuple("Impale", 1f), tuple("Half Monster", 0.4f)])
    {
        window.show(ui, plain, [-1, -1], colours);
        const picture = AssetId.of(plain.named(c[0]).picture);
        assert(ui.draw().quads.filter!(quad => quad.picture == picture).front.colour.w == c[1], c[0]);
    }
}

unittest // Every sign stands right after the title of its own ability, and inside its place
{
    const rows = rowsOf();
    foreach (class_; ourClasses)
    {
        const book = bookOf(class_, null, true);
        auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
        ui.resize(1600, 900, testFonts(rows));
        auto window = new SpellBook(ui);
        window.open(ui, true);
        Vec4[3] colours = Vec4(1, 1, 1, 1);
        window.show(ui, book, [-1, -1], colours);
        ui.draw();
        size_t seen;
        foreach (y; 0 .. 900)
            foreach (x; 0 .. 460)
            {
                const float[2] at = [x, y];
                const sign = window.signUnder(ui, at);
                if (!sign.title.length)
                    continue;
                ++seen;
                const place = ui.placeOf(ui.clickableAt(at));
                assert(x < place.x + (190 - 14) * ui.unit, text(window.under(ui, at).title, " ", x));      // clear of the icon beside it
            }
        assert(seen > 0 || !book.any!(one => one.signs.length > 0), text(class_.value));
    }
}

unittest // The signs, with the name of whatever does it
{
    const rend = bookOf(ClassId(3)).named("Rend");
    assert(rend.signs.map!(sign => sign.title).array == ["Burst", "Movement"]);
    assert(rend.signs[1].text == "Haul also takes you somewhere else, or brings the enemy near.", rend.signs[1].text);
    assert(rend.signs.map!(sign => sign.picture).array == ["sign-burst.rgba", "sign-movement.rgba"]);
    const cocoon = bookOf(ClassId(6)).named("Cocoon");
    assert(cocoon.signs.map!(sign => sign.title).array == ["Control", "Defence"]);
    foreach (class_; ourClasses)
        foreach (ref one; bookOf(class_, null, true))
            assert(one.signs.length <= 3 && !one.signs.canFind!(sign => sign.title == one.heading.title), one.title);
}

unittest // The same order for everybody, each heading once, and with the most passives the book still ends above the player's own frame: 80 high and 14 above the edge of 853
{
    const rows = rowsOf();
    foreach (class_; ourClasses)
    {
        const book = bookOf(class_, null, true);
        const heads = book.map!(one => one.heading.title).uniq.array;
        assert(heads == ["Attack", "Burst", "Control", "Defence", "Movement", "Healing", "Always active"].filter!(name => heads.canFind(name)).array, text(heads));
        auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
        ui.resize(1600, 900, testFonts(rows));
        auto window = new SpellBook(ui);
        window.open(ui, true);
        Vec4[3] colours = Vec4(1, 1, 1, 1);
        window.show(ui, book, [-1, -1], colours);
        ui.draw();
        const place = ui.placeOf(ui.clickableAt([20, 450]));
        assert(place.x >= 0 && place.y >= 0 && place.w <= 759 * ui.unit && place.z <= 424 * ui.unit + 1, text(class_.value, " ", place));
    }
}

unittest // Pointing: a whole frame on what comes first, corners on what comes after, and words under both. A sign says what it means.
{
    const rows = rowsOf();
    auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
    ui.resize(1600, 900, testFonts(rows));
    auto window = new SpellBook(ui);
    window.open(ui, true);
    Vec4[3] colours = Vec4(1, 1, 1, 1);
    const book = bookOf(ClassId(5));
    float[2] pointer = [-1, -1];
    size_t drawn(string picture)
    {
        window.show(ui, book, pointer, colours);
        ui.draw();                              // finds the places
        window.show(ui, book, pointer, colours);
        return ui.draw().quads.count!(quad => quad.picture == AssetId.of(picture));
    }
    assert(!drawn("sign-first.rgba") && !drawn("sign-then.rgba"));
    // Somewhere in the window where this is true
    void find(bool delegate(float[2]) isThere)
    {
        foreach (y; 0 .. 900)
            foreach (x; 0 .. 460)
                if (isThere([x, y]))
                {
                    pointer = [x, y];
                    return;
                }
        assert(0);
    }
    find(at => window.under(ui, at) && window.under(ui, at).title == "Heat Sink");
    assert(drawn("sign-then.rgba") == 4 && !drawn("sign-first.rgba"));                      // Launcher, Vent, Overdrive, Core Shot
    assert(!window.signUnder(ui, pointer).title.length);
    find(at => window.under(ui, at) && window.under(ui, at).title == "Vent");
    assert(drawn("sign-first.rgba") == 2 && !drawn("sign-then.rgba"));                      // Launcher, Heat Sink
    find(at => window.under(ui, at) && window.under(ui, at).title == "Launcher" && window.signUnder(ui, at).title.length);
    assert(window.signUnder(ui, pointer).title == "Control" && window.signUnder(ui, pointer).description == "Launcher also slows, holds, throws or stops an enemy.");
}
