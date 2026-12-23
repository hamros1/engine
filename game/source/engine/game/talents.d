/// What a player chooses during a match. A talent is a passive spell or a new button, as in WoW. The rows open for everybody at once.
module engine.game.talents;

import engine.core.time : fromMs, Tick;
import engine.game.auras : addPassive, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, TalentGained;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

Tick opensAt(const Rules rules, TalentRowId row) pure
{
    return Tick.init + fromMs(rules.talentRow(row).opensMs);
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
SpellId spellOf(const Rules rules, TalentId id, Tick now) pure
{
    const def = rules.talent(id);
    return def.laterSpell && now >= Tick.init + fromMs(def.laterMs) ? def.laterSpell : def.spell;
}

bool isFor(const ref TalentDef def, ClassId class_) pure
{
    return !def.class_ || def.class_ == class_;
}

/// This row stays empty for a unit that has left it so.
bool isClosed(const ref TalentRowDef row, const ref Unit unit) pure
{
    return row.beforeFighting && unit.hasFought;
}

/// Why somebody may not choose a talent. Decided: something of its row is in force already.
enum ChoiceFailure : ubyte { none, unknown, otherClass, closed, decided, tooLate }

/// The only one that says so: for whoever plays, and for the computer. A row that has not opened yet is no reason, since one may plan.
ChoiceFailure whyNotChoose(const World world, const ref Unit unit, TalentId id)
{
    const def = world.rules.findTalent(id);
    if (!def)
        return ChoiceFailure.unknown;
    if (!isFor(*def, unit.class_))
        return ChoiceFailure.otherClass;
    if (isClosed(world.rules.talentRow(def.row), unit))
        return ChoiceFailure.closed;
    if (inRow(world.rules, unit.talents, def.row))
        return ChoiceFailure.decided;
    if (world.mode && def.laterSpell && world.now >= Tick.init + fromMs(def.laterMs))     // nobody gets what comes later without what comes before
        return ChoiceFailure.tooLate;
    return ChoiceFailure.none;
}

/// From a player, so nothing in it is trusted. While the row is closed the choice is only a plan and can change. Then it is final.
void choose(World world, ref Unit unit, TalentId id)
{
    if (whyNotChoose(world, unit, id) != ChoiceFailure.none)
        return;
    const row = world.rules.talent(id).row;
    unit.planned = unit.planned.filter!(other => world.rules.talent(other).row != row).array ~ id;
}

/// What was planned comes into force, in the order in which the rows open. Without a mode they stay closed: how old such a world is says nothing
/// about a player.
void openRows(World world, ref Unit unit)
{
    if (!world.mode || !unit.planned.length || !unit.alive)
        return;
    foreach (ref row; world.rules.tables.talentRows)
    {
        const id = inRow(world.rules, unit.planned, row.id);
        if (!id || opensAt(world.rules, row.id) > world.now)
            continue;
        unit.planned = unit.planned.filter!(other => other != id).array;
        unit.talents ~= id;
        const spell = spellOf(world.rules, id, world.now);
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
        if (!def.laterSpell || world.now != Tick.init + fromMs(def.laterMs))
            continue;
        const old = def.spell;
        removeAuras(world, unit, AuraEnd.replaced, (const ref aura) => aura.spell == old);
        addPassive(world.rules, unit, def.laterSpell, world.lastAuraId);
        refreshStats(world.rules, unit);
    }
}
