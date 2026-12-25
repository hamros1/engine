/// What every kind of Records keeps of levels. All numbers are worked out by hand on the real rows: a match of four minutes gives 400 and 320.
module engine.server.test.levelrecords;

import engine.game.defs : ClassId;
import engine.server.characters;
import engine.server.characters.memory : Memory;
import engine.server.levelrows;
import engine.server.test.deedrecords : asking, fought;
import engine.server.test.ends : endOf;
import engine.server.test.levelrules : levelRows, minute, sourceNamed;
import engine.server.test.records : Asker, Shelf;
import engine.server.test.support : mage, rogue;
import std.conv : text;

/// Of four minutes, or a mission of ten. The takers stand against each other in turn, and the first side wins.
package Happened over(RunArea area, const ulong[] accounts, string source = "arena", ubyte winner = 0, ClassId class_ = mage)
{
    Happened what = {area: area, source: sourceNamed(source), tookMs: 4 * minute, steps: levelRows.steps, rules: levelRows.rules[0]};
    if (what.source.mission)
    {
        what.tookMs = 10 * minute;
        foreach (ref row; levelRows.sources)
            if (row.mission == what.source.mission)
                what.ofMission ~= row.id;
    }
    Taker[] takers;
    foreach (i, account; accounts)
        takers ~= Taker(account, class_, cast(ubyte)(i % 2), i % 2 == winner);
    what.takers = takers;
    return what;
}

package Request asked(const Happened what)
{
    Request request = {kind: Request.Kind.earned, earned: what};
    return request;
}

void checkLevels(Shelf delegate() made)
{
    // Once for each area and account, whoever asks again and after whatever start. The one who lost the last time gets 10% for winning
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(700, "Erna"), bo = asker.account(9, "Bo");
        assert(!asker.look(erna).levels.length);
        const first = asker.answer(asked(over(RunArea(run, 5), [erna, bo])));
        assert(!first.fault.length && first.earned.earned == [Earned(400, Less.none, [0, 0, 0, 0], 0, 400), Earned(320, Less.none, [0, 0, 0, 0], 0, 320)], text(first.earned));
        assert(first.earned.levels == [LevelsOf(erna, [ClassLevel(mage, 400)]), LevelsOf(bo, [ClassLevel(mage, 320)])]);
        assert(asker.answer(asked(over(RunArea(run, 5), [erna, bo]))).earned == first.earned);
        asker = Asker(shelf);
        const next = asker.run;
        assert(asker.answer(asked(over(RunArea(run, 5), [erna, bo]))).earned == first.earned);
        assert(asker.look(erna).levels == [ClassLevel(mage, 400)] && asker.look(bo).levels == [ClassLevel(mage, 320)]);

        // The same area of another start is another match: 400 + 40 for Bo. Then he has won the last one, and it is 400 again
        const second = asker.answer(asked(over(RunArea(next, 5), [erna, bo], "arena", 1))).earned;
        assert(second.earned == [Earned(320, Less.none, [0, 0, 0, 0], 400, 720), Earned(400, Less.none, [0, 0, 40, 0], 320, 760)], text(second));
        assert(asker.answer(asked(over(RunArea(next, 6), [erna, bo], "arena", 1))).earned.earned[1] == Earned(400, Less.none, [0, 0, 0, 0], 760, 1160));

        // Another class begins at the beginning, and nothing doubles it while the first is at level 1. Two sources, one person
        const other = asker.answer(asked(over(RunArea(next, 7), [erna], "narai_first_form", 0, rogue))).earned;
        assert(other.earned == [Earned(500, Less.none, [0, 0, 0, 0], 0, 500)] && other.levels[0].levels == [ClassLevel(mage, 1040), ClassLevel(rogue, 500)]);
    }

    // Whoever stood still has a receipt and nothing else. Side by side with somebody new one gets 10%, unless that one stood still. Both are new here
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        auto what = over(RunArea(run, 1), [erna, bo], "narai_true_form");
        what.ofMission = null;                              // here nothing gets less by repeating it
        what.takers = [Taker(erna, mage, 0, true), Taker(bo, mage, 0, true)];
        assert(asker.answer(asked(what)).earned.earned == [Earned(600, Less.none, [0, 0, 0, 60], 0, 660), Earned(600, Less.none, [0, 0, 0, 60], 0, 660)]);
        what.area.area = 2;
        what.takers = [Taker(erna, mage, 0, true), Taker(bo, mage, 0, true, true)];
        const answer = asker.answer(asked(what)).earned;
        assert(answer.earned == [Earned(600, Less.none, [0, 0, 0, 0], 660, 1260), Earned(0, Less.stoodStill, [0, 0, 0, 0], 660, 660)]);
        assert(asker.answer(asked(what)).earned == answer && asker.look(bo).levels == [ClassLevel(mage, 660)]);

        // 30 times 600 and somebody new beside them: Erna is at level 10 after 18,000, and from then on Bo helps nobody
        uint area = 2;
        foreach (_; 0 .. 28)
        {
            what.area.area = ++area;
            what.takers = [Taker(erna, mage, 0, true)];
            asker.answer(asked(what));
        }
        assert(asker.look(erna).levels == [ClassLevel(mage, 1260 + 28 * 600)]);        // 18,060
        what.area.area = ++area;
        what.takers = [Taker(erna, mage, 0, true), Taker(bo, mage, 0, true)];
        const helped = asker.answer(asked(what)).earned.earned;
        assert(helped[0].extras == [0, 0, 0, 60] && helped[1].extras == [0, 0, 0, 0]);
        // With another class Erna is not new either, and it is doubled: 600 + 600
        what.area.area = ++area;
        what.takers = [Taker(erna, rogue, 0, true), Taker(bo, mage, 0, true)];
        const again = asker.answer(asked(what)).earned.earned;
        assert(again[0] == Earned(600, Less.none, [600, 0, 0, 60], 0, 1260) && again[1].extras == [0, 0, 0, 0]);
    }

    // The same two all day: ten times whole, then a quarter. Three duels for a flag, then nothing, and those have a count of their own. Somebody else beside them makes it whole
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo"), ulla = asker.account(3, "Ulla");
        uint area;
        Earned hers(string source, ulong[] accounts)
        {
            return asker.answer(asked(over(RunArea(run, ++area), accounts, source))).earned.earned[0];
        }
        foreach (_; 0 .. 10)
            assert(hers("arena", [erna, bo]).base == 400);
        assert(hers("arena", [erna, bo]) == Earned(100, Less.samePeople, [0, 0, 0, 0], 4000, 4100));
        assert(hers("arena", [erna, bo, ulla]).base == 100);        // Ulla is beside her
        assert(hers("arena", [erna, ulla, bo]).base == 400);        // and now against her
        foreach (_; 0 .. 3)
            assert(hers("flag_duel", [erna, bo]).base == 100);
        const more = hers("flag_duel", [erna, bo]);
        assert(!more.base && more.less == Less.samePeople && more.after == more.before);
    }

    // Whoever leaves before the end gets nothing, but they were met: after ten times it is a quarter
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        uint area;
        const(Earned)[] ends(bool left)
        {
            auto what = over(RunArea(run, ++area), [erna, bo]);
            auto takers = what.takers.dup;
            takers[1].left = left;
            what.takers = takers;
            return asker.answer(asked(what)).earned.earned;
        }
        foreach (_; 0 .. 10)
            assert(ends(true) == [Earned(400, Less.none, [0, 0, 0, 0], 400 * (area - 1), 400 * area), Earned(0, Less.left)]);
        assert(ends(true)[0] == Earned(100, Less.samePeople, [0, 0, 0, 0], 4000, 4100));
        assert(ends(false)[0].base == 100 && asker.look(bo).levels[0].experience == 80);      // and for him too
    }

    // A mission all day, in whatever form: three wins are whole, three give half, and then it is a quarter. Losing counts for nothing, and another class has a count of its own
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna");
        uint area;
        Earned plays(string form, ubyte winner = 0, ClassId class_ = mage)
        {
            auto what = over(RunArea(run, ++area), [erna], form, winner, class_);
            auto takers = what.takers.dup;
            takers[0].phases = 1;
            takers[0].ofPhases = 2;
            what.takers = takers;
            return asker.answer(asked(what)).earned.earned[0];
        }
        assert(plays("narai_first_form").base == 500 && plays("narai_true_form").base == 600 && plays("narai_true_form", 1).base == 300);
        assert(plays("narai_last_form") == Earned(700, Less.none, [0, 0, 0, 0], 1400, 2100));
        assert(plays("narai_first_form") == Earned(250, Less.sameMission, [0, 0, 0, 0], 2100, 2350));
        assert(plays("oil_cart").base == 300);                              // another mission
        assert(plays("narai_first_form").base == 250 && plays("narai_first_form").base == 250);
        foreach (_; 0 .. 3)
            assert(plays("narai_first_form").base == 125);
        assert(plays("narai_first_form", 0, rogue).base == 500);
    }

    // How it stands, asked without anything that is over
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna");
        asker.answer(asked(over(RunArea(run, 1), [erna])));
        Request request = {kind: Request.Kind.levels, account: erna};
        const answer = asker.answer(request);
        assert(!answer.fault.length && answer.earned.levels == [LevelsOf(erna, [ClassLevel(mage, 400)])] && !answer.earned.earned.length);
    }

    // In one moment with the match, and with the fight in a form. Somebody who is not there spoils all of it, and nothing is written
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        Request match = {kind: Request.Kind.matchEnded, end: endOf(run, 1, [erna, bo]), earned: over(RunArea(run, 1), [erna, bo])};
        foreach (_; 0 .. 2)
        {
            const answer = asker.answer(match);
            assert(answer.played == [1, 1] && answer.earned.earned[0].after == 400);
        }
        Request deed = asking(0, fought(RunArea(run, 2), [FightPart(erna, 4)]));
        deed.earned = over(RunArea(run, 2), [erna], "narai_last_form");
        foreach (_; 0 .. 2)
        {
            const answer = asker.answer(deed);
            assert(!answer.fault.length && answer.deed.fought[0].isFirst && answer.earned.earned[0] == Earned(700, Less.none, [0, 0, 0, 0], 400, 1100));
        }
        Request wrong = {kind: Request.Kind.matchEnded, end: endOf(run, 3, [erna, 77]), earned: over(RunArea(run, 3), [erna, 77])};
        assert(asker.answer(wrong).fault.length && asker.answer(asked(over(RunArea(run, 4), [erna, 77]))).fault.length);
        const character = asker.look(erna);
        assert(character.played == 1 && character.levels == [ClassLevel(mage, 1100)] && character.deeds.forms.length == 1);
    }
}

/// Pass: so many hours go by. 17 hours are two times 8: 100 more are doubled. A match gives 400, so 100 are added. Then the next 8 begin
package void checkRest(ref Asker asker, scope void delegate(uint hours) pass)
{
    const run = asker.run, erna = asker.account(1, "Erna");
    uint area;
    Earned plays() { return asker.answer(asked(over(RunArea(run, ++area), [erna]))).earned.earned[0]; }
    assert(plays() == Earned(400, Less.none, [0, 0, 0, 0], 0, 400));
    pass(17);
    assert(asker.look(erna).levels == [ClassLevel(mage, 400, 0, 17)]);
    assert(plays() == Earned(400, Less.none, [0, 100, 0, 0], 400, 900));
    assert(plays().extras[Extra.rested] == 0);          // 1,300
    pass(1000);                                         // a whole level of 2,000 is doubled, no more: 1,000 are added in three matches
    assert(plays() == Earned(400, Less.none, [0, 400, 0, 0], 1300, 2100, 600));
    pass(7);
    assert(plays() == Earned(400, Less.none, [0, 400, 0, 0], 2100, 2900, 200));
    assert(plays() == Earned(400, Less.none, [0, 200, 0, 0], 2900, 3500));
    assert(plays().after == 3900);
}

unittest
{
    static final class InMemory : Shelf
    {
        private Memory memory;

        this() { memory = new Memory; }
        Records open() { return memory; }
        void pass() {}
    }
    checkLevels(() => new InMemory);
    auto shelf = new InMemory;
    auto asker = Asker(shelf);
    checkRest(asker, (uint hours) { shelf.memory.levels.hour += hours; });
}
