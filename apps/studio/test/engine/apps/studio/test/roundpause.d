/// What comes after a round, on the real rows: 2 s, 120 steps, in which whoever fell lies there, then the 15 s with the cards. And who wins when the time is up.
module engine.apps.studio.test.roundpause;

import engine.apps.studio.test.livingweapon : order, use;
import engine.apps.studio.test.rounds : arena, await, comeBack, fall, run;
import engine.core.math : Vec3;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.rounds : isBreak, isBroughtBack, isPause, leader;
import engine.game.step;
import engine.game.talents : onOffer;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind;
import std.conv : text;
import std.sumtype : match;

private enum one = UnitId(1), two = UnitId(2), third = UnitId(3);
private enum vows = TalentRowId(4);
private enum uint slash = 53;

/// The winner, or -1 for a draw, or -2 if the match did not end in this step.
private int outcome(const World w)
{
    int found = -2;
    foreach (ref event; w.events)
        event.match!((const MatchEnded end) { found = end.draw ? -1 : end.winner; }, (const _) {});
    return found;
}

private World fighting()
{
    auto w = arena;
    await(w);
    step(w, null);
    return w;
}

unittest // The round is won in the step of the blow. For 120 steps nothing hurts and nobody acts, in step 121 all are back with their cards, and in step 601 they fight.
{
    auto w = fighting;
    trigger(w, w.unit(two), SpellId(54), one);                          // it bleeds
    w.unit(one).attacking = two;
    run(w, 5, use(one, slash));
    const ends = w.now + Ticks(1), health = w.unit(one).health;
    w.unit(one).body_.position.z = 3;                                   // in a leap
    w.unit(one).body_.medium = Medium.air;
    fall(w, two);
    assert(w.now == ends && w.rounds.won == [1] && w.rounds.number == 2 && w.rounds.begins == ends + Ticks(1020) && !w.ended);
    const from = w.unit(one).body_.position;
    foreach (i; 1 .. 121)
    {
        assert(isBreak(w) && isPause(w) && !w.unit(two).alive && !w.unit(one).offered.length && !onOffer(w, w.unit(one), vows).length);
        step(w, [order(one, Move(Vec3(1, 0, 0), 1)), use(one, slash), order(one, ChooseTalent(TalentId(13)))]);
        assert(w.unit(one).health == health && !w.unit(one).planned.length && w.rounds.won == [1] && !w.events.length, text(i));
    }
    const lands = w.unit(one).body_;
    assert(lands.medium == Medium.ground && lands.position.z < 0.1 && lands.position.x - from.x < 0.5);
    assert(isPause(w) && w.now == ends + Ticks(120));
    step(w, null);
    assert(!isPause(w) && isBroughtBack(w) && w.unit(two).alive && w.unit(one).offered.length == 3 && w.rounds.won == [1]);
    await(w);
    assert(w.now == ends + Ticks(1020) && isBreak(w));
    step(w, null);
    assert(!isBreak(w));
    fall(w, two);                                                       // that decides the match: no pause
    assert(w.ended && outcome(w) == 0 && w.rounds.won == [2]);
}

unittest // A cast of whoever lives stops with the round, and what flies hits nobody.
{
    auto w = fighting;
    w.unit(two).cast_ = Cast(SpellId(slash), one, w.now + Ticks(50), 0, Ticks(60));
    w.projectiles ~= typeof(w.projectiles[0])(two, one, SpellId(slash), typeof(w.projectiles[0].impact).init, w.now + Ticks(20));
    const health = w.unit(two).health;
    fall(w, one);
    assert(!w.unit(two).isCasting && w.events.any!(e => e.match!((const CastStopped stop) => stop.caster == two, (const _) => false)));
    foreach (_; 0 .. 120)
    {
        step(w, null);
        assert(!w.events.length && w.unit(two).health == health);
    }
    step(w, null);
    assert(!w.projectiles.length && w.unit(one).alive);
}

unittest // Both fall in one step: both lie there for the 120 steps, nobody has the round, and the same one begins 1,020 steps later without a new card.
{
    auto w = fighting;
    const ends = w.now + Ticks(1), dealt = w.unit(one).talents.length;
    fall(w, one, two);
    assert(!w.ended && !w.rounds.won.length && w.rounds.number == 1 && w.rounds.begins == ends + Ticks(1020));
    run(w, 120);
    assert(!w.ended && isPause(w) && !w.unit(one).alive && !w.unit(two).alive && !w.rounds.won.length);
    step(w, null);
    assert(isBroughtBack(w) && w.unit(one).alive && w.unit(two).alive && !w.unit(one).offered.length && w.unit(one).talents.length == dealt);
}

/// As many rounds as these are won, and the limit of 90,000 steps is 10 away.
private World late(ubyte[] won, bool pause)
{
    auto w = arena;
    if (won.length > 2)
        w.spawn(ClassId(3), 80, 2, Body(Vec3(3, -3, 0), 0));
    await(w);
    step(w, null);
    if (pause)
        won.length == 3 ? fall(w, two, third) : fall(w, two);
    w.rounds.won = won;
    w.now = Tick(89_990);
    w.rounds.begins = Tick(pause ? 90_920 : 89_000);                    // 90,920 - 900 = 90,020: the pause lasts so long
    return w;
}

unittest // When the 90,000 steps are over whoever has won most rounds wins, in the pause as in a round. With as many it is a draw, also between two of three sides.
{
    foreach (pause; [false, true])
        foreach (i, won; cast(ubyte[][]) [[], [0, 0], [1, 0], [0, 1], [1, 1], [0, 0, 1], [1, 0, 1], [1, 1, 1]])
        {
            auto w = late(won.dup, pause);
            run(w, 9);
            assert(!w.ended && isPause(w) == pause && w.rounds.won == won);
            step(w, null);
            assert(w.ended && w.now == Tick(90_000) && w.rounds.won == won);
            assert(outcome(w) == [-1, -1, 0, 1, -1, 2, -1, -1][i], text(pause, " ", won, " ", outcome(w)));
        }
}

unittest // A blow in the very last step still counts: 0 to 0 becomes 1 to 0, and 0 to 1 becomes a draw.
{
    foreach (behind; [false, true])
    {
        auto w = late(behind ? [0, 1] : [0, 0], false);
        run(w, 9);
        fall(w, two);
        assert(w.ended && w.rounds.won == [1, behind ? 1 : 0] && outcome(w) == (behind ? -1 : 0));
    }
}

unittest // Somebody leaves for good in the pause. It runs to its end, and then whoever is alone wins one round after the other, a step apart.
{
    foreach (loser; [false, true])
    {
        auto w = fighting;
        const ends = w.now + Ticks(1);
        fall(w, two);
        run(w, 50);
        w.leave(loser ? two : one);
        run(w, 70);
        assert(!w.ended && isPause(w) && w.rounds.won == [1]);
        step(w, null);
        assert(w.now == ends + Ticks(121));
        if (loser)
        {
            assert(w.ended && w.rounds.won == [2] && outcome(w) == 0);
            continue;
        }
        assert(!w.ended && w.rounds.won == [1, 1] && w.unit(two).alive);
        step(w, null);
        assert(w.ended && w.rounds.won == [1, 2] && outcome(w) == 1);
    }
}

unittest // None takes the card back, but no ordinary plan and nothing that is in force. In a round and in the pause there is nothing to take back.
{
    auto w = arena;
    step(w, null);
    const cards = w.unit(one).offered.dup, none = order(one, ChooseTalent(TalentId.init));
    step(w, [none]);
    assert(!w.unit(one).planned.length);
    step(w, [order(one, ChooseTalent(TalentId(24))), order(one, ChooseTalent(cards[0]))]);
    assert(w.unit(one).planned == [TalentId(24), cards[0]]);
    step(w, [none]);
    assert(w.unit(one).planned == [TalentId(24)] && w.unit(one).offered == cards);
    step(w, [order(one, ChooseTalent(cards[1])), none, order(one, ChooseTalent(cards[2]))]);
    assert(w.unit(one).planned == [TalentId(24), cards[2]]);
    await(w);
    step(w, null);
    assert(w.unit(one).talents.canFind(cards[2]) && w.unit(one).talents.canFind(TalentId(24)));
    const kept = w.unit(one).talents.dup;
    // 26 opens after 20 s, so it is still a plan
    w.unit(one).planned = [TalentId(26)];
    step(w, [none]);
    assert(w.unit(one).talents == kept && w.unit(one).planned == [TalentId(26)]);
    fall(w, two);
    step(w, [none]);
    assert(w.unit(one).talents == kept && w.unit(one).planned == [TalentId(26)]);
    comeBack(w);
    const next = w.unit(one).offered[0];
    step(w, [order(one, ChooseTalent(next)), none]);
    await(w);
    step(w, null);
    assert(w.unit(one).talents == kept);                                // what was there before the break
}
