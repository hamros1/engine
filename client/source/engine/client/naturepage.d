/// What the window of the natures shows: the six in their hexagon, what one has and plans, and one's own buttons with the numbers of now and of afterwards. Ours.
module engine.client.naturepage;

import engine.client.figures : figure;
import engine.client.hexagon : corners, Stand;
import engine.client.looks : Looks;
import engine.core.math : Vec3;
import engine.game.amounts : amountRange, cooldownMs;
import engine.game.cast_ : timesOf;
import engine.game.defs;
import engine.game.forms : leapOf;
import engine.game.leaning : isPaired;
import engine.core.flags : Flags;
import engine.game.modifiers : modified;
import engine.game.rules : Rules;
import engine.game.space : rangeOf;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : isWhole, mostOf, openIn;
import engine.game.talents : isVow;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : World;
import engine.uimodel.natures : NatureView;
import std.algorithm : all, any, canFind, filter, map, max;
import std.array : array;
import std.conv : text;
import std.format : format;
import std.math : round;

@safe:

/// The six of a hexagon, in the order of their rows, each with what leans towards it.
struct Hexagon
{
    TalentId[corners] whole, half;

    bool there() const pure nothrow @nogc { return whole[0].value != 0; }
}

/// Whoever leans needs one of two neighbours. So the half of a corner is the one that both its neighbours may have beside them.
Hexagon hexagonOf(const Rules rules)
{
    Hexagon all;
    size_t count;
    foreach (ref def; rules.tables.talents)
        if (!def.beside.length && isPaired(rules, def.row) && rules.tables.talents.any!((ref const other) => other.beside.canFind(def.id)) && count < corners)
            all.whole[count++] = def.id;
    if (count < corners)
        return Hexagon.init;
    foreach (i; 0 .. corners)
        foreach (ref def; rules.tables.talents)
            if (def.beside.length && def.beside.all!(id => id == all.whole[(i + 1) % corners] || id == all.whole[(i + corners - 1) % corners]))
                all.half[i] = def.id;
    return all.half[].all!(id => id.value) ? all : Hexagon.init;
}

Stand standOf(const Hexagon hexagon, const TalentId[] talents)
{
    Stand stand;
    foreach (i; 0 .. cast(int) corners)
    {
        if (talents.canFind(hexagon.whole[i]))
            stand.whole = i;
        if (talents.canFind(hexagon.half[i]))
            stand.leaning = i;
    }
    return stand;
}

/// The whole choice with this nature instead of the one in it. Everything else in it stays: the vow and the spirits.
TalentId[] choosing(const Rules rules, const Hexagon hexagon, const TalentId[] choice, Stand stand)
{
    auto next = choice.filter!(id => rules.findTalent(id) && mostOf(rules, rules.talent(id).row) && !isPaired(rules, rules.talent(id).row)).array.dup;
    if (stand.whole >= 0)
        next ~= hexagon.whole[stand.whole];
    if (stand.whole >= 0 && stand.leaning >= 0)
        next ~= hexagon.half[stand.leaning];
    return next;
}

NatureView natureOf(const Looks looks, const World world, const ref Unit unit)
{
    const hexagon = hexagonOf(world.rules);
    NatureView view = {there: hexagon.there, inMatch: world.mode.value != 0, chosen: standOf(hexagon, unit.plansWhole ? unit.plannedWhole : unit.talents)};
    if (view.there)
        foreach (i; 0 .. corners)
        {
            const spell = world.rules.talent(hexagon.whole[i]).spell;
            view.spells[i] = spell.value;
            if (const look = looks.spell(spell))
            {
                view.titles[i] = look.title;
                view.pictures[i] = look.picture;
            }
            foreach (k, talent; [hexagon.whole[i], hexagon.half[i]])
                if (const look = looks.spell(world.rules.talent(talent).spell))
                {
                    view.gains[i][k] = look.gain;
                    view.prices[i][k] = look.price;
                }
        }
    return view;
}

/// The whole choice with this vow instead of the one in it. Everything else in it stays.
TalentId[] swearing(const Rules rules, const TalentId[] choice, TalentId vow)
{
    return choice.filter!(id => rules.findTalent(id) && mostOf(rules, rules.talent(id).row) && !isVow(rules, id)).array.dup ~ vow;
}

/// What the server keeps for the ground that one is on is a plan as long as it is not what one has.
void tellPlan(const World world, ref Unit unit, const uint[] matches, const uint[] missions)
{
    const rules = world.rules;
    const kept = openIn(rules, world.mode).ground == Ground.missions ? missions : matches;
    const has = unit.talents.filter!(id => mostOf(rules, rules.talent(id).row)).array;
    unit.plansWhole = (kept.length || isWhole(rules, unit.talents)) && !(kept.length == has.length && has.all!(id => kept.canFind(id.value)));
    unit.plannedWhole = unit.plansWhole ? kept.map!(id => TalentId(id)).array : null;
}

struct Difference
{
    enum Kind : ubyte { strength, cast_, globalCooldown, use, cooldown, reach }

    Kind kind;
    string before, after;
    bool better;
}

struct ChangedButton
{
    string title, picture;
    Difference[] all;
}

/// The buttons that something changes on, each with only what changes.
ChangedButton[] changesBetween(const Looks looks, const World world, const ref Unit unit, const TalentId[] now, const TalentId[] next)
{
    const rules = world.rules;
    auto trial = new World(rules, world.map, ModeId.init, 1);
    foreach (choice; [now, next])
        trial.spawn(unit.class_, unit.level, 0, Body(Vec3(0, 0, 0), 0), null, unit.talents.filter!(id => !mostOf(rules, rules.talent(id).row)).array.dup ~ choice);
    const before = trial.unit(UnitId(1)), after = trial.unit(UnitId(2));
    ChangedButton[] buttons;
    foreach (ref row; rules.tables.classSpells)
    {
        if (row.class_ != unit.class_ || row.level > unit.level || rules.isPassive(row.spell))
            continue;
        const spell = rules.spell(row.spell), look = looks.spell(row.spell);
        if (!look)
            continue;
        ChangedButton button = {title: look.title, picture: look.picture};
        void compare(Difference.Kind kind, double old, double now, scope string delegate(double) @safe write, bool moreIsBetter)
        {
            if (write(old) != write(now))
                button.all ~= Difference(kind, write(old), write(now), (now > old) == moreIsBetter);
        }
        string seconds(double ms) { return format!"%.3g s"(round(ms / 10) / 100); }
        string yards(double far) { return text(far, " yards"); }
        string number(double much) { return figure(cast(long) round(much)); }
        compare(Difference.Kind.strength, strengthOf(rules, before, spell), strengthOf(rules, after, spell), &number, true);
        const old = timesOf(trial, before, spell), times = timesOf(trial, after, spell);
        compare(Difference.Kind.cast_, old.castMs, times.castMs, &seconds, false);
        compare(Difference.Kind.globalCooldown, old.globalMs, times.globalMs, &seconds, false);
        double useOf(const ref Unit who) { return spell.maxUses ? modified(rules, who, spell, SpellProperty.cooldown, spell.rechargeMs) : 0; }
        compare(Difference.Kind.use, useOf(before), useOf(after), &seconds, false);
        compare(Difference.Kind.cooldown, cooldownMs(rules, before, spell), cooldownMs(rules, after, spell), &seconds, false);
        compare(Difference.Kind.reach, max(rangeOf(trial, before, spell), leapOf(trial.rules, before, spell)), max(rangeOf(trial, after, spell), leapOf(trial.rules, after, spell)), &yards, true);
        if (button.all.length)
            buttons ~= button;
    }
    return buttons;
}

/// The same for a place in the hexagon, always against whoever has no nature: compared with itself one's own would say nothing.
ChangedButton[] changesOf(const Looks looks, const World world, const ref Unit unit, Stand stand)
{
    const rules = world.rules;
    const hexagon = hexagonOf(rules);
    return changesBetween(looks, world, unit, choosing(rules, hexagon, unit.talents, Stand.init), choosing(rules, hexagon, unit.talents, stand));
}

/// The first number of the button, or of what belongs to it where the button itself has none.
private double strengthOf(const Rules rules, const ref Unit unit, const ref SpellDef button)
{
    double firstOf(const ref SpellDef spell)
    {
        foreach (ref row; rules.effectsOf(spell.id))
            if (row.min > 0 && (row.kind == EffectKind.schoolDamage || row.kind == EffectKind.weaponDamage || row.kind == EffectKind.heal || row.aura == AuraKind.absorb
                || row.aura == AuraKind.periodicDamage || row.aura == AuraKind.periodicHeal || row.aura == AuraKind.healWhenHit))
                return amountRange(rules, unit, spell, row, 1, Flags!TargetState.init).low;
        return 0;
    }
    if (const own = firstOf(button))
        return own;
    foreach (ref part; rules.tables.buttonParts)
        if (part.button == button.id)
            if (const its = firstOf(rules.spell(part.spell)))
                return its;
    return 0;
}
