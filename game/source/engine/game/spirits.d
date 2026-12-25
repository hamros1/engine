/// A whole choice: spirits, the vow that pays for them, and whatever else has a row in choice_rows. It is checked at once and taken at once, and gives passives and
/// buttons as every other talent does. Ours.
module engine.game.spirits;

import engine.core.time : fromMs;
import engine.game.auras : addPassive, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, TalentGained;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : any, canFind, count, filter, map, min, sort;
import std.array : array;

@safe:

const(SpiritDef)* spiritOf(const Rules rules, TalentId id) pure
{
    foreach (i, ref row; rules.tables.spirits)
        if (row.talent == id)
            return &rules.tables.spirits[i];
    return null;
}

const(VowTermsDef)* termsOf(const Rules rules, TalentId id) pure
{
    foreach (i, ref row; rules.tables.vowTerms)
        if (row.talent == id)
            return &rules.tables.vowTerms[i];
    return null;
}

/// How many talents of this row a whole choice holds. 0: the row is no part of it.
uint mostOf(const Rules rules, TalentRowId row) pure
{
    foreach (ref def; rules.tables.choiceRows)
        if (def.row == row)
            return def.most;
    return 0;
}

/// Is it a spirit, or a vow that pays for some? Such a one can only be chosen as part of a whole choice, and may have to be earned.
bool isPart(const Rules rules, TalentId id) pure
{
    const def = rules.findTalent(id);
    return def && mostOf(rules, def.row) && (spiritOf(rules, id) || termsOf(rules, id));
}

/// Can it not be chosen by itself? A nature cannot either, as one may lean towards a neighbour of it. An ordinary vow can.
bool onlyWhole(const Rules rules, TalentId id) pure
{
    import engine.game.leaning : isPaired;
    const def = rules.findTalent(id);
    return isPart(rules, id) || def && mostOf(rules, def.row) && isPaired(rules, def.row);
}

/// Without any of these it is no more than an ordinary vow.
bool isWhole(const Rules rules, const TalentId[] all) pure
{
    return all.any!(id => onlyWhole(rules, id));
}

const(OpenChoicesDef) openIn(const Rules rules, ModeId mode) pure
{
    foreach (ref row; rules.tables.openChoices)
        if (row.mode == mode)
            return row;
    return OpenChoicesDef.init;
}

/// Is only what one has earned open there?
bool asksEarned(const Rules rules, Ground ground) pure
{
    return rules.tables.openChoices.canFind!(row => row.ground == ground && row.earned);
}

/// What there is to spend with these vows, and what these spirits cost.
int pointsOf(const Rules rules, const TalentId[] all) pure
{
    int points = rules.tables.spiritRules.length ? rules.tables.spiritRules[0].points : 0;
    foreach (id; all)
        if (const terms = termsOf(rules, id))
            points += terms.points;
    return points;
}

int costOf(const Rules rules, const TalentId[] all) pure
{
    int cost;
    foreach (id; all)
        if (const spirit = spiritOf(rules, id))
            cost += spirit.cost;
    return cost;
}

enum SetFailure : ubyte { none, unknown, otherClass, twice, tooMany, tooManyBorrowed, ownBorrowed, notOneKind, tooDear, notEarned, notBeside, ofNoUse, closedButton, sameAsTechnique }

/// Why somebody of this class cannot wear all of these together. The only place that says so. Empty is a choice too. Beside: what they have chosen by itself.
SetFailure whyNotWear(const Rules rules, ClassId class_, const TalentId[] all, const TalentId[] beside = null) pure
{
    import engine.game.talents : isFor;
    uint borrowed;
    foreach (i, id; all)
    {
        const def = rules.findTalent(id);
        if (!def || !mostOf(rules, def.row))
            return SetFailure.unknown;
        if (!isFor(*def, class_))
            return SetFailure.otherClass;
        if (all[0 .. i].canFind(id))
            return SetFailure.twice;
        if (all[0 .. i].count!(other => rules.talent(other).row == def.row) >= mostOf(rules, def.row))
            return SetFailure.tooMany;
        if (const spirit = spiritOf(rules, id))
        {
            borrowed += spirit.kind == SpiritKind.borrowed;
            if (spirit.notFor.canFind(class_))
                return SetFailure.ownBorrowed;
            if (!helps(rules, class_, id))
                return SetFailure.ofNoUse;
            if (spirit.notWith && beside.canFind(spirit.notWith))
                return SetFailure.sameAsTechnique;
            if (all.any!(vow => closes(rules, class_, vow, id)))
                return SetFailure.closedButton;
        }
    }
    import engine.game.leaning : stands;
    if (!stands(rules, all))
        return SetFailure.notBeside;
    if (borrowed && borrowed > rules.tables.spiritRules[0].borrowed)
        return SetFailure.tooManyBorrowed;
    foreach (id; all)
        if (const terms = termsOf(rules, id))
            if (terms.oneKind && !isOneKind(rules, all))
                return SetFailure.notOneKind;
    return costOf(rules, all) > pointsOf(rules, all) ? SetFailure.tooDear : SetFailure.none;
}

/// The same for a ground where perhaps only what one has earned is open. An ordinary vow is open to everybody.
SetFailure whyNotWear(const Rules rules, ClassId class_, Ground ground, const TalentId[] all, const TalentId[] earned, const TalentId[] beside = null) pure
{
    if (const reason = whyNotWear(rules, class_, all, beside))
        return reason;
    return asksEarned(rules, ground) && all.any!(id => isPart(rules, id) && !earned.canFind(id)) ? SetFailure.notEarned : SetFailure.none;
}

/// Has a spec anything that this spirit could change? What gives stored uses back needs a button that stores some, a feint one that is wound up or aimed at somebody, and what spreads a blow one that strikes.
bool helps(const Rules rules, ClassId class_, TalentId id) pure
{
    import engine.game.habits : strikes;
    foreach (ref row; rules.effectsOf(rules.talent(id).spell))
        if (row.aura == AuraKind.returnsTogether && !buttonOf(rules, class_, row).maxUses)
            return false;
        else if (row.aura == AuraKind.spreads && !strikes(rules, buttonOf(rules, class_, row).id))
            return false;
        else if (row.property == SpellProperty.feint)
        {
            const button = buttonOf(rules, class_, row);
            if (!button.castMs && !rules.effectsOf(button.id).any!((ref const effect) => effect.targets.shape == Shape.target))
                return false;
        }
    return true;
}

/// Does it do something else here than on most specs? Then its words are the other ones of spell_looks.
bool helpsOtherwise(const Rules rules, ClassId class_, TalentId id) pure
{
    return rules.effectsOf(rules.talent(id).spell).any!((ref const row) => row.aura == AuraKind.rests && !buttonOf(rules, class_, row).maxUses
        || row.aura == AuraKind.robs && !rules.isHarmful(buttonOf(rules, class_, row).id)
        || row.property == SpellProperty.feint && !buttonOf(rules, class_, row).castMs);
}

/// The button of this class that a row is about.
private ref const(SpellDef) buttonOf(const Rules rules, ClassId class_, const ref SpellEffectDef row) pure
{
    foreach (ref button; rules.tables.classButtons)
        if (button.class_ == class_ && row.affects.canFind(button.tag))
            return rules.spell(button.spell);
    return rules.spell(row.spell);
}

/// Does this vow keep every button closed that this spirit is about?
private bool closes(const Rules rules, ClassId class_, TalentId vow, TalentId id) pure
{
    import engine.game.buttons : isAny;
    const rows = rules.effectsOf(rules.talent(id).spell);
    bool shut(ref const SpellEffectDef closed, ref const SpellEffectDef row)
    {
        bool found;
        foreach (ref button; rules.tables.classButtons)
            if (button.class_ == class_ && isAny(rules, class_, rules.spell(button.spell), row.affects))
            {
                if (!isAny(rules, class_, rules.spell(button.spell), closed.affects))
                    return false;
                found = true;
            }
        return found;
    }
    return rules.effectsOf(rules.talent(vow).spell).any!((ref const closed) => closed.aura == AuraKind.forbids && closed.affects.length
        && rows.length && !rows.any!((ref const row) => !row.affects.length || !shut(closed, row)));
}

private bool isOneKind(const Rules rules, const TalentId[] all) pure
{
    const(SpiritDef)* first;
    foreach (id; all)
        if (const spirit = spiritOf(rules, id))
        {
            if (spirit.kind == SpiritKind.borrowed || first && spirit.kind != first.kind)
                return false;
            if (!first)
                first = spirit;
        }
    return true;
}

/// What a character has chosen for one spec and one ground, by number.
struct Worn
{
    ClassId class_;
    Ground ground;
    const(TalentId)[] all;
}

const(TalentId)[] wornFor(const Worn[] worn, ClassId class_, Ground ground) pure
{
    foreach (ref one; worn)
        if (one.class_ == class_ && one.ground == ground)
            return one.all;
    return null;
}

/// What is kept once this is chosen. Each other spec and ground stays as it was, and an empty choice leaves nothing.
const(Worn)[] wearing(const Worn[] worn, ClassId class_, Ground ground, const TalentId[] all) pure
{
    const(Worn)[] next;
    foreach (ref one; worn)
        if (one.class_ != class_ || one.ground != ground)
            next ~= one;
    auto sorted = all.dup;
    sorted.sort!((a, b) => a.value < b.value);
    if (sorted.length)
        next ~= Worn(class_, ground, sorted);
    auto ordered = next.dup;
    ordered.sort!((a, b) => a.class_ != b.class_ ? a.class_.value < b.class_.value : a.ground < b.ground);
    return ordered;
}

/// The vow, the spirits and the nature that a character would have as each other class that people play. Whom one changes into in a match is that class with its own.
const(Worn)[] othersOf(const Rules rules, const TalentId[] kept, const Worn[] worn, ClassId class_, Ground ground) pure
{
    const(Worn)[] others;
    foreach (ref def; rules.tables.classes)
    {
        auto all = bringing(rules, kept, wornFor(worn, def.id, ground)).filter!(id => rules.findTalent(id) && mostOf(rules, rules.talent(id).row)).array;
        if (def.id != class_ && all.length)
            others ~= Worn(def.id, ground, all);
    }
    return others;
}

/// This choice with that vow, where one is sworn by itself: an ordinary vow gives way to it. One that pays for spirits stays, and so does a choice that would not fit it.
const(TalentId)[] sworn(const Rules rules, ClassId class_, const TalentId[] choice, TalentId vow) pure
{
    import engine.game.talents : isVow;
    if (choice.any!(id => isVow(rules, id) && isPart(rules, id)))
        return choice;
    auto next = choice.dup.filter!(id => !isVow(rules, id)).array ~ vow;
    next.sort!((a, b) => a.value < b.value);
    return whyNotWear(rules, class_, next) == SetFailure.none ? next : choice;
}

/// What a character brings into a place: what is kept by itself, and the whole choice for that ground. That one also says which vow counts, or that none does.
TalentId[] bringing(const Rules rules, const TalentId[] kept, const TalentId[] whole) pure
{
    return (kept.filter!(id => !whole.length || !rules.findTalent(id) || !mostOf(rules, rules.talent(id).row)).array ~ whole).dup;
}

/// What everybody else is told of somebody's talents: not every spirit, but the dearest. Of two that cost the same it is the one with the lower number.
TalentId[] shownOf(const Rules rules, const TalentId[] talents) pure
{
    if (!rules.tables.spiritRules.length || talents.any!((id) { const terms = termsOf(rules, id); return terms && terms.showsAll; }))
        return talents.dup;
    auto dearest = talents.filter!(id => spiritOf(rules, id) !is null).array.dup;
    dearest.sort!((a, b) => spiritOf(rules, a).cost != spiritOf(rules, b).cost ? spiritOf(rules, a).cost > spiritOf(rules, b).cost : a.value < b.value);
    const told = dearest[0 .. min($, rules.tables.spiritRules[0].shown)];
    return talents.filter!(id => !spiritOf(rules, id) || told.canFind(id)).array.dup;
}

/// The passives of all spirits and of what fits together. While they sleep they do nothing, as if nobody wore them. The same on server and client. Says whether anything has changed.
bool settle(const Rules rules, ref Unit unit, ref uint lastAuraId)
{
    bool changed;
    void should(SpellId passive, bool worn)
    {
        if (unit.auras.canFind!((ref const aura) => aura.spell == passive) == worn)
            return;
        changed = true;
        if (worn)
            addPassive(rules, unit, passive, lastAuraId);
        else
            unit.auras = unit.auras.filter!((ref aura) => aura.spell != passive).array;
    }
    foreach (id; unit.talents)
        if (spiritOf(rules, id) && rules.isPassive(rules.talent(id).spell))
            should(rules.talent(id).spell, !unit.asleep);
    foreach (ref row; rules.tables.resonances)
        if (row.moment == Moment.none)
            should(row.spell, wearsBoth(unit, row));
    return changed;
}

/// Is this pair awake?
bool wearsBoth(const ref Unit unit, const ref ResonanceDef pair)
{
    return !unit.asleep && unit.talents.canFind(pair.first) && unit.talents.canFind(pair.second);
}

/// Whether a vow keeps the spirits asleep now. Only the server knows the time, and tells it.
void doze(const World world, ref Unit unit)
{
    unit.asleep = false;
    foreach (id; unit.talents)
        if (const terms = termsOf(world.rules, id))
            if (terms.sleepsMs)
                unit.asleep = !(world.rounds.number ? world.now >= world.rounds.begins + fromMs(terms.sleepsMs) : unit.inCombat && world.now >= unit.fightBegan + fromMs(terms.sleepsMs));
}

/// Does this unit wear one, or will it?
bool wearsWhole(const Rules rules, const ref Unit unit) pure
{
    return unit.plansWhole ? isWhole(rules, unit.plannedWhole) : isWhole(rules, unit.talents);
}

/// What it wears or will wear that is chosen by itself.
TalentId[] techniquesOf(const Rules rules, const ref Unit unit) pure
{
    const rows = unit.planned.map!(id => rules.talent(id).row).array;
    return unit.planned.dup ~ unit.talents.filter!(id => !mostOf(rules, rules.talent(id).row) && !rows.canFind(rules.talent(id).row)).array.dup;
}

/// Does one of these do the same as this technique already?
bool alreadyWorn(const Rules rules, const TalentId[] all, TalentId technique) pure
{
    return all.any!((id) { const spirit = spiritOf(rules, id); return spirit && spirit.notWith && spirit.notWith == technique; });
}

/// From a player, so nothing in it is trusted. It is refused whole, or waits whole until there is calm.
void chooseWhole(const World world, ref Unit unit, const TalentId[] all)
{
    if (whyNotWear(world.rules, unit.class_, all, techniquesOf(world.rules, unit)) != SetFailure.none)
        return;
    unit.plannedWhole = all.dup;
    unit.plansWhole = true;
    unit.planned = unit.planned.filter!(id => !mostOf(world.rules, world.rules.talent(id).row)).array;
}

/// What was chosen takes the place of all that was worn before. Never in a match, nor in a fight.
void openWhole(World world, ref Unit unit)
{
    if (!unit.plansWhole || world.mode || unit.inCombat || !unit.alive)
        return;
    const rules = world.rules, next = unit.plannedWhole;
    unit.plansWhole = false;
    unit.plannedWhole = null;
    unit.tallies = null;                // what had counted for the old one counts for nothing now
    foreach (id; unit.talents.dup)
    {
        const def = rules.talent(id);
        if (!mostOf(rules, def.row) || next.canFind(id))
            continue;
        unit.talents = unit.talents.filter!(other => other != id).array;
        removeAuras(world, unit, AuraEnd.replaced, (const ref aura) => rules.isPassive(aura.spell) && (aura.spell == def.spell || def.laterSpell && aura.spell == def.laterSpell));
    }
    foreach (id; next)
    {
        import engine.game.talents : spellOf;
        if (unit.talents.canFind(id))
            continue;
        unit.talents ~= id;
        const spell = spellOf(world, unit, id);
        if (rules.isPassive(spell))
            addPassive(rules, unit, spell, world.lastAuraId);
        world.emit(TalentGained(unit.id, id));
    }
    doze(world, unit);
    settle(rules, unit, world.lastAuraId);
    refreshStats(rules, unit);
}
