/// What a fight in a form gives. All numbers are worked out by hand.
module engine.game.test.deeds;

import engine.game.deeds;
import engine.game.talks : MissionId;

@safe pure nothrow:

private enum last = FormKey(MissionId(2), 3);

unittest // Phases from 100, 50, 20 and 5%. Of 1,800,000 health half is 900,000, a fifth 360,000 and a twentieth 90,000
{
    static immutable ubyte[] phases = [100, 50, 20, 5];
    assert(phasesPassed(phases, 1_800_000, 1_800_000) == 0 && phasesPassed(phases, 900_001, 1_800_000) == 0);
    assert(phasesPassed(phases, 900_000, 1_800_000) == 1 && phasesPassed(phases, 360_001, 1_800_000) == 1);
    assert(phasesPassed(phases, 360_000, 1_800_000) == 2 && phasesPassed(phases, 90_000, 1_800_000) == 3 && phasesPassed(phases, 1, 1_800_000) == 3);
    assert(phasesPassed(phases, 0, 1_800_000) == 4 && phasesPassed([100], 5, 1_800_000) == 0 && phasesPassed([100], 0, 1_800_000) == 1);
}

unittest // Lost after two phases: two marks and nothing else, also beside a newcomer. Twelve marks of a form with three phases are four wins
{
    const lost = FormFight(last, false, 0, 2);
    const FormStanding old = {key: last, isWon: true, marks: 5};
    assert(gainOf(lost, 2, true, old, [FormStanding(last)]) == FormGain(false, false, false, 2, 0));
    assert(after(old, lost, gainOf(lost, 2, true, old, null), 1) == FormStanding(last, true, false, 0, 0, 7));
    const won = FormFight(last, true, 200_000, 2);
    FormStanding mine;
    foreach (_; 0 .. 4)
        mine = after(mine, won, gainOf(won, 3, false, mine, [old]), 1);
    assert(mine.marks == 12 && mine.isWon && !mine.withVow && !mine.bestMs && mine.friends == 1);
}

unittest // Whoever wins with a newcomer has two more: 4 + 2. The newcomer beside an old hand has 4, and two newcomers both help each other. Nobody helps themselves
{
    const won = FormFight(last, true, 271_500, 2);
    const FormStanding old = {key: last, isWon: true}, fresh = {key: last};
    assert(gainOf(won, 4, false, old, [fresh]) == FormGain(false, false, false, 6, 2));
    assert(gainOf(won, 4, false, fresh, [old]) == FormGain(true, false, false, 4, 0));
    assert(gainOf(won, 4, false, fresh, [fresh]) == FormGain(true, false, false, 6, 2));
    const alone = FormFight(last, true, 271_500, 1);
    assert(gainOf(alone, 4, false, fresh, null) == FormGain(true, false, true, 4, 0));
}

unittest // Gold can come later than the title, and once. Later wins without a vow take nothing away, nor do they change who was there the first time
{
    const won = FormFight(last, true, 300_000, 3);
    FormStanding mine;
    mine = after(mine, won, gainOf(won, 4, false, mine, null), 2);
    assert(mine == FormStanding(last, true, false, 0, 2, 4));
    const gain = gainOf(won, 4, true, mine, null);
    assert(!gain.isNew && gain.isGolden);
    mine = after(mine, won, gain, 1);
    assert(mine == FormStanding(last, true, true, 0, 2, 8) && !gainOf(won, 4, true, mine, null).isGolden);
    assert(after(mine, won, gainOf(won, 4, false, mine, null), 0).withVow);
}

unittest // A time counts only alone, also when a friend has left meanwhile. As fast as before is not faster
{
    const FormStanding best = {key: last, isWon: true, bestMs: 271_500};
    bool isBetter(uint ms, ubyte players) { return gainOf(FormFight(last, true, ms, players), 4, false, best, null).isBetter; }
    assert(isBetter(271_499, 1) && !isBetter(271_500, 1) && !isBetter(271_501, 1) && !isBetter(100_000, 2));
    assert(beats(1, 0) && beats(5, 6) && !beats(6, 6));
}

unittest // The first form is there for everybody. The third is opened by the second, whoever of the group has won it
{
    assert(isOpenFor(0, null) && !isOpenFor(1, null) && isOpenFor(1, [1]) && !isOpenFor(2, [1]) && isOpenFor(2, [1, 1, 2]));
}

unittest // Rows: a title for winning, gold for the vow, and the mask for the fastest, which nobody has by winning
{
    const rows = [FormRewardDef(1, last.mission, 3, RewardWhen.won, Gives.title, 1), FormRewardDef(2, last.mission, 3, RewardWhen.vow, Gives.golden, 1),
        FormRewardDef(3, last.mission, 3, RewardWhen.fastest, Gives.item, 5), FormRewardDef(4, last.mission, 1, RewardWhen.won, Gives.item, 2)];
    assert(rewardsFor(rows, last, RewardWhen.won) == rows[0 .. 1] && rewardsFor(rows, last, RewardWhen.fastest) == rows[2 .. 3]);
    assert(rewardsFor(rows, FormKey(last.mission, 1), RewardWhen.won) == rows[3 .. 4] && !rewardsFor(rows, FormKey(last.mission, 2), RewardWhen.won).length);
    const plain = [FormStanding(last, true)], golden = [FormStanding(last, true, true)];
    assert(has(rows, plain, Gives.title, 1) && !has(rows, plain, Gives.golden, 1) && has(rows, golden, Gives.golden, 1));
    assert(!has(rows, golden, Gives.item, 5) && !has(rows, golden, Gives.item, 2) && !has(rows, null, Gives.title, 1) && !has(rows, golden, Gives.title, 2));
}

unittest // 34 of a thousand, rounded down, and one as long as anybody has it
{
    assert(ofThousand(7, 200) == 35 && ofThousand(2, 3) == 666 && ofThousand(1, 5000) == 1 && ofThousand(0, 5000) == 0 && ofThousand(3, 3) == 1000 && ofThousand(0, 0) == 0);
}
