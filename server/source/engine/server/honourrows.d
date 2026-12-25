/// The rows about deeds, and what follows from them for one player: which forms are open, what they own and what others see of it. PLANS.md, section 57.
module engine.server.honourrows;

import engine.game.deeds;
import engine.game.defs : ClassDef, ClassId, DiminishingGroupDef, PowerDef, SpellDef, SpellTagDef, TalentDef, TalentId, TalentRowDef;
import engine.game.encounter : EncounterPhaseDef;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookDef;
import engine.game.mapdata : MapDef;
import engine.game.mission : isIn, MissionFormDef, MissionPlan;
import engine.game.people : PersonDef;
import engine.game.talks : MissionDef, MissionId, TitleWorn;
import engine.protocol : Deed, DeedKind, Deeds, FormRow, TitleRow, VowRow;
import engine.server.characters.deeds;
import engine.server.characters.goods : ItemChange, Reason;
import engine.server.items.bags : gift, ItemRules;
import std.algorithm : any, canFind, filter, map, min, sort;
import std.array : array;
import std.conv : text;

struct HonourRows
{
    FormRewardDef[] rewards;
    MarkWareDef[] wares;
    GoldenVowDef[] goldenVows;
    EncounterPhaseDef[] phases;             /// of the enemies. Each that one gets through is a mark
    // only because the others name their rows
    MissionDef[] missions;
    PersonDef[] people;
    TalentDef[] talents;
    TalentRowDef[] talentRows;
    LookDef[] looks;
    MapDef[] maps;
    ClassDef[] classes;
    PowerDef[] powers;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

@safe:

/// Null, or what is wrong with the rows. Missions: those that somebody can go to.
string problemOf(const HonourRows rows, const(MissionPlan)*[] missions, const ItemRules items)
{
    bool isThere(MissionId mission, ubyte form)
    {
        return missions.any!(plan => plan.def.id == mission && plan.forms.any!((ref const row) => row.order == form));
    }
    foreach (ref row; rows.rewards)
    {
        if (!isThere(row.mission, row.form))
            return text("form reward ", row.id, ": nobody can win that form");
        if (row.gives == Gives.item && !items.find(ItemId(row.what)))
            return text("form reward ", row.id, ": there is no such piece");
        if (row.when == RewardWhen.fastest && row.gives != Gives.item)
            return text("form reward ", row.id, ": only a piece can change hands");
        if ((row.gives == Gives.golden) != (row.when == RewardWhen.vow))
            return text("form reward ", row.id, ": gold is for a vow, and nothing else is");
        if (row.gives == Gives.golden && !rows.rewards.any!((ref const one) => one.gives == Gives.title && one.what == row.what && one.mission == row.mission && one.form == row.form))
            return text("form reward ", row.id, ": that form does not give this title");
    }
    // What has one owner, or goes from one to another, comes from one row
    foreach (ref row; rows.rewards)
    {
        if (row.gives != Gives.item)
            continue;
        const isSole = items.hasOneWearer(items.find(ItemId(row.what)).quality);
        if (isSole && row.when != RewardWhen.fastest)
            return text("form reward ", row.id, ": there is one of that piece, and only the fastest can have it");
        if (row.when == RewardWhen.fastest && (rows.rewards.any!((ref const one) => one.id != row.id && one.gives == Gives.item && one.what == row.what) || rows.wares.any!((ref const one) => one.item == row.what)))
            return text("form reward ", row.id, ": the piece of the fastest comes from nowhere else");
        if (isSole && items.firstItems.any!((ref const one) => one.item == ItemId(row.what)))
            return text("form reward ", row.id, ": everybody begins with that piece");
    }
    foreach (ref row; rows.wares)
        if (items.find(ItemId(row.item)) && items.hasOneWearer(items.find(ItemId(row.item)).quality))
            return text("ware ", row.id, ": there is one of that piece, and nobody sells it");
    foreach (ref row; rows.wares)
        if (!isThere(row.mission, row.form) || !row.price || !items.find(ItemId(row.item)))
            return text("ware ", row.id, " needs a form that somebody can win, a price and a piece");
    return null;
}

/// One of this kind as somebody gets it for a deed.
ItemChange pieceOf(const ItemRules items, uint what)
{
    return gift(items, ItemId(what), 1, Reason.deed, what);
}

/// At which shares of their health the phases of this creature begin in this form, the highest first.
const(ubyte)[] percentsOf(const HonourRows rows, ClassId class_, ubyte form)
{
    auto own = rows.phases.filter!((ref const row) => row.class_ == class_ && isIn(form, row.fromForm, row.toForm)).map!((ref const row) => row.fromPercent + 0).array;
    own.sort!((a, b) => a > b);
    return own.map!(percent => cast(ubyte) percent).array;
}

/// The rows for this form.
const(FormRewardDef)[] rewardsOf(const HonourRows rows, FormKey key)
{
    return rows.rewards.filter!((ref const row) => row.mission == key.mission && row.form == key.form).array;
}

/// What these rows give for what somebody has won, and they do not have. Titles, gold and pieces, since everything else is read from the rows.
const(FormRewardDef)[] owedTo(const HonourRows rows, ulong account, const DeedBook own, const FormRecord[] records)
{
    bool isOwed(const ref FormRewardDef row)
    {
        const key = FormKey(row.mission, row.form);
        const isWon = own.forms.any!((ref const one) => one.key == key && one.isWon);
        if (row.gives == Gives.title)
            return isWon && !own.titles.any!((ref const one) => one.title == row.what);
        if (row.gives == Gives.golden)
        {
            bool has(uint vow) { return own.titles.any!((ref const one) => one.title == row.what && one.vows.any!(other => other.vow == vow)); }
            return own.titles.any!((ref const one) => one.key == key && one.vows.any!(vow => !has(vow.vow)));
        }
        return row.gives == Gives.item && !own.items.canFind(row.what)
            && (row.when == RewardWhen.fastest ? records.any!((ref const one) => one.key == key && one.holder == account) : isWon);
    }
    return rows.rewards.filter!((ref const row) => isOwed(row)).array;
}

/// Those of them that make a title golden.
const(uint)[] vowsOf(const HonourRows rows, const TalentId[] talents)
{
    return rows.goldenVows.filter!((ref const row) => talents.canFind(row.talent)).map!((ref const row) => row.talent.value).array;
}

private FormStanding standingIn(const DeedBook book, FormKey key)
{
    foreach (ref one; book.forms)
        if (one.key == key)
            return one;
    return FormStanding(key);
}

/// Together: the deeds of everybody who goes along, with one's own.
bool isOpen(const MissionPlan mission, ubyte form, const DeedBook[] together)
{
    foreach (ref row; mission.forms)
        if (row.order == form)
        {
            ubyte opens;
            foreach (ref other; mission.forms)
                if (row.opens && other.id == row.opens)
                    opens = other.order;
            ubyte[] won;
            foreach (ref book; together)
                foreach (ref one; book.forms)
                    if (one.isWon && one.key.mission == mission.def.id)
                        won ~= one.key.form;
            return isOpenFor(opens, won);
        }
    return !mission.forms.length && form == 1;      // it has only this one
}

/// What one is told of the forms of these missions.
FormRow[] rowsOf(const(MissionPlan)*[] missions, const DeedBook own, const DeedBook[] together)
{
    FormRow[] all;
    foreach (mission; missions)
        foreach (ref row; mission.forms)
        {
            const one = standingIn(own, FormKey(mission.def.id, row.order));
            all ~= FormRow(mission.def.id.value, row.order, isOpen(*mission, row.order, together), one.isWon, one.withVow, cast(ushort) min(one.marks, ushort.max), one.bestMs, one.friends);
        }
    return all;
}

/// With how they were won.
TitleRow[] titlesOf(const DeedBook own)
{
    return own.titles.map!((ref const one) => TitleRow(one.title, one.key.mission.value, one.key.form, one.friends,
        one.vows.map!((ref const vow) => VowRow(vow.vow, vow.friends)).array)).array;
}

/// Everything else that they have won, but for pieces.
Deed[] ownedBy(const HonourRows rows, const DeedBook own)
{
    Deed[] all;
    foreach (ref row; rows.rewards)
        if (row.gives != Gives.title && row.gives != Gives.golden && row.gives != Gives.item && rows.rewards.has(own.forms, row.gives, row.what)
            && !all.canFind(Deed(cast(DeedKind) row.gives, row.what)))
            all ~= Deed(cast(DeedKind) row.gives, row.what);
    return all;
}

/// Nobody shows what they have not won. 0 is nothing, which everybody has. A vow stands beside a title that they won with it.
bool mayWear(const HonourRows rows, const DeedBook own, const WornDeeds worn)
{
    return (!worn.title && !worn.vow || own.titles.any!((ref const one) => one.title == worn.title && (!worn.vow || one.vows.any!(vow => vow.vow == worn.vow)))) && (!worn.shadow || rows.rewards.has(own.forms, Gives.shadow, worn.shadow))
        && (!worn.sign || rows.rewards.has(own.forms, Gives.sign, worn.sign));
}

/// What others see of it, still without a time and a unit.
Deeds shownOf(const HonourRows rows, const DeedBook own)
{
    Deeds shown;
    if (!mayWear(rows, own, own.worn))
        return shown;                       // the rows have changed since they chose it
    foreach (ref one; own.titles)
        if (one.title == own.worn.title)
        {
            shown.title = one.title;
            shown.mission = one.key.mission.value;
            shown.form = one.key.form;
            shown.friends = one.friends;
            foreach_reverse (ref vow; one.vows)
                if (vow.vow == own.worn.vow || !own.worn.vow)       // the first one, if they chose none
                {
                    shown.vow = vow.vow;
                    shown.friends = vow.friends;
                }
        }
    shown.shadow = own.worn.shadow;
    shown.sign = own.worn.sign;
    return shown;
}

/// How many of a thousand have what a form gives.
ushort shareOf(const FormRewardDef row, const Census census)
{
    ulong many;
    if (row.gives == Gives.item || row.gives == Gives.title || row.gives == Gives.golden)
    {
        foreach (ref one; row.gives == Gives.item ? census.items : row.gives == Gives.title ? census.titles : census.golden)
            if (one.what == row.what)
                many = one.many;
    }
    else
        foreach (ref one; census.forms)
            if (one.key == FormKey(row.mission, row.form))
                many = one.won;
    return ofThousand(many, census.people);
}

/// What people see beside the name of whoever shows this.
TitleWorn titleOf(const Deeds shown)
{
    return !shown.title ? TitleWorn.none : shown.vow ? TitleWorn.gold : TitleWorn.plain;
}
