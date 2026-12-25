/// The rows about experience and levels, and what follows from them by itself. A level says how well somebody knows a class. No rule of a fight ever hears of it.
/// PLANS.md, section 70.
module engine.server.levelrows;

import engine.core.ids : Id;
import engine.core.table : Key, Optional, Ref, Table;
import engine.game.looks : LookDef;
import engine.game.talks : MissionDef, MissionId;
import std.algorithm : canFind, count, min;
import std.conv : text;

alias ExperienceSourceId = Id!"experience source";

/// What lies between this level and the next. 0: there is none.
@Table("level_steps") struct LevelStepDef
{
    @Key uint level;
    uint experience;
}

/// What gives experience, and how much.
@Table("experience_sources") struct ExperienceSourceDef
{
    @Key ExperienceSourceId id;
    uint won, lost;
    bool byPhases;                          /// whoever loses gets of lost the share of the phases that they passed
    uint aliveMinute;                       /// beside that, for each whole minute that they lived
    uint mostMinute;                        /// won and lost, for each minute that it took, at the most. 0: whatever it took
    uint sameTimes;                         /// so often within sameHours it is whole against the same people. 0: always
    uint afterPercent;                      /// and so much of it from then on
    @Optional @Ref!MissionDef MissionId mission;    /// this mission in this form. Every other kind of area names its row
    uint form;
}

/// One row.
@Table("experience_rules") struct ExperienceRulesDef
{
    @Key uint id;
    uint restHours, restPercent, mostRestPercent;   /// away for so long: so much of a level is doubled, and never more than that
    uint rivalPercent;
    uint helpingPercent, helpingBelow;      /// for playing with somebody whose best class has not reached this level
    uint sameHours;                         /// a day: for the same people, and for the same mission
    uint sliceMs;                           /// whether somebody stands still is looked at in slices of this length
    uint activePercent;                     /// in so many of the slices at least an ability must have been used
    uint missionWins, missionNextPercent, missionLastPercent;   /// so many wins of a mission a day are whole for each class, as many give this, and every later one that
    uint computerPercent;                   /// against nobody but computers, in anything but a mission
}

struct LevelRows
{
    LevelStepDef[] steps;
    ExperienceSourceDef[] sources;
    ExperienceRulesDef[] rules;
    // only because the others name their rows
    MissionDef[] missions;
    LookDef[] looks;
}

/// Where somebody is on the way through the levels.
struct LevelPlace
{
    ubyte level;
    uint into, needed;                      /// of this level. Needed is 0 at the highest
}

@safe:

/// Null, or what is wrong with the rows. None at all are right too: then nobody gets experience.
string problemOf(const LevelRows rows)
{
    if (!rows.steps.length && !rows.sources.length && !rows.rules.length)
        return null;
    if (rows.rules.length != 1)
        return "experience_rules needs one row";
    if (!rows.steps.length || rows.steps.length > ubyte.max)
        return "level_steps needs its levels";
    foreach (i, ref row; rows.steps)
    {
        if (row.level != i + 1)
            return text("level_steps: level ", i + 1, " is not there, or not in its place");
        if ((row.experience == 0) != (i + 1 == rows.steps.length))
            return text("level ", row.level, ": exactly the highest has no next one");
    }
    const rules = &rows.rules[0];
    if (!rules.restHours || !rules.sliceMs || rules.activePercent > 100 || rules.missionNextPercent > 100 || rules.missionLastPercent > rules.missionNextPercent)
        return "experience_rules: there is no rest without hours, and no slice without a length, and no mission gives more after a while";
    foreach (ref row; rows.sources)
        if (row.afterPercent > 100 || row.mission && rows.sources.count!((ref const one) => one.mission == row.mission && one.form == row.form) != 1)
            return text("experience source ", row.id.value, " gives more after a while, or its mission has two");
    return null;
}

/// All that there is to get.
uint fullOf(const LevelStepDef[] steps) pure
{
    return startOf(steps, cast(uint) steps.length);
}

/// With how much experience this level begins.
uint startOf(const LevelStepDef[] steps, uint level) pure
{
    uint all;
    foreach (ref row; steps)
        if (row.level < level)
            all += row.experience;
    return all;
}

LevelPlace placeOf(const LevelStepDef[] steps, uint experience) pure
{
    uint left = experience;
    foreach (ref row; steps)
    {
        if (!row.experience)
            return LevelPlace(cast(ubyte) row.level);
        if (left < row.experience)
            return LevelPlace(cast(ubyte) row.level, left, row.experience);
        left -= row.experience;
    }
    return LevelPlace.init;
}

/// How much more rest gives, for whoever had so much left and has not played this class for so long. As in WoW rest doubles, so what is doubled is twice this. WoW gives
/// 5% of a level for 8 hours in an inn (Exhaustion.dbc) and at most one and a half levels; here it is one, and the village is the inn.
/// CMaNGOS (Player::ComputeRest) agrees; TrinityCore adds twice as much, which the client would show as 10%.
uint restAfter(const LevelStepDef[] steps, const ExperienceRulesDef rules, uint experience, uint left, uint hours) pure
{
    const needed = placeOf(steps, experience).needed;
    if (!needed)
        return 0;
    const most = needed * rules.mostRestPercent / 200;
    const more = ulong(hours / rules.restHours) * needed * rules.restPercent / 200;
    return left >= most ? left : cast(uint) min(ulong(most), left + more);
}
