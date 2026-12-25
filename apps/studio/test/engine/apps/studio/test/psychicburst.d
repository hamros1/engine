/// The psychic caster's setups, the great blow and its talents on the real rows. Worked out by hand: a Force of 7 adds 8%.
module engine.apps.studio.test.psychicburst;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.psychic : has, pair;
import engine.apps.studio.test.talents : with_;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.space : limitsOf;
import engine.game.step : StopCasting, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum mind = ClassId(10), melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum debris = SpellId(147), grip = SpellId(151), waveHit = SpellId(153), catch_ = SpellId(169), pin = SpellId(61), collapse = SpellId(155),
    caught = SpellId(170), meteor = SpellId(250), fall = SpellId(251), gravity = SpellId(252), weighed = SpellId(253), press = SpellId(254), swap = SpellId(255),
    breaking = SpellId(256), outburst = SpellId(257), shell = SpellId(259), answer = SpellId(260), moon = SpellId(261), moonFall = SpellId(262),
    moonBlast = SpellId(263), field = SpellId(264), orbit = SpellId(265), blink = SpellId(266), float_ = SpellId(267);

private int pieces(World w) => w.unit(one).powers[Power.rubble].whole;

private Ticks wait(World w, SpellId spell) => cooldownEnds(w, w.unit(one), w.rules.spell(spell)) - w.now;

unittest // Meteor: 15,000 for each of five pieces and 8% with a Force of 7, 81,000 in all. Twice that on whoever hangs in a Grip. It takes every piece, at the press's end.
{
    foreach (open; [false, true])
    {
        auto w = pair;
        if (open)
            play(w, 40, use(one, grip.value));
        w.unit(one).globalCooldownEnds = w.now;
        assert(pieces(w) == 5);
        const early = play(w, 62, use(one, meteor.value));
        assert(!early.length && !pieces(w) && w.zones.length == 1);
        const hits = play(w, 45);
        assert(hits.length == 1 && hits[0].spell == fall && hits[0].amount == (open ? 162_000 : 81_000), text(hits));
    }
}

unittest // The pieces are counted at the launch: with three it is 48,600. Whoever leaves the six yards in time is not hit.
{
    foreach (leaves; [false, true])
    {
        auto w = pair;
        w.unit(one).powers[Power.rubble].parts = 3 * powerUnit;
        play(w, 60, use(one, meteor.value));
        if (leaves)
            w.unit(two).body_.position.x += 7;
        const hits = play(w, 45);
        assert(leaves ? !hits.length : hits.length == 1 && hits[0].amount == 48_600, text(hits));
    }
}

unittest // The setup fits: Grip, then Meteor at once, and it lands before the enemy wakes.
{
    auto w = pair;
    play(w, 35, use(one, grip.value));
    assert(has(w, two, grip));
    Damaged[] hits;
    int steps = 35;
    while (whyNot(w, w.unit(one), meteor, two, false) != CastFailure.none)
    {
        play(w, 1);
        ++steps;
    }
    hits = play(w, 105, use(one, meteor.value));
    assert(hits.length == 1 && hits[0].outcome == Outcome.critical && steps < 70, text(steps, hits));
}

unittest // A Grip whose target gets away in its cast is spent, and its button is no Throw.
{
    auto w = pair;
    play(w, 10, use(one, grip.value));
    w.unit(two).body_.position.x += 30;
    play(w, 40);
    assert(!has(w, two, grip) && wait(w, grip) > Ticks(1100) && current(w, w.unit(one), grip) == grip);
}

unittest // Gravity: 40% slower, no dash and no step behind anybody for five seconds. One blow of 5% of 390,000, so 19,500, ends it with the slow: not
// a Debris of 17,680, but a burst of 62,400.
{
    foreach (blow; [debris, outburst])
    {
        auto w = pair;
        const before = limitsOf(w, w.unit(two)).forward;
        play(w, 40, use(one, gravity.value));
        assert(has(w, two, weighed) && w.zones.length == 1);
        assert(whyNot(w, w.unit(two), SpellId(70), two, false, false, MoveInput(0, Flags!Button(Button.left), 0)) != CastFailure.none);
        assert(abs(limitsOf(w, w.unit(two)).forward / before - 0.6f) < 0.001f, text(limitsOf(w, w.unit(two)).forward));
        w.unit(one).health = 390_000;
        trigger(w, w.unit(two), blow, one);
        play(w, 30);
        const lost = 390_000 - w.unit(one).health;
        assert(blow == debris ? lost < 19_500 && w.zones.length && has(w, two, weighed) : lost > 19_500 && !w.zones.length && !has(w, two, weighed), text(blow, " ", lost, " ", w.zones.length));
    }
}

unittest // From 50 Pressure on Gravity presses them flat first: two seconds, 6% longer on a Control of 3, and it costs the 50.
{
    auto w = pair;
    assert(current(w, w.unit(one), gravity) == gravity);
    gain(w, w.unit(one), Power.pressure, 60);
    assert(current(w, w.unit(one), gravity) == press);
    play(w, 2, use(one, gravity.value));
    assert(w.unit(one).powers[Power.pressure].whole == 10 && has(w, two, press));
    assert(whyNot(w, w.unit(two), SpellId(53), one, false) == CastFailure.stunned);
    play(w, 130);
    assert(!has(w, two, press) && has(w, two, weighed));
}

unittest // Swap: after half a second the two have changed places. Pressed again in the clap nothing happens, and it is ready after 5 s instead of 25.
{
    foreach (feint; [false, true])
    {
        auto w = pair;
        const mine = w.unit(one).body_.position, theirs = w.unit(two).body_.position;
        play(w, 15, use(one, swap.value));
        assert(w.unit(one).isCasting);
        if (feint)
        {
            play(w, 1, use(one, swap.value));                                       // no more than a hammered key
            assert(!w.unit(one).cast_.feint);
            UseSpell second = {spell: swap, target: two, again: true};
            play(w, 1, order(one, second));
        }
        play(w, 20);
        const goal = feint ? mine : theirs;
        assert(length(w.unit(one).body_.position - goal) < 0.2f && length(w.unit(two).body_.position - (feint ? theirs : mine)) < 0.2f, text(feint, w.unit(one).body_.position));
        assert(wait(w, swap) > Ticks(feint ? 270 : 1470) && wait(w, swap) <= Ticks(feint ? 300 : 1500), text(feint, wait(w, swap)));
    }
}

unittest // Stopping the clap by another key is a feint as well, and ends no other ability's global cooldown: during that of a Debris there is no clap.
{
    auto w = pair;
    play(w, 1, use(one, debris.value));
    assert(whyNot(w, w.unit(one), swap, two, false) == CastFailure.globalCooldown);
    play(w, 80);
    play(w, 10, use(one, swap.value));
    assert(w.unit(one).isCasting);
    play(w, 1, order(one, StopCasting(0)));
    assert(!w.unit(one).isCasting && wait(w, swap) > Ticks(295) && wait(w, swap) <= Ticks(300), text(wait(w, swap)));
}

unittest // Gravity's weight also forbids the step out of Bone Forest behind somebody.
{
    enum forest = SpellId(236), bones = SpellId(238);
    foreach (heavy; [false, true])
    {
        auto w = pair(melee, 5);
        play(w, 60, order(two, UseSpell(forest, one)));
        assert(w.rules.spell(bones).formOf == forest && current(w, w.unit(two), forest) == bones);
        if (heavy)
            trigger(w, w.unit(one), weighed, two);
        assert(whyNot(w, w.unit(two), bones, one, false) == (heavy ? CastFailure.cannotMove : CastFailure.none));
    }
}

unittest // Whoever floats is not hit by Open Core, whose line lies still on the ground.
{
    foreach (floats; [false, true])
    {
        auto w = with_(mind, float_, caster);
        w.unit(two).powers[Power.strain].parts = 100 * powerUnit;
        play(w, 1, use(two, 72));
        if (floats)
            play(w, 1, order(one, UseSpell(float_, one)));
        const hits = play(w, 195);
        assert(!w.unit(two).isCasting && hits.any!(h => h.target == one && h.spell == SpellId(72)) == !floats, text(floats, hits));
    }
}

unittest // Floating over the edge of a Wreath costs nothing, and neither does landing inside. Walking out burns.
{
    enum wreath = 143, burn = SpellId(144);
    auto w = with_(mind, float_, ClassId(9));
    play(w, 1, use(two, wreath));
    const middle = w.zones[0].at;
    play(w, 1, order(one, UseSpell(float_, one)));
    foreach (away; [9, 0])
    {
        w.unit(one).body_.position = middle + Vec3(0, away, 0);
        assert(!play(w, 5).any!(h => h.spell == burn));
    }
    assert(!play(w, 250).any!(h => h.spell == burn) && !has(w, one, float_) && w.zones.length == 1);
    w.unit(one).body_.position = middle + Vec3(0, 9, 0);
    assert(play(w, 5).count!(h => h.spell == burn) == 1);
}

unittest // The burn of a Wreath's edge, 7.9% of 420,000, is more than the 5% that end Gravity: the place goes in the middle of the look at all edges.
{
    enum wreath = 143, burn = SpellId(144);
    auto w = with_(mind, float_, ClassId(9));
    play(w, 1, use(two, wreath));
    const middle = w.zones[0].at;
    w.unit(one).powers[Power.pressure].parts = 100 * powerUnit;
    play(w, 5, use(one, gravity.value));
    assert(w.zones.length == 2, text(w.zones));
    w.unit(one).body_.position = middle + Vec3(0, 9, 0);
    assert(play(w, 2).count!(h => h.spell == burn) == 1 && w.zones.length == 1 && w.zones[0].owner == two);
}

unittest // A second thought that comes when the clap is over, or never began, is no new Swap.
{
    auto w = pair;
    UseSpell second = {spell: swap, target: two, again: true};
    play(w, 2, order(one, second));
    assert(!w.unit(one).isCasting && wait(w, swap) <= Ticks(0));
    play(w, 2, use(one, swap.value));
    assert(w.unit(one).isCasting);
}

unittest // A caught Swap moves nobody.
{
    auto w = pair(mind);
    const mine = w.unit(one).body_.position;
    play(w, 15, use(one, swap.value));
    play(w, 30, use(two, catch_.value));
    assert(length(w.unit(one).body_.position - mine) < 0.2f);
}

unittest // A Catch gives two pieces.
{
    auto w = pair;
    w.unit(one).powers[Power.rubble].parts = 0;
    trigger(w, w.unit(one), caught, one);
    assert(pieces(w) == 2);
}

unittest // Orbit: each piece stops one ability from further than eight yards. From close by it does not help, and without a piece neither.
{
    foreach (gap; [12f, 5f])
        foreach (stones; [5, 0])
        {
            auto w = with_(mind, orbit, mind);
            w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
            w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
            play(w, 1, use(one, orbit.value));
            w.unit(one).powers[Power.rubble].parts = stones * powerUnit;
            const full = w.unit(one).health;
            play(w, 40, use(two, debris.value));
            const stopped = gap == 12 && stones == 5;
            assert((w.unit(one).health == full) == stopped, text(gap, " ", stones, " ", w.unit(one).health));
            assert(pieces(w) == (stopped ? 4 : stones), text(gap, " ", stones, " ", pieces(w)));
        }
}

unittest // Field: what would take less than 8% of 390,000, so 31,200, does nothing. A greater blow gets through whole and breaks it.
{
    auto w = with_(mind, field, melee);
    play(w, 1, order(one, UseSpell(field, one)));
    trigger(w, w.unit(two), waveHit, one);
    assert(w.unit(one).health == 390_000 && has(w, one, field));
    w.unit(two).powers[Power.rubble].parts = 5 * powerUnit;
    trigger(w, w.unit(two), fall, one);
    assert(w.unit(one).health < 390_000 - 31_200 && !has(w, one, field), text(w.unit(one).health));
}

unittest // Blink: 12 yards at once the way one runs, here to the left.
{
    auto w = with_(mind, blink, melee);
    w.unit(one).body_.position = Vec3(-8, -3, 0);
    play(w, 6, order(one, UseSpell(blink, one, 1, 0, MoveInput(0, Flags!Button(Button.left), 0))));
    assert(abs(w.unit(one).body_.position.y - 9) < 0.2f, text(w.unit(one).body_.position));
}

unittest // Float: for four seconds Gravity does not hold whoever hangs above it, and Meteor passes below.
{
    auto w = with_(mind, float_, mind);
    play(w, 1, order(one, UseSpell(float_, one)));
    play(w, 40, use(two, gravity.value));
    assert(!has(w, one, weighed));
    play(w, 240);
    w.unit(two).globalCooldownEnds = w.now;
    const health = w.unit(one).health;
    w.unit(one).cooldowns = null;
    play(w, 1, order(one, UseSpell(float_, one)));
    play(w, 110, use(two, meteor.value));
    assert(w.unit(one).health == health, text(w.unit(one).health));
}

unittest // Breaking Point: filled by abilities it bursts for 60,000 and throws them 12 yards. Filled by wounds it is a shell that answers with 8,000.
{
    auto w = with_(mind, breaking, melee);
    gain(w, w.unit(one), Power.pressure, 100);
    assert(current(w, w.unit(one), collapse) == outburst);
    const from = w.unit(two).body_.position;
    const hits = play(w, 40, order(one, UseSpell(collapse, one)));
    assert(hits.length == 1 && hits[0].amount == 64_800 && length(w.unit(two).body_.position - from) > 11, text(hits));

    w = with_(mind, breaking, melee);
    // 129,600 of 390,000 lost is a third of a bar, and gives 33 of 100
    w.unit(two).powers[Power.rubble].parts = 0;
    trigger(w, w.unit(two), outburst, one);
    trigger(w, w.unit(two), outburst, one);
    const fed = w.unit(one).powers[Power.pressure].whole, lost = 390_000 - w.unit(one).health;
    assert(abs(fed - lost * 100.0 / 390_000) < 1.01, text(fed, " ", lost));
    gain(w, w.unit(one), Power.pressure, 100);
    w.unit(one).powers[Power.pressure].wounds = 60 * powerUnit;
    w.unit(one).powers[Power.pressure].deeds = 40 * powerUnit;
    play(w, 1);
    assert(current(w, w.unit(one), collapse) == shell, text(w.unit(one).powers[Power.pressure], w.unit(one).auras.map!(a => a.spell), w.unit(one).health));
    play(w, 40);
    play(w, 1, order(one, UseSpell(collapse, one)));
    const theirs = w.unit(two).health, mine = w.unit(one).health;
    trigger(w, w.unit(two), waveHit, one);
    assert(w.unit(one).health == mine && theirs - w.unit(two).health == 8640, text(theirs - w.unit(two).health));
}

unittest // Moon: Collapse takes all pieces, and bursts for 59,500 and 8,000 for each: 107,460 with five and the 8%.
{
    auto w = with_(mind, moon, melee);
    gain(w, w.unit(one), Power.pressure, 100);
    play(w, 1, use(one, collapse.value));
    assert(!pieces(w) && w.zones.length == 2);
    const hits = play(w, 130).filter!(h => h.spell == moonBlast).array;
    assert(hits.length == 1 && hits[0].amount == 107_460, text(hits));
}
