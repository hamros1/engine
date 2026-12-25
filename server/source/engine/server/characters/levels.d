/// How well somebody knows each class, and what one match or mission adds to it. As with deeds the steps stand here once, for memory and for the database, and all of it
/// happens in the transaction of whatever else that match or mission changes. docs/PLANS.md, section 70.
module engine.server.characters.levels;

import engine.game.defs : ClassId;
import engine.server.characters.records : RunArea;
import engine.server.levelrows;
import std.algorithm : canFind, filter, map, max, min, sort;
import std.array : array;

/// Of one class that has been played for experience. Another one is at the beginning.
struct ClassLevel
{
    ClassId class_;
    uint experience;
    uint rest;                              /// that was left when it was last paid
    uint hours;                             /// since then, when this was read
}

/// Somebody who was there to the end.
struct Taker
{
    ulong account;
    ClassId class_;                         /// that they had at the end
    ubyte side;
    bool isWon;
    bool stoodStill;
    bool left;                              /// they began it and were not there at its end. It gives them nothing, but they were met
    ubyte phases, ofPhases;                 /// passed, of a mission
    uint aliveMs;                           /// where every minute counts
}

/// Something that gives experience is over. Whoever tells it asks for nothing: what it comes to is decided here.
struct Happened
{
    RunArea area;
    ExperienceSourceDef source;
    uint tookMs;
    const(Taker)[] takers;
    const(LevelStepDef)[] steps;            /// the rows, since those who keep things have none
    ExperienceRulesDef rules;
    const(ExperienceSourceId)[] ofMission;  /// every source of the same mission, whatever the form: its wins are counted together
}

/// Why it is less than the row says.
enum Less : ubyte { none, stoodStill, samePeople, sameMission, left }

/// What is added, each worked out from the same base.
enum Extra : ubyte { second, rested, rival, helping }

/// What it came to for one of them. The same again when it is asked a second time.
struct Earned
{
    uint base;
    Less less;
    uint[Extra.max + 1] extras;
    uint before, after;                     /// experience of that class
    uint rest;                              /// that is left
}

/// An opponent, as far as somebody has met them before.
struct Met
{
    ulong account;
    uint times;                             /// of the same source, within the hours asked for
    bool beatMe;                            /// the last time that one of the two won
}

struct LevelsOf
{
    ulong account;
    const(ClassLevel)[] levels;
}

struct LevelAnswer
{
    const(Earned)[] earned;                 /// in the order of the takers
    const(LevelsOf)[] levels;               /// of each of them, all classes
}

/// Where it is kept. All of a request is within one transaction, and accounts are those of the request.
interface LevelShelf
{
    /// Whether this person has a character. From then on nobody else changes anything of them.
    bool isThere(ulong account);
    const(ClassLevel)[] levels(ulong account);
    bool receipt(RunArea area, ulong account, out Earned before);
    void keepReceipt(RunArea area, ExperienceSourceId source, const Taker taker, const Earned earned);
    void keep(ulong account, ClassId class_, uint experience, uint rest);
    /// Each of these whom they have met on another side.
    const(Met)[] met(ulong account, const ulong[] others, ExperienceSourceId source, uint hours);
    /// How often this class of theirs has won one of these within so many hours, and got something for it.
    uint wins(ulong account, ClassId class_, const ExperienceSourceId[] sources, uint hours);
}

private ClassLevel levelIn(const ClassLevel[] levels, ClassId class_)
{
    foreach (ref one; levels)
        if (one.class_ == class_)
            return one;
    return ClassLevel(class_);
}

/// What the row gives them, before anything is added. Met: everybody against whom they stood. Wins: of this mission, today.
uint baseOf(const Happened what, const Taker taker, const Met[] met, uint wins, out Less less) pure
{
    const source = what.source, rules = what.rules;
    if (taker.left)
    {
        less = Less.left;
        return 0;
    }
    if (taker.stoodStill)
    {
        less = Less.stoodStill;
        return 0;
    }
    uint base = taker.isWon ? source.won : !source.byPhases ? source.lost : taker.ofPhases ? source.lost * min(taker.phases, taker.ofPhases) / taker.ofPhases : 0;
    if (source.mostMinute)
        base = cast(uint) min(ulong(base), ulong(source.mostMinute) * what.tookMs / 60_000);
    base += source.aliveMinute * (taker.aliveMs / 60_000);
    if (!source.mission && !met.length)     // nobody but computers
        base = base * rules.computerPercent / 100;
    if (source.mission && wins >= rules.missionWins)
    {
        less = Less.sameMission;
        base = base * (wins < 2 * rules.missionWins ? rules.missionNextPercent : rules.missionLastPercent) / 100;
    }
    if (source.sameTimes && met.length)
    {
        uint least = uint.max;
        foreach (ref one; met)
            least = min(least, one.times);
        if (least >= source.sameTimes)
        {
            less = Less.samePeople;
            base = base * source.afterPercent / 100;
        }
    }
    return base;
}

/// What it comes to for one of them. Levels: all of theirs. Helps: somebody new was on their side.
Earned earnedBy(const Happened what, const Taker taker, const ClassLevel[] levels, const Met[] met, bool helps, uint wins = 0)
{
    const own = levelIn(levels, taker.class_);
    const full = fullOf(what.steps);
    Earned one = {before: own.experience};
    const base = baseOf(what, taker, met, wins, one.less);
    uint ahead;                             // where the highest level of another class begins
    foreach (ref other; levels)
        if (other.class_ != taker.class_)
            ahead = max(ahead, startOf(what.steps, placeOf(what.steps, other.experience).level));
    const rest = restAfter(what.steps, what.rules, own.experience, own.rest, own.hours);
    uint[Extra.max + 1] extras;
    if (ahead > own.experience)
        extras[Extra.second] = min(base, (ahead - own.experience) / 2);     // doubled until it is there, and no further
    extras[Extra.rested] = min(base, rest);
    if (taker.isWon && met.canFind!((ref const other) => other.beatMe))
        extras[Extra.rival] = base * what.rules.rivalPercent / 100;
    if (helps)
        extras[Extra.helping] = base * what.rules.helpingPercent / 100;
    // Nothing goes beyond the last level
    uint room = full > own.experience ? full - own.experience : 0;
    uint take(uint wanted)
    {
        const given = min(room, wanted);
        room -= given;
        return given;
    }
    one.after = own.experience + (one.base = take(base));
    foreach (i, extra; extras)
        one.after += one.extras[i] = take(extra);
    one.rest = one.after >= full ? 0 : rest - one.extras[Extra.rested];
    return one;
}

/// Everything that it changes, once for each area and account. Nobody: an account without a character. Then nothing was written.
/// Each mode joins here with one call, whatever else its end gives.
LevelAnswer earn(LevelShelf shelf, const Happened what, out ulong nobody)
{
    LevelAnswer answer;
    foreach (account; what.takers.map!(one => one.account + 0).array.sort)      // in the same order as deeds
        if (!shelf.isThere(account))
        {
            nobody = account;
            return answer;
        }
    auto all = new Earned[what.takers.length];
    auto isKnown = new bool[all.length];
    const(ClassLevel)[][] before;
    foreach (ref taker; what.takers)
        before ~= shelf.levels(taker.account);
    bool isNew(size_t i)
    {
        return !before[i].canFind!((ref const one) => placeOf(what.steps, one.experience).level >= what.rules.helpingBelow);
    }
    foreach (i, ref taker; what.takers)     // all of them before anything is written, so that nobody comes first
    {
        isKnown[i] = shelf.receipt(what.area, taker.account, all[i]);
        if (isKnown[i])
            continue;
        bool helps;
        foreach (j, ref other; what.takers)
            helps |= j != i && other.side == taker.side && !other.stoodStill && !other.left && isNew(j);
        const others = what.takers.filter!((ref const other) => other.side != taker.side).map!(other => other.account).array;
        all[i] = earnedBy(what, taker, before[i], others.length ? shelf.met(taker.account, others, what.source.id, what.rules.sameHours) : null, helps,
            what.ofMission.length ? shelf.wins(taker.account, taker.class_, what.ofMission, what.rules.sameHours) : 0);
    }
    foreach (i, ref taker; what.takers)
        if (!isKnown[i])
        {
            if (all[i].after != all[i].before)
                shelf.keep(taker.account, taker.class_, all[i].after, all[i].rest);
            shelf.keepReceipt(what.area, what.source.id, taker, all[i]);
        }
    answer.earned = all;
    foreach (ref taker; what.takers)
        answer.levels ~= LevelsOf(taker.account, shelf.levels(taker.account));
    return answer;
}
