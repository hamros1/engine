/// What a player chooses. A talent is a passive spell or a new button, as in WoW, and its rows open during a match for everybody at once. A vow and a technique are chosen in calm.
module engine.game.talents;

import engine.core.time : fromMs, Tick;
import engine.game.auras : addPassive, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, TalentGained;
import engine.game.rounds : matchBegan;
import engine.game.leaning : isPaired;
import engine.game.rules : Rules;
import engine.game.spirits : alreadyWorn, doze, onlyWhole, mostOf, settle, spiritOf, wearsWhole;
import engine.game.stats : refreshStats;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : any, canFind, filter;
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

/// Chosen in calm, and kept with the character: a vow or a technique. Also of a number that is in no row.
bool isKept(const Rules rules, TalentId id) pure
{
    const def = rules.findTalent(id);
    return def && rules.talentRow(def.row).moment == ChoiceMoment.inCalm;
}

/// The button as it always was: what one has who has chosen no technique.
bool isPlain(const Rules rules, TalentId id) pure
{
    import std.algorithm : all;
    return isKept(rules, id) && rules.effectsOf(rules.talent(id).spell).all!((ref const effect) => effect.aura == AuraKind.counts);
}

/// What a character keeps once it has chosen this too: one of each row for each spec, by number. One for matches is kept as the wish with which the next one begins.
TalentId[] keeping(const Rules rules, const TalentId[] kept, TalentId id) pure
in (rules.findTalent(id))
{
    import std.algorithm : sort;
    const chosen = rules.talent(id);
    auto all = [id];
    foreach (old; kept)
    {
        const def = rules.findTalent(old);
        if (def && (def.row != chosen.row || def.class_ != chosen.class_))
            all ~= old;
    }
    all.sort!((a, b) => a.value < b.value);
    return all;
}

/// A vow is for everybody, a technique for one spec. A spirit is neither, nor is a nature.
bool isVow(const Rules rules, TalentId id) pure
{
    return isKept(rules, id) && !rules.talent(id).class_ && !spiritOf(rules, id) && !isPaired(rules, rules.talent(id).row);
}

/// The spell that this talent is now.
SpellId spellOf(const World world, const ref Unit unit, TalentId id)
{
    const def = world.rules.talent(id);
    return isLater(world, unit, def) ? def.laterSpell : def.spell;
}

/// Counted from the beginning of the round, or of the fight where there are no rounds.
private bool isLater(const World world, const ref Unit unit, const ref TalentDef def)
{
    if (!def.laterSpell)
        return false;
    const later = fromMs(def.laterMs);
    return world.rounds.number ? world.now >= world.rounds.begins + later : unit.inCombat && world.now >= unit.fightBegan + later;
}

bool isFor(const ref TalentDef def, ClassId class_) pure
{
    return !def.class_ || def.class_ == class_;
}

/// Where another vow or technique takes the place of the one before, and where one changes clothes.
bool isCalm(const World world, const ref Unit unit)
{
    return !world.mode && !unit.inCombat && unit.alive;
}

/// Why somebody may not choose a talent. Decided: something of its row is in force already.
/// OnlyWhole: a spirit, or a vow of whoever wears a whole choice, which says itself which vow counts. See spirits.d. SameAsSpirit: they wear one that does the same.
/// Where the fallen come back one may decide anew while dead or at one's own start, and choose for the class that one will be.
enum ChoiceFailure : ubyte { none, unknown, otherClass, decided, onlyWhole, sameAsSpirit }

/// The only one that says so: for whoever plays, and for the computer. A row that has not opened yet is no reason, since one may plan.
ChoiceFailure whyNotChoose(const World world, const ref Unit unit, TalentId id)
{
    import engine.game.changing : classToBe, mayChange;
    const def = world.rules.findTalent(id);
    if (!def)
        return ChoiceFailure.unknown;
    if (!isFor(*def, classToBe(unit)))
        return ChoiceFailure.otherClass;
    if (onlyWhole(world.rules, id) || mostOf(world.rules, def.row) && wearsWhole(world.rules, unit))
        return ChoiceFailure.onlyWhole;
    if (alreadyWorn(world.rules, unit.plansWhole ? unit.plannedWhole : unit.talents, id))
        return ChoiceFailure.sameAsSpirit;
    return !isKept(world.rules, id) && inRow(world.rules, unit.talents, def.row) && !mayChange(world, unit) ? ChoiceFailure.decided : ChoiceFailure.none;
}

/// From a player, so nothing in it is trusted. While the row is closed, or there is no calm, the choice is only a plan and can change.
void choose(const World world, ref Unit unit, TalentId id)
{
    if (whyNotChoose(world, unit, id) != ChoiceFailure.none)
        return;
    const row = world.rules.talent(id).row;
    unit.planned = unit.planned.filter!(other => world.rules.talent(other).row != row).array;
    if (!unit.talents.canFind(id))
        unit.planned ~= id;
}

/// What was planned comes into force, in the order in which the rows open. Without a mode only what is chosen in calm does: how old such a world is says nothing about a player.
void openRows(World world, ref Unit unit)
{
    if (!unit.planned.length || !unit.alive)
        return;
    foreach (ref row; world.rules.tables.talentRows)
    {
        const id = inRow(world.rules, unit.planned, row.id);
        if (!id || (row.moment == ChoiceMoment.inCalm ? !isCalm(world, unit) : !world.mode || opensAt(world, row.id) > world.now))
            continue;
        unit.planned = unit.planned.filter!(other => other != id).array;
        if (const old = inRow(world.rules, unit.talents, row.id))
        {
            const def = world.rules.talent(old);
            unit.talents = unit.talents.filter!(other => other != old).array;
            removeAuras(world, unit, AuraEnd.replaced, (const ref aura) => aura.spell == def.spell || def.laterSpell && aura.spell == def.laterSpell);
        }
        unit.talents ~= id;
        const spell = spellOf(world, unit, id);
        if (world.rules.isPassive(spell))
            addPassive(world.rules, unit, spell, world.lastAuraId);
        refreshStats(world.rules, unit);
        world.emit(TalentGained(unit.id, id));
    }
}

/// A talent that becomes another passive does so in the step when its time comes, and goes back when the fight is over.
void ripen(World world, ref Unit unit)
{
    if (!unit.alive)
        return;
    foreach (id; unit.talents)
    {
        const def = world.rules.talent(id);
        if (!def.laterSpell)
            continue;
        const now = spellOf(world, unit, id), other = now == def.spell ? def.laterSpell : def.spell;
        if (unit.auras.any!((ref const aura) => aura.spell == now))
            continue;
        removeAuras(world, unit, AuraEnd.replaced, (const ref aura) => aura.spell == other);
        addPassive(world.rules, unit, now, world.lastAuraId);
        refreshStats(world.rules, unit);
    }
    doze(world, unit);
    if (settle(world.rules, unit, world.lastAuraId))
        refreshStats(world.rules, unit);
}
