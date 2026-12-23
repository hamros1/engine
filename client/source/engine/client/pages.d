/// What the windows show: the spellbook, the talents and the stats.
module engine.client.pages;

import engine.client.looks : Looks;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.defs;
import engine.game.forms : buttonsOf;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.uimodel.views : BookView, CardView, ControlView, OfferView, RoundsView, StatView, TalentRowView, TalentView;
import std.uni : sicmp;

@safe:

/// In the order of the rows. The buttons of talents come last. An ability without a look is not shown.
package BookView[] bookOf(const Looks looks, const Rules rules, ClassId class_, ubyte level)
{
    BookView[] book;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == class_ && row.level <= level)
            if (const look = looks.spell(row.spell))
                book ~= BookView(row.spell.value, look.title, look.picture, rules.isPassive(row.spell),
                    rules.directionalSpell(class_, level) == row.spell);
    foreach (ref row; rules.tables.talents)
        if (row.class_ == class_ && !rules.isPassive(row.spell))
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
    import engine.game.rounds : isDealt;
    import engine.game.talents : isClosed, isFor, opensAt;
    import std.algorithm : canFind;
    TalentRowView[] rows;
    if (world.ended)
        return rows;
    foreach (ref row; world.rules.tables.talentRows)
    {
        const opens = opensAt(world, row.id), now = world.mode ? world.now : Tick.init;     // without a match it has not begun
        TalentRowView view = {opensIn: opens > now ? (opens - now).count / float(ticksPerSecond) : 0, mayStayEmpty: row.beforeFighting, closed: isClosed(world, row, unit)};
        const dealt = isDealt(world, row);          // then what one has, and beside it what is on offer
        view.deals = dealt && !view.closed;
        foreach (ref talent; world.rules.tables.talents)
            if (isFor(talent, unit.class_) && talent.row == row.id && (!dealt || unit.talents.canFind(talent.id) || !view.closed && unit.offered.canFind(talent.id)))
                if (const look = looks.spell(talent.spell))
                    view.options ~= TalentView(talent.id.value, talent.spell.value, look.title, look.picture,
                        unit.talents.canFind(talent.id), unit.planned.canFind(talent.id));
        if (view.options.length)
            rows ~= view;
    }
    return rows;
}

/// The cards before a round. TextOf gives what stands under the title of an ability.
package OfferView offerOf(const Looks looks, const World world, const ref Unit unit, scope string delegate(SpellId spell) @safe textOf)
{
    import engine.game.rounds : isBreak, modeOf;
    import std.algorithm : canFind;
    OfferView offer;
    if (world.ended || !isBreak(world))
        return offer;
    foreach (id; unit.offered)
    {
        const talent = world.rules.talent(id);
        if (const look = looks.spell(talent.spell))
            offer.cards ~= CardView(id.value, look.title, look.picture, textOf(talent.spell), unit.planned.canFind(id));
    }
    offer.left = (world.rounds.begins - world.now).count / float(ticksPerSecond);
    offer.total = modeOf(world).breakMs / 1000f;
    return offer;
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

/// Everybody sees what somebody has taken. The marks grow for a moment when the round begins.
package ControlView[] vowsOf(const Looks looks, const World world, const ref Unit unit)
{
    import engine.game.talents : spellOf;
    import std.algorithm : clamp;
    ControlView[] marks;
    const since = world.rounds.number ? (world.now - world.rounds.begins).count / float(ticksPerSecond) : 1;
    foreach (id; unit.talents)
        if (world.rules.talentRow(world.rules.talent(id).row).moment == ChoiceMoment.eachRound)
            if (const look = looks.spell(spellOf(world, id)))
            {
                ControlView mark = {picture: look.picture, spell: spellOf(world, id).value, fresh: since < 0 ? 0 : clamp(1 - since, 0, 1)};
                marks ~= mark;
            }
    return marks;
}

/// Does a mark over the frame show this aura already? Then no list has it too.
package bool isMarked(const World world, const ref Unit unit, SpellId spell)
{
    import std.algorithm : any;
    return unit.talents.any!((id) {
        const talent = world.rules.talent(id);
        return (talent.spell == spell || talent.laterSpell == spell) && world.rules.talentRow(talent.row).moment == ChoiceMoment.eachRound;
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
