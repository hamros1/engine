/// What a won or lost fight in a form of a mission gives to each person. It knows no account, no clock and no store: whoever saves it asks here first. Ours: PLANS.md, section 57.
module engine.game.deeds;

import engine.core.table : Key, Optional, Ref, Table;
import engine.game.defs : TalentDef, TalentId;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks : MissionDef, MissionId;
import std.algorithm : any, canFind;

/// For what somebody gets it. Won: the first time that they win this form. Vow: the first time with one of golden_vows. Fastest: alone, and nobody has been faster.
enum RewardWhen : ubyte { won, vow, fastest }

/// Golden: that title in gold. Sign: what one shows at the start of a round. The numbers are those of the messages.
enum Gives : ubyte { title = 1, golden = 2, shadow = 3, sign = 4, item = 5, spirit = 6, material = 7 }

/// One thing for one deed.
@Table("form_rewards") struct FormRewardDef
{
    @Key uint id;
    @Ref!MissionDef MissionId mission;
    ubyte form = 1;                         /// its order in mission_forms
    RewardWhen when;
    Gives gives;
    uint what;                              /// the number of the row that it is
}

/// What a person gives for marks.
@Table("mark_wares") struct MarkWareDef
{
    @Key uint id;
    @Ref!PersonDef PersonId person;
    @Ref!MissionDef MissionId mission;      /// the marks are of this form of it
    ubyte form = 1;
    ushort price;
    uint item;
}

/// A vow that limits whoever swears it, so that a title won with it is golden.
@Table("golden_vows") struct GoldenVowDef
{
    @Key uint id;
    @Ref!TalentDef TalentId talent;
}

struct FormKey
{
    MissionId mission;
    ubyte form;
}

/// What somebody has of one form.
struct FormStanding
{
    FormKey key;
    bool isWon, withVow;
    uint bestMs;                            /// alone. 0: never
    ubyte friends;                          /// that were with them the first time
    uint marks;
}

/// One fight, as it was for everybody who was in it.
struct FormFight
{
    FormKey key;
    bool isWon;
    uint tookMs;                            /// from when the enemy came until it fell
    ubyte players;                          /// who went there together, also if somebody left
}

/// What it brings to one of them, before anybody asks who was the first or the fastest of all.
struct FormGain
{
    bool isNew;                             /// they had never won this form
    bool isGolden;                          /// nor with a vow, and have now
    bool isBetter;                          /// alone, and faster than they were themselves
    uint marks;                             /// new ones, with those for helping
    uint forHelping;
}

/// For winning with somebody who had never won this form.
enum uint marksForHelping = 2;

@safe pure nothrow:

/// Of a creature whose phases begin at these shares of its health, the highest first: how many are behind it. The last is over when it falls.
ubyte phasesPassed(const ubyte[] fromPercent, long health, long mostHealth)
{
    if (health <= 0)
        return cast(ubyte) fromPercent.length;
    ubyte passed;
    foreach (i, percent; fromPercent)
        if (i && health * 100 <= mostHealth * percent)
            passed = cast(ubyte) i;
    return passed;
}

/// Phases: how many they got through. Beside: whoever else is there at the end, before this fight counts.
FormGain gainOf(const FormFight fight, uint phases, bool withVow, const FormStanding before, const FormStanding[] beside)
{
    FormGain gain = {marks: phases};
    if (!fight.isWon)
        return gain;
    gain.isNew = !before.isWon;
    gain.isGolden = withVow && !before.withVow;
    gain.isBetter = fight.players == 1 && fight.tookMs && beats(fight.tookMs, before.bestMs);
    if (beside.any!((ref const one) => !one.isWon))
        gain.forHelping = marksForHelping;
    gain.marks += gain.forHelping;
    return gain;
}

/// As fast is not faster: whoever was there first stays.
bool beats(uint ms, uint best)
{
    return !best || ms < best;
}

/// What they have of it afterwards.
FormStanding after(FormStanding before, const FormFight fight, const FormGain gain, ubyte friends)
{
    before.key = fight.key;
    if (gain.isNew)
        before.friends = friends;
    before.isWon |= fight.isWon;
    before.withVow |= gain.isGolden;
    if (gain.isBetter)
        before.bestMs = fight.tookMs;
    before.marks += gain.marks;
    return before;
}

/// Opens: the form that opens it, or 0. Won: what those who go together have won of this mission, whoever of them it was.
bool isOpenFor(ubyte opens, const ubyte[] won)
{
    return !opens || won.canFind(opens);
}

/// The things of one deed, in the order of the rows.
const(FormRewardDef)[] rewardsFor(const FormRewardDef[] rows, FormKey key, RewardWhen when)
{
    const(FormRewardDef)[] all;
    foreach (ref row; rows)
        if (row.mission == key.mission && row.form == key.form && row.when == when)
            all ~= row;
    return all;
}

/// Whether what somebody has won gives them this.
bool has(const FormRewardDef[] rows, const FormStanding[] standings, Gives gives, uint what)
{
    foreach (ref row; rows)
        if (row.gives == gives && row.what == what && row.when != RewardWhen.fastest)
            foreach (ref one; standings)
                if (one.key == FormKey(row.mission, row.form) && (row.when == RewardWhen.vow ? one.withVow : one.isWon))
                    return true;
    return false;
}

/// How many of a thousand, rounded down. One is there as long as anybody has it.
ushort ofThousand(ulong many, ulong all)
{
    if (!many || !all)
        return 0;
    const share = many * 1000 / all;
    return cast(ushort)(share > 1000 ? 1000 : share ? share : 1);
}
