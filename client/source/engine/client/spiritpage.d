/// What the window of the spirits shows and does with a choice. The rules say what fits; this only asks them.
module engine.client.spiritpage;

import engine.client.looks : Looks;
import engine.game.defs : ClassId, ModeId, TalentId;
import engine.game.rules : Rules;
import engine.game.spiritdefs : Ground, SpiritKind;
import engine.game.spirits;
import engine.game.talents : isFor, isVow;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.uimodel.spirits;
import std.algorithm : any, canFind, filter, map;
import std.array : array;
import std.typecons : Rebindable;

@safe:

/// The page as it was, as long as nothing has changed that it shows: it is asked for in every picture, also while nobody has it open.
struct SpiritPage
{
    private SpiritView made;
    private Rebindable!(const Rules) rules;
    private ClassId class_;
    private ModeId mode;
    private size_t worked;
    private bool plans;
    private TalentId[] talents;

    SpiritView of(const Looks looks, const World world, const ref Unit unit, const bool[uint] worked)
    {
        const now = unit.plansWhole ? unit.plannedWhole : unit.talents;
        if (rules !is world.rules || class_ != unit.class_ || mode != world.mode || this.worked != worked.length || plans != unit.plansWhole || talents != now)
        {
            made = spiritsOf(looks, world, unit, worked);
            rules = world.rules;
            class_ = unit.class_;
            mode = world.mode;
            this.worked = worked.length;
            plans = unit.plansWhole;
            talents = now.dup;
        }
        return made;
    }
}

/// Worked: the spells of pairs that the player has seen at work.
SpiritView spiritsOf(const Looks looks, const World world, const ref Unit unit, const bool[uint] worked)
{
    const rules = world.rules;
    SpiritView view = {inMatch: world.mode.value != 0, here: cast(ubyte) openIn(rules, world.mode).ground};
    foreach (ref talent; rules.tables.talents)
    {
        const spirit = spiritOf(rules, talent.id);
        if (!isFor(talent, unit.class_) || !spirit && !(mostOf(rules, talent.row) && isVow(rules, talent.id)) || spirit && spirit.notFor.canFind(unit.class_))
            continue;
        if (const look = looks.spell(talent.spell))
        {
            const otherwise = helpsOtherwise(rules, unit.class_, talent.id);
            view.cards ~= SpiritCard(talent.id.value, talent.spell.value, spirit ? kindOf(spirit.kind) : CardKind.vow, look.title, look.picture,
                otherwise && look.gainElse.length ? look.gainElse : look.gain, otherwise && look.priceElse.length ? look.priceElse : look.price, look.brief,
                helps(rules, unit.class_, talent.id) ? "" : look.noUse, spirit ? spirit.cost : 0);
        }
    }
    foreach (ref build; looks.builds)
        if (build.class_ == unit.class_)
            view.ready ~= ReadyMade(build.title, build.talents.map!(id => uint(id.value)).array);
    foreach (ref row; rules.tables.resonances)
    {
        const look = row.spell.value in worked ? looks.spell(row.spell) : null;
        view.pairs ~= Pair(row.first.value, row.second.value, look ? look.title : "");
    }
    view.there = view.cards.any!((ref const card) => card.kind != CardKind.vow);
    view.kept[] = (unit.plansWhole ? unit.plannedWhole : unit.talents).filter!(id => mostOf(rules, rules.talent(id).row)).map!(id => uint(id.value)).array;
    return view;
}

private CardKind kindOf(SpiritKind kind) pure
{
    final switch (kind)
    {
        case SpiritKind.attack: return CardKind.attack;
        case SpiritKind.defence: return CardKind.defence;
        case SpiritKind.control: return CardKind.control;
        case SpiritKind.movement: return CardKind.movement;
        case SpiritKind.borrowed: return CardKind.borrowed;
    }
}

/// What the server keeps for each ground. Where it keeps no whole choice the vow counts that is sworn by itself.
void tellKept(ref SpiritView view, const Rules rules, const ref Unit unit, const uint[] matches, const uint[] missions, uint refusals, ubyte refusal)
{
    view.refusals = refusals;
    view.refusal = refusal;
    const vow = (unit.planned.any!(id => isVow(rules, id)) ? unit.planned : unit.talents).filter!(id => isVow(rules, id) && !isPart(rules, id)).map!(id => uint(id.value)).array;
    view.bothGrounds = true;
    foreach (i, kept; [matches, missions])
        view.kept[i] = kept.length ? kept : vow;
}

/// Does a spirit of either choice do the same as this technique? Then the server refuses it.
bool isWornAsSpirit(const Rules rules, const SpiritView view, uint technique) pure
{
    return view.kept[].any!(kept => alreadyWorn(rules, idsOf(kept), TalentId(technique)));
}

TalentId[] idsOf(const uint[] choice) pure
{
    return choice.map!(id => TalentId(id)).array;
}

Standing standingOf(const Rules rules, const ref Unit unit, size_t ground, const uint[] choice)
{
    const all = idsOf(choice);
    return Standing(pointsOf(rules, all), costOf(rules, all), whyNotWear(rules, unit.class_, cast(Ground) ground, all, null, techniquesOf(rules, unit)));
}

/// The choice without this one if it is in it, and else with it. A vow takes the place of the vow, and a borrowed spirit that of the borrowed one.
uint[] toggled(const Rules rules, const uint[] choice, uint which)
{
    if (choice.canFind(which))
        return choice.filter!(id => id != which).array.dup;
    const def = rules.talent(TalentId(which)), spirit = spiritOf(rules, def.id);
    bool givesWay(uint id)
    {
        const other = spiritOf(rules, TalentId(id));
        return mostOf(rules, def.row) == 1 ? rules.talent(TalentId(id)).row == def.row : spirit && other && spirit.kind == SpiritKind.borrowed && other.kind == SpiritKind.borrowed;
    }
    return choice.filter!(id => !givesWay(id)).array.dup ~ which;
}
