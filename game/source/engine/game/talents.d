/// What a player chooses during a match. A talent is a passive spell or a new button, as in WoW. The rows open for everybody at once.
module engine.game.talents;

import engine.core.time : fromMs, Tick;
import engine.game.auras : addPassive, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, TalentGained;
import engine.game.rounds : isBreak, isDealt, matchBegan;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

Tick opensAt(const World world, TalentRowId row)
{
    return matchBegan(world) + fromMs(world.rules.talentRow(row).opensMs);
}

/// Which one of this row, or none.
TalentId inRow(const Rules rules, const TalentId[] from, TalentRowId row) pure
{
    foreach (id; from)
        if (rules.talent(id).row == row)
            return id;
    return TalentId.init;
}

/// The spell that this talent is now.
SpellId spellOf(const World world, TalentId id)
{
    const def = world.rules.talent(id);
    return isLater(world, def) ? def.laterSpell : def.spell;
}

private bool isLater(const World world, const ref TalentDef def)
{
    return def.laterSpell && world.now >= world.rounds.begins + fromMs(def.laterMs);
}

bool isFor(const ref TalentDef def, ClassId class_) pure
{
    return !def.class_ || def.class_ == class_;
}

/// This row stays empty for a unit that has left it so. One that is dealt closes when the round begins, and opens before the next.
bool isClosed(const World world, const ref TalentRowDef row, const ref Unit unit)
{
    return isDealt(world, row) ? !isBreak(world) || !world.rules.tables.talents.canFind!(talent => talent.row == row.id && unit.offered.canFind(talent.id))
        : row.beforeFighting && unit.hasFought;
}

/// What this unit can choose from this row now, in the order in which it was dealt.
TalentId[] onOffer(const World world, const ref Unit unit, TalentRowId row)
{
    TalentId[] all;
    foreach (ref talent; world.rules.tables.talents)
        if (talent.row == row)
            all ~= talent.id;
    const dealt = isDealt(world, world.rules.talentRow(row));
    return (dealt ? unit.offered.dup : all).filter!(id => all.canFind(id) && whyNotChoose(world, unit, id) == ChoiceFailure.none).array;
}

/// Why somebody may not choose a talent. Closed: also what was not dealt to them. Decided: something of its row is in force already.
enum ChoiceFailure : ubyte { none, unknown, otherClass, closed, decided, tooLate }

/// The only one that says so: for whoever plays, and for the computer. A row that has not opened yet is no reason, since one may plan.
ChoiceFailure whyNotChoose(const World world, const ref Unit unit, TalentId id)
{
    const def = world.rules.findTalent(id);
    if (!def)
        return ChoiceFailure.unknown;
    if (!isFor(*def, unit.class_))
        return ChoiceFailure.otherClass;
    const row = world.rules.talentRow(def.row);
    if (isClosed(world, row, unit))
        return ChoiceFailure.closed;
    if (isDealt(world, row))
        return unit.offered.canFind(id) ? ChoiceFailure.none : ChoiceFailure.closed;
    if (inRow(world.rules, unit.talents, def.row))
        return ChoiceFailure.decided;
    if (world.mode && isLater(world, *def))     // nobody gets what comes later without what comes before
        return ChoiceFailure.tooLate;
    return ChoiceFailure.none;
}

/// From a player, so nothing in it is trusted. While the row is closed the choice is only a plan and can change. Then it is final.
/// None takes back what was planned of the cards that are on offer now.
void choose(World world, ref Unit unit, TalentId id)
{
    if (!id)
    {
        unit.planned = unit.planned.filter!((other) {
            const row = world.rules.talentRow(world.rules.talent(other).row);
            return !isDealt(world, row) || isClosed(world, row, unit);
        }).array;
        return;
    }
    if (whyNotChoose(world, unit, id) != ChoiceFailure.none)
        return;
    const row = world.rules.talent(id).row;
    unit.planned = unit.planned.filter!(other => world.rules.talent(other).row != row).array ~ id;
}

/// What was planned comes into force, in the order in which the rows open. Never in a break. Without a mode they stay closed: how old such a world is says nothing
/// about a player.
void openRows(World world, ref Unit unit)
{
    if (!world.mode || !unit.planned.length || !unit.alive)
        return;
    foreach (ref row; world.rules.tables.talentRows)
    {
        const id = inRow(world.rules, unit.planned, row.id);
        if (!id || opensAt(world, row.id) > world.now)
            continue;
        unit.planned = unit.planned.filter!(other => other != id).array;
        unit.talents ~= id;
        const spell = spellOf(world, id);
        if (world.rules.isPassive(spell))
            addPassive(world.rules, unit, spell, world.lastAuraId);
        refreshStats(world.rules, unit);
        world.emit(TalentGained(unit.id, id));
    }
}

/// A talent that becomes another passive does so in the step when its time comes.
void ripen(World world, ref Unit unit)
{
    foreach (id; unit.talents)
    {
        const def = world.rules.talent(id);
        if (!def.laterSpell || world.now != world.rounds.begins + fromMs(def.laterMs))
            continue;
        const old = def.spell;
        removeAuras(world, unit, AuraEnd.replaced, (const ref aura) => aura.spell == old);
        addPassive(world.rules, unit, def.laterSpell, world.lastAuraId);
        refreshStats(world.rules, unit);
    }
}
