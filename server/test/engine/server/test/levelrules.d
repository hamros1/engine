/// Experience and levels on the real rows, without anybody who keeps them. All numbers are worked out by hand.
module engine.server.test.levelrules;

import engine.assets.content : Content;
import engine.game.defs : ClassId;
import engine.game.talks : MissionId;
import engine.server.characters.levels;
import engine.server.characters.records : RunArea;
import engine.server.levelrows;
import std.algorithm : countUntil;
import std.conv : text;

package LevelRows levelRows()
{
    static LevelRows rows;
    if (!rows.steps.length)
        rows = Content.named("..", "free").load!LevelRows;
    return rows;
}

/// By its name in the tables.
package ExperienceSourceDef sourceNamed(string name)
{
    const content = Content.named("..", "free");
    const at = content.namesIn("experience_sources").countUntil(name);
    assert(at >= 0, name);
    return levelRows.sources[at];
}

package enum minute = 60_000;

unittest // 9 levels of 2,000, 10 of 4,800 and 10 of 8,400 are 18,000 + 48,000 + 84,000
{
    const rows = levelRows;
    assert(!rows.problemOf, rows.problemOf);
    const steps = rows.steps;
    assert(steps.length == 30 && fullOf(steps) == 150_000 && startOf(steps, 10) == 18_000 && startOf(steps, 20) == 66_000);
    assert(placeOf(steps, 0) == LevelPlace(1, 0, 2000) && placeOf(steps, 1999) == LevelPlace(1, 1999, 2000) && placeOf(steps, 2000) == LevelPlace(2, 0, 2000));
    assert(placeOf(steps, 17_999) == LevelPlace(9, 1999, 2000) && placeOf(steps, 18_000) == LevelPlace(10, 0, 4800) && placeOf(steps, 66_000) == LevelPlace(20, 0, 8400));
    assert(placeOf(steps, 149_999) == LevelPlace(29, 8399, 8400) && placeOf(steps, 150_000) == LevelPlace(30));
}

unittest // Rest: 8 hours double 5% of a level, so they add 2.5%: 50 of 2,000, 120 of 4,800. One level at the most, after 160 hours. None at the highest
{
    const steps = levelRows.steps, rules = levelRows.rules[0];
    uint after(uint experience, uint left, uint hours) { return restAfter(steps, rules, experience, left, hours); }
    assert(after(0, 0, 7) == 0 && after(0, 0, 8) == 50 && after(0, 0, 15) == 50 && after(0, 0, 16) == 100);
    assert(after(18_000, 0, 8) == 120 && after(66_000, 0, 8) == 210);
    assert(after(0, 0, 160) == 1000 && after(0, 0, 100_000) == 1000 && after(0, 980, 8) == 1000 && after(150_000, 500, 800) == 0);
}

unittest // What each mode gives. A minute is about 100
{
    uint gives(string source, bool isWon, uint ms, uint times = 0, ubyte phases = 0, ubyte all = 0, uint alive = 0, uint wins = 0)
    {
        Less less;
        const what = Happened(RunArea(1, 1), sourceNamed(source), ms, null, levelRows.steps, levelRows.rules[0]);
        const base = baseOf(what, Taker(1, ClassId(1), 0, isWon, false, false, phases, all, alive), [Met(2, times), Met(3, times + 1)], wins, less);
        assert((less == Less.samePeople) == (sourceNamed(source).sameTimes && times >= sourceNamed(source).sameTimes));
        assert((less == Less.sameMission) == (sourceNamed(source).mission && wins >= 3));
        return base;
    }
    assert(gives("six", true, 10 * minute) == 1000 && gives("six", false, 10 * minute) == 800);
    assert(gives("arena", true, 4 * minute) == 400 && gives("arena", false, 4 * minute) == 320);
    assert(gives("flag_duel", true, minute / 2) == 100 && gives("flag_duel", false, minute / 2) == 80);
    // 100 for each whole minute alive, and 300 for the last one
    assert(gives("red_forest", false, 20 * minute, 0, 0, 0, 2 * minute + 59_000) == 200 && gives("red_forest", true, 12 * minute, 0, 0, 0, 12 * minute) == 1500);
    // Lost on purpose: 110 for a minute at the most, so 55 after half a minute and 165 after one and a half
    assert(gives("arena", false, minute / 2) == 55 && gives("arena", false, 90_000) == 165 && gives("six", false, minute) == 110);
    // Missions: whole when they are won, or the share of what was passed. 600 * 1 / 3, 700 * 3 / 4, 300 * 3 / 7 = 128.57
    assert(gives("oil_cart", true, 3 * minute) == 300 && gives("narai_first_form", true, 5 * minute) == 500 && gives("narai_true_form", true, 6 * minute) == 600 && gives("narai_last_form", true, 7 * minute) == 700);
    assert(gives("narai_true_form", false, 6 * minute, 0, 1, 3) == 200 && gives("narai_last_form", false, 7 * minute, 0, 3, 4) == 525 && gives("oil_cart", false, 3 * minute, 0, 3, 7) == 128 && gives("narai_true_form", false, minute, 0, 0, 3) == 0);
    // Also there no more than 110 for a minute, however fast one is
    assert(gives("narai_last_form", true, 2 * minute) == 220 && gives("oil_cart", true, minute) == 110 && gives("narai_true_form", false, minute, 0, 1, 3) == 110);
    // Three wins a day are whole, three more give half, and all others a quarter
    static immutable uint[8] each = [500, 500, 500, 250, 250, 250, 125, 125];
    foreach (uint wins, whole; each)
        assert(gives("narai_first_form", true, 5 * minute, 0, 0, 0, 0, wins) == whole);
    // The same people again: ten times a day whole, then a quarter. A duel for a flag three times, then nothing
    assert(gives("arena", true, 4 * minute, 9) == 400 && gives("arena", true, 4 * minute, 10) == 100 && gives("arena", false, 4 * minute, 10) == 80);
    assert(gives("flag_duel", true, minute, 2) == 100 && gives("flag_duel", true, minute, 3) == 0);
}

unittest // What is added is always worked out from the base, and nothing goes beyond level 30
{
    enum mage = ClassId(1), rogue = ClassId(2);
    Earned gets(const ClassLevel[] levels, string source, uint ms, bool isWon = true, bool beaten = false, bool helps = false, bool stood = false)
    {
        const what = Happened(RunArea(1, 1), sourceNamed(source), ms, null, levelRows.steps, levelRows.rules[0]);
        return earnedBy(what, Taker(1, mage, 0, isWon, stood), levels, [Met(2, 0, beaten)], helps);
    }
    assert(gets(null, "arena", 4 * minute) == Earned(400, Less.none, [0, 0, 0, 0], 0, 400));
    // All at once: 400 for a second class, 400 of 1,000 for rest, 40 for the rival and 40 for helping
    assert(gets([ClassLevel(mage, 0, 1000), ClassLevel(rogue, 18_000)], "arena", 4 * minute, true, true, true) == Earned(400, Less.none, [400, 400, 40, 40], 0, 1280, 600));
    // The other class is at level 10, which begins at 18,000: of the missing 300 half are given and half are added
    assert(gets([ClassLevel(mage, 17_700), ClassLevel(rogue, 20_000)], "arena", 4 * minute) == Earned(400, Less.none, [150, 0, 0, 0], 17_700, 18_250));
    assert(gets([ClassLevel(mage, 18_000), ClassLevel(rogue, 20_000)], "arena", 4 * minute).after == 18_400);
    // Whoever loses beats no rival. Whoever stands still gets nothing at all, and keeps their rest
    assert(gets(null, "arena", 4 * minute, false, true, true) == Earned(320, Less.none, [0, 0, 0, 32], 0, 352));
    assert(gets([ClassLevel(mage, 10, 100), ClassLevel(rogue, 18_000)], "arena", 4 * minute, true, true, true, true) == Earned(0, Less.stoodStill, [0, 0, 0, 0], 10, 10, 100));
    // Two levels in one step: 1,900 + 1,000 + 1,000 + 1,000 = 4,900 is level 3
    const far = gets([ClassLevel(mage, 1900, 1000), ClassLevel(rogue, 18_000)], "six", 10 * minute);
    assert(far.after == 4900 && placeOf(levelRows.steps, far.before).level == 1 && placeOf(levelRows.steps, far.after) == LevelPlace(3, 900, 2000));
    // 100 before the end there is room for 100, and at the end for nothing
    assert(gets([ClassLevel(mage, 149_900, 700)], "arena", 4 * minute, true, true, true) == Earned(100, Less.none, [0, 0, 0, 0], 149_900, 150_000));
    assert(gets([ClassLevel(mage, 150_000, 0, 1000)], "arena", 4 * minute) == Earned(0, Less.none, [0, 0, 0, 0], 150_000, 150_000));
}

unittest // Two agree that one loses at once, and find each other again within a few seconds. After ten times that is far less than the 90 a minute of whoever plays
{
    uint each(uint ms, uint times)
    {
        uint both;
        foreach (isWon; [true, false])
        {
            Less less;
            both += baseOf(Happened(RunArea(1, 1), sourceNamed("arena"), ms, null, levelRows.steps, levelRows.rules[0]), Taker(1, ClassId(1), 0, isWon), [Met(2, times)], 0, less);
        }
        return both * minute / 2 / ms;
    }
    assert(each(4 * minute, 0) == 90 && each(minute, 0) == 110 && each(minute, 10) == 27);
}

unittest // Against nobody but computers it is whole, until that one row says something else. In a mission everybody else is a computer, and it says nothing of that
{
    ExperienceRulesDef rules = levelRows.rules[0];
    uint gives(string source)
    {
        Less less;
        return baseOf(Happened(RunArea(1, 1), sourceNamed(source), 5 * minute, null, levelRows.steps, rules), Taker(1, ClassId(1), 0, true), null, 0, less);
    }
    assert(gives("arena") == 400 && gives("narai_first_form") == 500);
    rules.computerPercent = 30;
    assert(gives("arena") == 120 && gives("narai_first_form") == 500);
}

unittest // The rows are looked at when the server starts
{
    LevelRows wrong = levelRows;
    wrong.steps = wrong.steps[0 .. 29];
    assert(wrong.problemOf);                // the highest has a next one
    wrong = levelRows;
    wrong.rules = null;
    assert(wrong.problemOf && !LevelRows.init.problemOf);
    wrong = levelRows;
    wrong.sources = wrong.sources ~ wrong.sources[$ - 1];
    assert(wrong.problemOf);
    assert(levelRows.sources[4].mission == MissionId(1));
}
