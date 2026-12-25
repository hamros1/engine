/// What the windows show: the spellbook, the talents and the stats.
module engine.client.pages;

import engine.client.looks : Looks;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.defs;
import engine.game.forms : buttonsOf;
import engine.game.rules : Rules;
import engine.game.spirits : shownOf;
import engine.game.talents : isKept, isPlain, isVow;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.uimodel.views : BookView, ControlView, RoundsView, StatView, TalentRowView, TalentView;
import std.uni : sicmp;

@safe:

/// In the order of the rows. The buttons of talents come last, and of what a spirit borrows from another class only that of whoever wears it. An ability without a look is not shown.
package BookView[] bookOf(const Looks looks, const Rules rules, const ref Unit unit)
{
    import engine.game.spirits : isPart;
    import engine.game.talents : isFor;
    import std.algorithm : canFind;
    const class_ = unit.class_, level = unit.level;
    BookView[] book;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == class_ && row.level <= level)
            if (const look = looks.spell(row.spell))
                book ~= BookView(row.spell.value, look.title, look.picture, rules.isPassive(row.spell),
                    rules.directionalSpell(class_, level) == row.spell);
    foreach (ref row; rules.tables.talents)
        if (isFor(row, class_) && !rules.isPassive(row.spell) && (!isPart(rules, row.id) || unit.talents.canFind(row.id)))
            if (const look = looks.spell(row.spell))
                book ~= BookView(row.spell.value, look.title, look.picture);
    return book;
}

/// Those that count around an ordinary value. The rest of a class's stats concern no player.
package StatView[] statsOf(const Rules rules, const ref Unit unit)
{
    import std.algorithm : any;
    import std.conv : text;
    StatView[] stats;
    foreach (ref row; rules.tables.classStats)
        if (row.class_ == unit.class_ && row.level == unit.level && rules.tables.statConversions.any!(c => c.from == row.stat && c.around))
            stats ~= StatView(text(row.stat), cast(int) row.value);
    return stats;
}

package TalentRowView[] talentsOf(const Looks looks, const World world, const ref Unit unit)
{
    import engine.game.leaning : isPaired;
    import engine.game.spirits : isPart, mostOf;
    import engine.game.talents : isFor, opensAt;
    import std.algorithm : any, canFind;
    TalentRowView[] rows;
    if (world.ended)
        return rows;
    foreach (ref row; world.rules.tables.talentRows)
    {
        if (mostOf(world.rules, row.id) > 1 || isPaired(world.rules, row.id))
            continue;                       // spirits and natures have windows of their own
        const inCalm = row.moment == ChoiceMoment.inCalm;
        const opens = opensAt(world, row.id), now = world.mode ? world.now : Tick.init;     // without a match it has not begun
        TalentRowView view = {opensIn: !inCalm && opens > now ? (opens - now).count / float(ticksPerSecond) : 0, isKept: inCalm, inMatch: world.mode.value != 0};
        foreach (ref talent; world.rules.tables.talents)
            if (isFor(talent, unit.class_) && talent.row == row.id && !isPart(world.rules, talent.id))
                if (const look = looks.spell(talent.spell))
                    view.options ~= TalentView(talent.id.value, talent.spell.value, look.title, look.picture,
                        unit.talents.canFind(talent.id), unit.planned.canFind(talent.id));
        if (!view.options.length)
            continue;
        view.isVow = isVow(world.rules, TalentId(view.options[0].talent));
        if (!view.options.any!((ref const one) => one.chosen))      // whoever has chosen no technique has the button as it always was
            foreach (ref one; view.options)
                one.chosen = isPlain(world.rules, TalentId(one.talent));
        rows ~= view;
    }
    return rows;
}

package RoundsView roundsOf(const World world, ubyte side)
{
    import engine.game.rounds : modeOf;
    import std.algorithm : max;
    if (!world.rounds.number)
        return RoundsView.init;
    RoundsView view = {number: world.rounds.number, toWin: modeOf(world).roundsToWin};
    foreach (i, won; world.rounds.won)
        if (i == side)
            view.mine = won;
        else
            view.theirs = max(view.theirs, won);
    return view;
}

/// The technique and the vow of this unit. A mark grows for a moment when a round begins.
package ControlView[] vowsOf(const Looks looks, const World world, const ref Unit unit)
{
    import std.algorithm : any, clamp;
    ControlView[] marks;
    const since = world.rounds.number ? (world.now - world.rounds.begins).count / float(ticksPerSecond) : 1;
    foreach (id; shownOf(world.rules, unit.talents))       // of the spirits only those that others see too
        if (isKept(world.rules, id) && !isPlain(world.rules, id))
        {
            const def = world.rules.talent(id);
            const now = def.laterSpell && unit.auras.any!(aura => aura.spell == def.laterSpell) ? def.laterSpell : def.spell;
            if (const look = looks.spell(now))
            {
                ControlView mark = {picture: look.picture, spell: now.value, fresh: since < 0 ? 0 : clamp(1 - since, 0, 1)};
                marks ~= mark;
            }
        }
    return marks;
}

/// Does a mark over the frame show this aura already? Then no list has it too.
package bool isMarked(const World world, const ref Unit unit, SpellId spell)
{
    import std.algorithm : any;
    return unit.talents.any!((id) {
        const talent = world.rules.talent(id);
        return (talent.spell == spell || talent.laterSpell == spell) && isKept(world.rules, id);
    });
}

/// The ability that this class calls so. Large and small letters are the same, as in WoW.
package SpellId named(const Looks looks, const Rules rules, ClassId class_, const(char)[] title)
{
    foreach (id; buttonsOf(rules, class_, ubyte.max))
        if (const look = looks.spell(id))
            if (!sicmp(look.title, title))
                return id;
    return SpellId.init;
}
