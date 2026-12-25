/// What the interface says of experience and levels, and how it is put together. All ours: docs/PLANS.md, section 70.
module engine.client.levelrows;

import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.protocol.levels;
import engine.uimodel.views : AdvanceView, LevelView;
import std.algorithm : min;
import std.array : join, replace;
import std.conv : text;
import std.format : format;

/// {count}, {level}, {into}, {needed} and {next} are filled in.
enum LevelLine : ubyte { level, levelRested, into, full, title, none, next, last, reached, won, lost, second, rested, rival, helping, stoodStill, samePeople, sameMission, spent }

@Table("level_texts") struct LevelTextDef
{
    @Key @Numbered uint id;
    LevelLine line;
    @MaxLength(80) string text;
}

string textOf(const LevelTextDef[] rows, LevelLine line, uint count = 0)
{
    foreach (ref row; rows)
        if (row.line == line)
            return row.text.replace("{count}", format("%,d", count)).replace("{level}", text(count));
    throw new Exception(text("level_texts has no line ", line));
}

private float shareOf(const LevelRow row)
{
    return row.needed ? float(row.into) / row.needed : 1;
}

LevelView viewOf(const LevelTextDef[] rows, const Progress told)
{
    if (!told.now.level)
        return LevelView.init;
    LevelView view = {level: rows.textOf(told.rested ? LevelLine.levelRested : LevelLine.level, told.now.level), share: shareOf(told.now)};
    view.into = told.now.needed ? rows.textOf(LevelLine.into).replace("{into}", format("%,d", told.now.into)).replace("{needed}", format("%,d", told.now.needed)) : rows.textOf(LevelLine.full);
    if (told.rested && told.now.needed)     // what is doubled is twice what rest adds
        view.rested = min(1.0f, view.share + 2 * float(told.rested) / told.now.needed);
    return view;
}

/// Three lines and a bar, and a fourth if it was less than usual.
AdvanceView viewOf(const LevelTextDef[] rows, const ExperienceGained told, uint number)
{
    uint all = told.experience;
    string[] why;
    if (told.experience)
        why ~= rows.textOf(told.isWon ? LevelLine.won : LevelLine.lost, told.experience);
    foreach (ref one; told.more)
    {
        all += one.experience;
        why ~= rows.textOf(cast(LevelLine)(LevelLine.second + one.why - More.second), one.experience);
    }
    AdvanceView view = {number: number, title: all ? rows.textOf(LevelLine.title, all) : rows.textOf(LevelLine.none), why: why.join(", "), from: shareOf(told.before), to: shareOf(told.now)};
    view.next = told.now.needed ? rows.textOf(LevelLine.next, told.now.needed - told.now.into).replace("{next}", text(told.now.level + 1)) : rows.textOf(LevelLine.last);
    final switch (told.less)
    {
    case Lessened.none:
        break;
    case Lessened.stoodStill:
        view.less = rows.textOf(LevelLine.stoodStill);
        break;
    case Lessened.samePeople:
        view.less = rows.textOf(all ? LevelLine.samePeople : LevelLine.spent);
        break;
    case Lessened.sameMission:
        view.less = rows.textOf(LevelLine.sameMission);
        break;
    }
    if (!all)                       // first why there is none
    {
        view.why = view.next;
        view.next = view.less;
        view.less = null;
    }
    if (told.now.level > told.before.level)
    {
        view.reached = told.now.level;
        view.words = rows.textOf(LevelLine.reached);
    }
    return view;
}

version (unittest) private LevelTextDef[] lines()
{
    import std.traits : EnumMembers;

    LevelTextDef[] all;
    foreach (line; EnumMembers!LevelLine)
        all ~= LevelTextDef(line + 1, line, line == LevelLine.into ? "{into} of {needed}" : line == LevelLine.level || line == LevelLine.levelRested ? text(line, " {level}") : line == LevelLine.next ? "{count} to {next}"
            : line == LevelLine.none || line == LevelLine.last || line == LevelLine.full || line == LevelLine.reached || line == LevelLine.stoodStill || line == LevelLine.samePeople || line == LevelLine.sameMission || line == LevelLine.spent ? text(line) : text(line, " {count}"));
    return all;
}

unittest // 500 of 2,000 are a quarter. Rest that adds 100 doubles 200 of them, which is a tenth more
{
    const view = viewOf(lines, Progress(1, LevelRow(7, 500, 2000), 100));
    assert(view.level == "levelRested 7" && view.into == "500 of 2,000" && view.share == 0.25f && view.rested == 0.35f);
    assert(viewOf(lines, Progress(1, LevelRow(30))) == LevelView("level 30", "full", 1) && viewOf(lines, Progress.init) == LevelView.init);
}

unittest // 400 and 40, from 1,800 of level 7 into 240 of level 8
{
    const view = viewOf(lines, ExperienceGained(1, true, 400, Lessened.none, [MoreRow(More.rival, 40)], LevelRow(7, 1800, 2000), LevelRow(8, 240, 2000)), 3);
    assert(view == AdvanceView(3, "title 440", "1,760 to 9", "won 400, rival 40", null, 0.9f, 0.12f, 8, "reached"), text(view));
    const still = viewOf(lines, ExperienceGained(1, true, 0, Lessened.stoodStill, null, LevelRow(7, 0, 2000), LevelRow(7, 0, 2000)), 4);
    assert(still.title == "none" && still.next == "stoodStill" && still.why == "2,000 to 8" && !still.less.length && !still.reached);
    const spent = viewOf(lines, ExperienceGained(1, true, 0, Lessened.samePeople, null, LevelRow(7, 0, 2000), LevelRow(7, 0, 2000)), 4);
    assert(spent.next == "spent" && spent.why == "2,000 to 8");
    const half = viewOf(lines, ExperienceGained(1, false, 160, Lessened.samePeople, [MoreRow(More.second, 160)], LevelRow(29, 8300, 8400), LevelRow(30)), 5);
    assert(half.why == "lost 160, second 160" && half.less == "samePeople" && half.next == "last" && half.to == 1 && half.reached == 30);
}
