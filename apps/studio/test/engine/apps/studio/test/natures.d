/// The six natures and their halves, on the real rows. Worked out by hand from the tables of PLANS section 55, without what Force adds.
module engine.apps.studio.test.natures;

import engine.apps.studio.test.given : given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : fromMs, toMs;
import engine.game.amounts : amountRange, cooldownMs;
import engine.game.auras : removeAuras;
import engine.game.cast_ : timesOf, whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : AuraEnd, CastFailure, Damaged;
import engine.game.forms : leapOf;
import engine.game.launch : trigger;
import engine.game.leaning : fits, stands;
import engine.game.modifiers : damageDoneFactor, healingDoneFactor, lastingMs, modified;
import engine.game.paces : beatOf, lastingOf;
import engine.game.procs : runSpellProcs;
import engine.game.rules : Rules;
import engine.game.space : rangeOf;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter, map, max, sum;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum heavy = SpellId(562), near = SpellId(563), certain = SpellId(564), swift = SpellId(565), far = SpellId(566), fate = SpellId(567);
private enum halfHeavy = SpellId(568), halfNear = SpellId(569), halfCertain = SpellId(570), halfSwift = SpellId(571), halfFar = SpellId(572), halfFate = SpellId(573);
private enum one = UnitId(1), two = UnitId(2);
private enum melee = ClassId(3);

private bool isNear(double a, double b, double slack = 1) => abs(a - b) <= slack;

/// What one row of a spell does, without Force.
private double amount(World w, uint spell, uint row, ubyte points = 0)
{
    const u = &w.unit(one);
    const def = w.rules.spell(SpellId(spell));
    const effect = w.rules.effectsOf(def.id)[row];
    const heals = effect.kind == EffectKind.heal || effect.aura == AuraKind.periodicHeal || effect.aura == AuraKind.healWhenHit;
    const force = effect.aura == AuraKind.absorb ? 1 : heals ? healingDoneFactor(w.rules, *u) : damageDoneFactor(w.rules, *u, def.schools);
    return amountRange(w.rules, *u, def, effect, points, Flags!TargetState.init).low / force;
}

private struct Button { uint class_, spell, row; double[3] amount; uint[3] ms; ubyte points; }

private immutable SpellId[3] natures = [SpellId(560), heavy, swift];

unittest // Main attacks: now, Heavy, Swift. The time is that of a stored use, or 0. A second in melee could only become 0.7 of 0.67 s: 9 tenths of the quarter are paid
{
    foreach (b; [
        Button(3, 53, 0, [9000, 13_500, 6975], [2000, 3000, 1333]),
        Button(4, 65, 0, [16_000, 24_000, 12_000], [3000, 4500, 2000]),
        Button(6, 108, 0, [14_000, 21_000, 10_500]),
        Button(6, 108, 1, [4000, 6000, 3000]),
        Button(5, 94, 0, [9000, 13_500, 6975], [2000, 3000, 1333]),
        Button(7, 116, 0, [7500, 11_250, 5625]),
        Button(8, 130, 0, [14_000, 21_000, 10_850], [2500, 3750, 1667]),
        Button(9, 139, 0, [18_000, 27_000, 13_500], [3000, 4500, 2000]),
        Button(11, 158, 0, [22_000, 33_000, 16_500]),
        Button(10, 147, 0, [17_000, 25_500, 12_750]),
        Button(12, 163, 0, [9500, 14_250, 7125]),
        Button(12, 163, 1, [9000, 13_500, 6750])])
        foreach (i, nature; natures)
        {
            auto w = given(ClassId(b.class_), [nature], melee);
            w.unit(one).stats[Stat.blowHaste] = w.unit(one).stats[Stat.castHaste] = 0;
            const def = w.rules.spell(SpellId(b.spell));
            const recharge = def.maxUses ? modified(w.rules, w.unit(one), def, SpellProperty.cooldown, def.rechargeMs) : 0;
            assert(isNear(amount(w, b.spell, b.row), b.amount[i]) && isNear(recharge, b.ms[i]), text(b, i, " ", amount(w, b.spell, b.row), " ", recharge));
        }
}

unittest // Their global cooldowns: half as long again, or two thirds, and never less than 0.7 s
{
    foreach (row; [[3, 53, 1000, 1500, 700], [4, 65, 1200, 1800, 800], [6, 108, 1200, 1800, 800], [5, 94, 1000, 1500, 700], [7, 116, 1200, 1800, 800],
        [8, 130, 1000, 1500, 700], [9, 139, 1200, 1800, 800], [11, 158, 1200, 1800, 800], [10, 147, 1200, 1800, 800], [12, 163, 1200, 1800, 800]])
        foreach (i, nature; natures)
        {
            auto w = given(ClassId(row[0]), [nature], melee);
            w.unit(one).stats[Stat.blowHaste] = w.unit(one).stats[Stat.castHaste] = 0;
            const times = timesOf(w, w.unit(one), w.rules.spell(SpellId(row[1])));
            assert(isNear(times.globalMs, row[2 + i]), text(row, i, " ", times));
            if (row[1] == 158)
                assert(isNear(times.castMs, [1500, 2250, 1000][i]), text(times));
        }
}

unittest // Big buttons. Meteor counts each stone, Command and Execute five marks: 10,000 + 5 x 7,000, and lines of 8,000 each
{
    foreach (b; [
        Button(3, 55, 0, [25_000 + 4 * 5000, 58_500, 40_500], [10_000, 13_000, 8000]),
        Button(4, 59, 0, [60_000, 78_000, 54_000], [10_000, 13_000, 8000]),
        Button(6, 314, 0, [30_000, 39_000, 27_000], [12_000, 15_600, 9600]),
        Button(5, 213, 1, [35_000, 45_500, 31_500], [12_000, 15_600, 9600]),
        Button(7, 118, 0, [16_000, 20_800, 14_400], [10_000, 13_000, 8000]),
        Button(7, 119, 0, [34_000, 44_200, 30_600]),
        Button(8, 131, 0, [5000, 6500, 4500], [10_000, 13_000, 8000]),
        Button(8, 351, 0, [40_000, 52_000, 36_000], points: 5),
        Button(9, 353, 0, [0, 0, 0], [10_000, 13_000, 8000]),
        Button(9, 356, 0, [45_000, 58_500, 40_500], points: 5),
        Button(9, 357, 0, [90_000, 117_000, 81_000], points: 5),
        Button(11, 159, 0, [6000, 7800, 5400], [8000, 10_400, 6400]),
        Button(10, 250, 0, [15, 15, 15], [12_000, 15_600, 9600]),
        Button(10, 251, 0, [75_000, 97_500, 67_500]),
        Button(12, 164, 0, [30_000, 39_000, 27_000], [6000, 7800, 4800])])
        foreach (i, nature; natures)
        {
            auto w = given(ClassId(b.class_), [nature], melee);
            const own = cooldownMs(w.rules, w.unit(one), w.rules.spell(SpellId(b.spell)));
            // Impale has all four growths of the beginning, Meteor all five stones
            const shown = b.spell == 250 || b.spell == 353 ? b.amount[i] : amount(w, b.spell, b.row, b.points);
            assert(isNear(shown, b.amount[i]) && isNear(own, b.ms[i]), text(b, i, " ", shown, " ", own));
        }
}

unittest // Wire keeps its six beats, in 3, 4.5 and 2 s, and also when one only leans: 6 beats of 38 or 25 steps
{
    foreach (i, nature; [SpellId(560), heavy, swift, halfHeavy, halfSwift])
    {
        auto w = given(ClassId(7), [nature], melee);
        const wire = w.rules.spell(SpellId(116));
        assert(beatOf(w.rules, w.unit(one), wire, w.rules.effectsOf(wire.id)[0]).count == [30, 45, 20, 38, 25][i]);
        assert(lastingOf(w.rules, w.unit(one), wire, 0).count == [180, 270, 120, 228, 150][i]);
        play(w, 1, order(two, StopAttack()));
        const hits = play(w, 300, use(one, 116)).filter!(hit => hit.spell == wire.id).array;
        assert(hits.length == 6 && isNear(hits[0].amount, [7500, 11_250, 5625, 9375, 6562.5][i] * damageDoneFactor(w.rules, w.unit(one), wire.schools), 2), text(i, hits.length, hits[0]));
    }
}

unittest // The buttons that a button turns into follow it: Awakened Slash, Barrage's blows, Own Will. Every third Slash does not
{
    auto w = given(melee, [heavy], melee);
    assert(isNear(amount(w, 410, 0), 21_000) && isNear(amount(w, 231, 0), 3750) && isNear(amount(w, 376, 0), 58_500) && isNear(amount(w, 176, 0), 4500));
    auto fist = given(ClassId(5), [swift], melee);
    fist.unit(one).stats[Stat.blowHaste] = 0;
    assert(isNear(amount(fist, 204, 0), 3100));
    // Shard is the main attack of the caster and not of the healer, Hex likewise
    assert(isNear(amount(given(ClassId(6), [heavy], melee), 65, 0), 16_000) && isNear(amount(given(ClassId(11), [heavy], melee), 139, 0), 18_000));
}

unittest // An empty main attack: its quick form is what it always was, 5,000 or 8,000 and its own global cooldown, whatever the nature. Only its leap goes as far as that of the main attack: 12 yards with Far
{
    foreach (row; [[3, 451, 5000, 1000], [5, 452, 5000, 1000], [4, 453, 8000, 1200], [9, 454, 8000, 1200], [10, 455, 8000, 1200]])
        foreach (nature; [SpellId(560), heavy, swift, far, fate, halfHeavy])
        {
            auto w = given(ClassId(row[0]), [nature], melee);
            w.unit(one).stats[Stat.blowHaste] = w.unit(one).stats[Stat.castHaste] = 0;
            const spell = w.rules.spell(SpellId(row[1]));
            assert(isNear(amount(w, row[1], 1), row[2]) && isNear(timesOf(w, w.unit(one), spell).globalMs, row[3]) && leapOf(w.rules, w.unit(one), spell) == (spell.leapsFrom && nature == far ? 12 : spell.leapsFrom),
                text(row, nature, " ", amount(w, row[1], 1), " ", timesOf(w, w.unit(one), spell)));
        }
}

unittest // Growths and rubble of whoever pays the main attack with them: one in 3, 4.5 and 2 s, or in 2, 3 and 1.33 s. The melee's take 4 s whatever they are, as Slash costs none
{
    foreach (row; [[4, 180, 270, 120], [6, 180, 270, 120], [3, 240, 240, 240], [10, 120, 180, 80]])
        foreach (i, nature; natures)
        {
            auto w = given(ClassId(row[0]), [nature], melee);
            const power = row[0] == 10 ? Power.rubble : Power.growths;
            w.unit(one).powers[power].parts = 0;
            uint steps;
            while (!w.unit(one).powers[power].whole)
            {
                play(w, 1);
                steps++;
            }
            assert(abs(cast(int) steps - row[1 + i]) <= 1, text(row, i, " ", steps));
        }
}

private int lost(World w, float gap, SpellId spell = SpellId.init)
{
    w.unit(one).body_.position = Vec3(0, -3, 0);
    w.unit(two).body_.position = Vec3(gap, -3, 0);
    w.unit(two).health = 400_000;
    Hit hit = {source: one, target: two, spell: spell, schools: Schools(School.arcane), defense: Defense.magic, amount: 10_000};
    return apply(w, hit).lost;
}

unittest // Near and Far: 8 yards count as near and 15 do not count as far. Measured when it lands, from middle to middle. Whoever fights in melee pays half for Far
{
    foreach (row; [[10, 563, 11_500, 10_000, 8500], [10, 566, 8500, 10_000, 11_500], [10, 569, 10_750, 10_000, 9250], [10, 572, 9250, 10_000, 10_750],
        [3, 566, 9250, 10_000, 11_500], [5, 566, 9250, 10_000, 11_500], [8, 572, 9625, 10_000, 10_750], [3, 563, 11_500, 10_000, 8500], [11, 566, 8500, 10_000, 11_500]])
    {
        auto w = given(ClassId(row[0]), [SpellId(row[1])], melee);
        foreach (i, gap; [3f, 8f, 8.1f, 15f, 15.1f])
            assert(isNear(lost(w, gap), row[2 + [0, 0, 1, 1, 2][i]]), text(row, gap, " ", lost(w, gap)));
    }
}

unittest // Ranges: 20 yards and more by 10 less or 6 more. A melee's main attack leaps 4 yards further, and neither Tether's 12 nor a melee's Impale changes
{
    foreach (row; [[4, 65, 30, 20, 36, 25, 33], [4, 89, 12, 12, 12, 12, 12], [5, 95, 20, 10, 26, 15, 23], [8, 132, 25, 15, 31, 20, 28], [3, 68, 25, 15, 31, 20, 28], [3, 229, 15, 15, 19, 15, 17]])
        foreach (i, nature; [SpellId(560), near, far, halfNear, halfFar])
        {
            auto w = given(ClassId(row[0]), [nature], melee);
            assert(rangeOf(w, w.unit(one), w.rules.spell(SpellId(row[1]))) == row[2 + i], text(row, i));
        }
    foreach (row; [[3, 53], [5, 94], [8, 130]])
        foreach (i, nature; [SpellId(560), near, far, halfFar])
        {
            auto w = given(ClassId(row[0]), [nature], melee);
            assert(leapOf(w.rules, w.unit(one), w.rules.spell(SpellId(row[1]))) == [8, 8, 12, 10][i]);
            w.unit(one).body_.position = Vec3(-6, -3, 0);
            w.unit(two).body_.position = Vec3(5, -3, 0);
            assert((whyNot(w, w.unit(one), SpellId(row[1]), two, false) == CastFailure.none) == (nature == far));      // 11 yards
        }
}

/// How often it comes, one try after the other. Each finds the button dark.
private int[] tries(World w, uint spell, SpellId lit, int number)
{
    int[] when;
    foreach (i; 1 .. number + 1)
    {
        runSpellProcs(w, w.unit(one), two, w.rules.spell(SpellId(spell)), 0, false);
        if (has(w, one, lit))
            when ~= i;
        removeAuras(w, w.unit(one), AuraEnd.removed, (const ref aura) => aura.spell == lit);
    }
    return when;
}

unittest // Certain: Own Will with every 7th Slash, Second Meteor with every 4th Debris, Death Point with every 5th Cut
{
    foreach (row; [[3, 53, 375, 7], [10, 147, 373, 4], [8, 130, 366, 5], [4, 65, 380, 4], [5, 94, 384, 4], [12, 163, 396, 7]])
    {
        const when = tries(given(ClassId(row[0]), [certain], melee), row[1], SpellId(row[2]), row[3] * 5);
        assert(when.length == 5, text(row, when));
        foreach (i, at; when)
            assert(at == row[3] * (i + 1), text(row, when));
    }
}

unittest // Leaning towards it: luck, but never more than 14 Slashes. Fate: Second Meteor 25% x 1.6, and x 1.3
{
    const when = tries(given(melee, [halfCertain], melee), 53, SpellId(375), 3000);
    int before, longest;
    foreach (at; when)
    {
        longest = max(longest, at - before);
        before = at;
    }
    assert(longest == 14 && when.length > 450 && when.length < 620, text(longest, " ", when.length));   // 15% and what comes of itself: 502
    foreach (row; [[567, 800], [573, 650], [560, 500]])
    {
        const found = tries(given(ClassId(10), [SpellId(row[0])], melee), 147, SpellId(373), 2000).length;
        assert(abs(cast(int) found - row[1]) < 70, text(row, " ", found));       // three times 21.9
    }
}

unittest // Heavy: the chance of a main attack is half as high again, with Swift two thirds. The dice of blows taken do not change
{
    import engine.game.luck : chanceOf;
    foreach (i, nature; natures)
    {
        auto w = given(ClassId(8), [nature], melee);
        foreach (ref proc; w.rules.procsOf(SpellId(362)) ~ w.rules.procsOf(SpellId(128)))
            if (proc.chance < 100)
            {
                const now = chanceOf(w.rules, w.unit(one), proc.trigger, proc.chance, proc.on.has(ProcOn.spell) ? SpellId(130) : SpellId.init);
                assert(isNear(now, proc.on.has(ProcOn.struck) ? 25 : proc.chance * [1, 1.5, 2.0 / 3][i], 0.01), text(proc.trigger, now));
            }
    }
}

unittest // Light: 8 s, twice as long with Certain and half as long again when one leans. What it does: 25% more, 5% less. Own Will: 45,000
{
    foreach (i, nature; [SpellId(560), certain, halfCertain, fate, halfFate])
    {
        auto w = given(melee, [nature], melee);
        assert(lastingMs(w.rules, w.unit(one), w.rules.spell(SpellId(375)), 0) == [8000, 16_000, 12_000, 8000, 8000][i]);
        assert(lastingMs(w.rules, w.unit(one), w.rules.spell(SpellId(54)), 0) == 9000);        // Rend is no light
        trigger(w, w.unit(one), SpellId(375), one);
        assert(isNear(amount(w, 376, 0), [45_000, 42_750, 43_875, 56_250, 50_625][i]), text(i, " ", amount(w, 376, 0)));
        assert(isNear(amount(w, 53, 0), [9000, 9000, 9000, 7200, 8100][i]));
    }
}

unittest // Heavy that leans towards Near: both, and the whole one is not weaker for it. 13,500 up close and 7.5% more
{
    auto w = given(melee, [heavy, halfNear], melee);
    assert(isNear(amount(w, 53, 0), 13_500));
    w.unit(one).body_.position = Vec3(-3, -3, 0);
    const hits = play(w, 30, use(one, 53), order(one, StopAttack())).filter!(hit => hit.spell == SpellId(53)).array;
    assert(hits.length == 1 && isNear(hits[0].amount, 13_500 * 1.04 * 1.075, 2), text(hits));
}

unittest // One leans only towards a neighbour. The opposite, the same one and one without a nature are refused
{
    const rules = new Rules(Content.named("../..", "free").load!Tables);
    enum first = 151, half = 158;
    foreach (i; 0 .. 6)
        foreach (k; 0 .. 6)
        {
            const beside = (i + 1) % 6 == k || (k + 1) % 6 == i;
            assert(stands(rules, [TalentId(first + i), TalentId(half + k)]) == beside, text(i, k));
            assert(fits(rules, [TalentId(first + i)], TalentId(half + k)) == beside);
        }
    assert(!stands(rules, [TalentId(150), TalentId(half)]) && !stands(rules, [TalentId(half)]) && stands(rules, [TalentId(150), TalentId(157)]) && !stands(rules, [TalentId(9999)]));
}

unittest // In the pause before a round it is heard too, and waits: a match goes on with what one brought
{
    import engine.apps.studio.test.rounds : arena;
    import engine.game.rounds : isBreak;
    import engine.game.step : ChooseWhole, step;
    auto w = arena();
    step(w, null);
    assert(isBreak(w));
    step(w, [order(one, ChooseWhole([TalentId(151), TalentId(159)]))]);
    assert(w.unit(one).plansWhole && w.unit(one).plannedWhole == [TalentId(151), TalentId(159)] && !w.unit(one).talents.length);
}
