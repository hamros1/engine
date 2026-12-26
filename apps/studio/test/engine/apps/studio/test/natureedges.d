/// Where the natures meet other rules, on the real rows: floors, spirits, places, what is sent back, and when a count begins anew. Worked out by hand.
module engine.apps.studio.test.natureedges;

import engine.apps.studio.test.given : given;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.rounds : arena, await, comeBack, fall, run;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.amounts : amountRange;
import engine.game.cast_ : cooldownEnds;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : Outcome;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.modifiers : damageDoneFactor;
import engine.game.procs : runPeriodicProcs;
import engine.game.rules : Rules;
import engine.game.step : ChooseWhole, step, StopAttack;
import engine.game.unit;
import engine.game.uses : rechargeOf;
import engine.game.world : World;
import std.conv : text;
import std.math : abs, PI;

private enum unshaped = SpellId(560), heavy = SpellId(562), near = SpellId(563), certain = SpellId(564), swift = SpellId(565), far = SpellId(566), fate = SpellId(567);
private enum one = UnitId(1), two = UnitId(2);
private enum blade = ClassId(3), fist = ClassId(5), cutter = ClassId(8), hexer = ClassId(9), mind = ClassId(10);

private double amount(World w, uint spell)
{
    const def = w.rules.spell(SpellId(spell));
    return amountRange(w.rules, w.unit(one), def, w.rules.effectsOf(def.id)[0], 0, Flags!TargetState.init).low;
}

unittest // Where the global cooldown is at its floor already nothing is lost: Hundred Cuts at 0.5 s, and Strike in Overdrive at 0.7. Heavy and Fate gain and lose there as ever
{
    foreach (row; [[8, 450, 0], [5, 94, 103]])
    {
        World with_(SpellId nature)
        {
            auto w = given(ClassId(row[0]), [nature], blade);
            if (row[2])
                trigger(w, w.unit(one), SpellId(row[2]), one);
            return w;
        }
        const plain = amount(with_(unshaped), row[1]);
        assert(plain > 0 && abs(amount(with_(swift), row[1]) - plain) < 1, text(row, plain, " ", amount(with_(swift), row[1])));
        assert(abs(amount(with_(heavy), row[1]) - plain * 1.5) < 1 && abs(amount(with_(fate), row[1]) - plain * 0.8) < 1,
            text(row, plain, " ", amount(with_(heavy), row[1]), " ", amount(with_(fate), row[1])));
    }
}

unittest // Debris for a minute, as often as there is a stone: five at first and then one every 2, 3 or 1.33 s. So Heavy gains a little and pays, and Swift gains
{
    double[] all;
    foreach (i, nature; [unshaped, heavy, swift])
    {
        auto w = given(mind, [nature], blade);
        double sum = 0;
        uint thrown;
        foreach (_; 0 .. 3600)
        {
            w.unit(two).health = 450_000;
            const ready = w.unit(one).globalCooldownEnds <= w.now && w.unit(one).powers[Power.rubble].whole > 0;
            const hits = ready ? play(w, 1, use(one, 147), order(two, StopAttack())) : play(w, 1);
            thrown += ready;
            foreach (hit; hits)
                if (hit.source == one && hit.spell == SpellId(147))
                    sum += hit.amount;
        }
        assert(abs(cast(int) thrown - [35, 25, 50][i]) <= 1, text(i, " ", thrown));        // 5 + 60 / 2, 5 + 60 / 3, 5 + 60 / 1.33
        all ~= sum;
    }
    assert(all[1] / all[0] > 1.0 && all[1] / all[0] < 1.15 && all[2] / all[0] > 1.0 && all[2] / all[0] < 1.15, text(all));     // 25 x 1.5 = 37.5, and 50 x 0.75
}

unittest // Patience: all uses come back 3 s after the last. That is a cooldown like the others: 4.5 s, and 2 s
{
    foreach (i, nature; [unshaped, heavy, swift])
    {
        auto w = given(blade, [SpellId(504), nature], blade);
        assert(rechargeOf(w, w.unit(one), w.rules.spell(SpellId(53))) == fromMs([3000, 4500, 2000][i]), text(i));
    }
}

unittest // Barrage takes two uses. With none, and the next one a second away, it is ready one recharge after that: 2, 3 or 1.33 s
{
    foreach (i, nature; [unshaped, heavy, swift])
    {
        auto w = given(fist, [nature], blade);
        w.unit(one).uses[SpellId(94)] = Stored(0, w.now + Ticks(60));
        const ends = cooldownEnds(w, w.unit(one), w.rules.spell(SpellId(203)));
        assert(abs((ends - w.now).count - [180, 240, 140][i]) <= 1, text(i, " ", (ends - w.now).count));
        w.unit(one).uses[SpellId(94)] = Stored(1, w.now + Ticks(60));
        assert(cooldownEnds(w, w.unit(one), w.rules.spell(SpellId(203))) == w.now + Ticks(60));
    }
}

unittest // Whoever changes their nature begins to count anew, and so does everybody with the next round, through a real one
{
    const content = Content.named("../..", "free");
    auto calm = new World(new Rules(even(content.load!Tables)), buildCollision(content.at.load!MapTables), ModeId.init, 1);
    calm.spawn(blade, 80, 0, Body(Vec3(-3, -3, 0), 0), null, [TalentId(153)]);
    calm.unit(one).tallies = [Tally(SpellId(375), 6, 7)];
    step(calm, [order(one, ChooseWhole([TalentId(154)]))]);
    assert(calm.unit(one).talents == [TalentId(154)] && !calm.unit(one).tallies.length);

    auto w = arena(1, blade, blade, certain);
    await(w);
    run(w, 5);
    w.unit(one).tallies = [Tally(SpellId(375), 6, 7)];
    run(w, 5);
    assert(w.unit(one).tallies == [Tally(SpellId(375), 6, 7)]);
    fall(w, two);
    comeBack(w);
    assert(w.rounds.number == 2 && !w.unit(one).tallies.length);
}

/// Hex so many times inside one's own Domain. Which of them came back at once?
private bool[] inside(SpellId nature, ulong seed, int times)
{
    auto w = given(hexer, [nature], ClassId(4));
    w.random = Random(seed);
    w.unit(one).powers[Power.spite].parts = 100 * powerUnit;
    play(w, 74, use(one, 145));
    foreach (_; 0 .. 30)
        if (!w.zones.length)
            play(w, 1);
    assert(w.zones.length == 1);
    bool[] won;
    foreach (_; 0 .. times)
    {
        w.unit(one).globalCooldownEnds = w.now;
        w.unit(one).uses = null;
        w.unit(two).health = 450_000;
        play(w, 1, use(one, 139), order(two, StopAttack()));
        won ~= w.unit(one).globalCooldownEnds <= w.now;
    }
    return won;
}

unittest // The luck of the Domain is luck like the other: with Certain every fourth, with Fate 40%. Its own rule, that three misses are enough, stays
{
    int[2] wins;
    foreach (seed; 1 .. 41)
    {
        foreach (i, won; inside(certain, seed, 12))
            assert(won == (i % 4 == 3), text(seed, " ", i));
        foreach (i, nature; [unshaped, fate])
        {
            int misses;
            foreach (won; inside(nature, seed, 24))
            {
                misses = won ? 0 : misses + 1;
                wins[i] += won;
                assert(misses <= 3);
            }
        }
    }
    // Of 960. One win in 2.73 uses and in 1 + 0.6 + 0.36 + 0.216 = 2.18, a little less for the rule that nobody wins four times in a row
    assert(abs(wins[0] - 350) < 45 && abs(wins[1] - 432) < 45, text(wins));
}

unittest // Infest gives a Shard back with 10% of its ticks: every tenth, or 16%. It is no luck of the main attack, so Heavy changes nothing
{
    foreach (row; [[560, 200], [562, 200], [564, 200], [567, 320]])
    {
        auto w = given(ClassId(4), [SpellId(row[0])], blade);
        int found;
        foreach (i; 1 .. 2001)
        {
            w.unit(one).uses[SpellId(65)] = Stored(0, w.now + Ticks(60));
            runPeriodicProcs(w, one, SpellId(58), true);
            const back = w.unit(one).uses[SpellId(65)].count;
            found += back;
            if (row[0] == 564)
                assert(back == (i % 10 == 0), text(i));
        }
        assert(abs(found - row[1]) < 55, text(row, found));       // four times 13.4
    }
}

unittest // Half of a blow of 10,000 goes back as it landed. Near has nothing to do with it a second time, neither for whoever sends it nor for the blow
{
    foreach (nature; [unshaped, near])
    {
        auto w = given(hexer, [nature], blade);
        foreach (spell; [129, 141, 294])                        // a mark, the Circle, and Shared Fate
            trigger(w, w.unit(one), SpellId(spell), spell == 129 ? two : one);
        const before = w.unit(two).health;
        Hit blow = {source: two, target: one, spell: SpellId(53), schools: Schools(School.physical), outcome: Outcome.hit, amount: 10_000};
        const lost = apply(w, blow).lost;
        assert(lost > 9000 && before - w.unit(two).health == lost / 2, text(nature, " ", lost, " ", before - w.unit(two).health));
    }
}

unittest // Crack goes 15 yards, and 4 further with Far: whoever stands 18.5 yards away is struck, and at 20 nobody is
{
    foreach (row; [[560, 145, 1], [560, 160, 0], [566, 185, 1], [566, 200, 0]])
    {
        auto w = given(blade, [SpellId(row[0])], blade);
        w.unit(one).body_ = Body(Vec3(-9, -3, 0), 0);
        w.unit(two).body_ = Body(Vec3(-4, -3, 0), PI);
        const third = w.spawn(blade, 80, 1, Body(Vec3(-9 + row[1] / 10f, -3, 0), PI));
        const before = w.unit(UnitId(3)).health;
        trigger(w, w.unit(one), SpellId(229), two);
        play(w, 2, order(two, StopAttack()));
        assert((w.unit(UnitId(3)).health < before) == (row[2] == 1), text(row));
    }
}
