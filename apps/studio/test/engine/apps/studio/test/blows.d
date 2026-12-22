/// What the trial added to a blow, on the real rows: the leap, every third one, the lucky ones, and lines that strike later. Worked out by hand.
module engine.apps.studio.test.blows;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.powers : gain;
import engine.game.step : step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs;
import std.sumtype : match;

private enum weapon = ClassId(3), caster = ClassId(4), machine = ClassId(5), blader = ClassId(8), mind = ClassId(10);
private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), burst = SpellId(176), stack = SpellId(177), blur = SpellId(174), blurHit = SpellId(175),
    frenzy = SpellId(183), frenzyBlade = SpellId(184), engine_ = SpellId(185), weightless = SpellId(187), ruin = SpellId(188), debris = SpellId(147), strike = SpellId(94);

private World pair(ClassId first, float gap, ClassId other = caster, ulong seed = 1)
{
    auto w = duel(first, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

private float gapOf(World w) => length(w.unit(two).body_.position - w.unit(one).body_.position);
private const(Aura)[] on(World w, UnitId who, SpellId spell) => w.unit(who).auras.filter!(a => a.spell == spell).array;

unittest // From 8 yards Slash leaps and ends 3 away. From 8.1 it is too far. Within 3 yards nobody moves.
{
    auto w = pair(weapon, 8.1f);
    assert(whyNot(w, w.unit(one), slash, two, false) == CastFailure.outOfRange);
    w = pair(weapon, 8);
    assert(whyNot(w, w.unit(one), slash, two, false) == CastFailure.none);
    play(w, 20, use(one, slash.value));         // 5 yards at 40 a second are 7.5 steps
    assert(abs(gapOf(w) - 3) < 0.01f, text(gapOf(w)));
    w = pair(weapon, 2.5f);
    play(w, 20, use(one, slash.value));
    assert(abs(gapOf(w) - 2.5f) < 0.01f);
}

unittest // The third counted blow uses the count up and bursts: 600 x 0.86752855 = 520 to everybody within 6 yards.
{
    auto w = pair(weapon, 3);
    int blows, bursts;
    foreach (i; 0 .. 6)
    {
        w.unit(one).globalCooldownEnds = w.now;
        w.unit(one).cooldowns = null;
        const hits = play(w, 40, use(one, slash.value));
        blows += hits.count!(h => h.spell == slash) > 0;
        foreach (hit; hits.filter!(h => h.spell == burst))
        {
            ++bursts;
            assert(hit.amount == 520 || hit.outcome == Outcome.critical || !hit.outcome.landed, text(hit.amount));
        }
    }
    assert(blows >= 5 && bursts == blows / 3, text(blows, " ", bursts));
}

unittest // The third one from 7.5 yards sweeps from where the leap ends, so it reaches the enemy as well.
{
    int bursts, blows;
    foreach (seed; 1 .. 13)
    {
        auto w = pair(weapon, 7.5f, caster, seed);
        trigger(w, w.unit(one), stack, one);
        trigger(w, w.unit(one), stack, one);
        const hits = play(w, 1, use(one, slash.value));
        blows += hits.any!(h => h.spell == slash && h.outcome.landed);
        bursts += hits.any!(h => h.spell == burst);
    }
    assert(blows > 8 && bursts >= blows - 2, text(blows, " ", bursts));     // the sweep can miss by itself
}

unittest // Whoever is rooted has only the normal reach.
{
    auto w = pair(caster, 7, weapon);
    assert(whyNot(w, w.unit(two), slash, one, false) == CastFailure.none);
    trigger(w, w.unit(one), SpellId(56), two);
    assert(whyNot(w, w.unit(two), slash, one, false) == CastFailure.outOfRange);
}

unittest // Frenzy repeats a blow for 400 x 0.86752855 = 347, for eight seconds.
{
    auto w = pair(weapon, 3);
    trigger(w, w.unit(one), frenzy, one);
    int repeats;
    foreach (i; 0 .. 4)
    {
        w.unit(one).globalCooldownEnds = w.now;
        foreach (hit; play(w, 30, use(one, slash.value)).filter!(h => h.spell == frenzyBlade))
        {
            ++repeats;
            assert(hit.amount == 347 || hit.outcome == Outcome.critical || !hit.outcome.landed, text(hit.amount));
        }
    }
    assert(repeats >= 3, text(repeats));
    play(w, 480 - 120 + 1, order(one, StopAttack()));
    assert(!on(w, one, frenzy).length || on(w, one, frenzy)[0].ends > w.now);   // unless a lucky one began it anew
}

unittest // With the second engine a Strike heats nothing, and the machine runs 8.5 x 1.3 = 11.05 yards a second.
{
    foreach (lucky; [false, true])
    {
        auto w = pair(machine, 3, caster, 2);
        if (lucky)
            trigger(w, w.unit(one), engine_, one);
        play(w, 1, use(one, strike.value));
        const heat = w.unit(one).powers[Power.heat].whole;
        assert(lucky ? !heat : heat == 13, text(heat));         // 14 less a twelfth
        if (!lucky)
            continue;
        import engine.game.space : limitsOf;
        assert(abs(w.rules.movement.runSpeed * limitsOf(w, w.unit(one)).forward - 11.05f) < 0.01f);
    }
}

unittest // Weightless: two Debris without a wind-up, and the third takes its time again.
{
    auto w = pair(mind, 10, machine);
    trigger(w, w.unit(one), weightless, one);
    foreach (n; 0 .. 3)
    {
        w.unit(one).globalCooldownEnds = w.now;
        step(w, [use(one, debris.value)]);
        assert(w.unit(one).isCasting == (n == 2) && on(w, one, weightless).length == (n == 0), text(n));
    }
}

unittest // One that comes during a cast has not made it faster, so it keeps both uses.
{
    auto w = pair(mind, 10, machine);
    step(w, [use(one, debris.value)]);
    play(w, 20);
    trigger(w, w.unit(one), weightless, one);
    while (w.unit(one).isCasting)
        step(w, []);
    assert(on(w, one, weightless).length == 1 && on(w, one, weightless)[0].charges == 2);
}

unittest // Ruin: 400 + 0.075 x 4677 = 750 for the blades, who have no spell power, and two marks beside.
{
    auto w = pair(blader, 3, machine);
    trigger(w, w.unit(one), ruin, two);
    assert(marksOn(w, one, w.unit(two)) == 2);
    const hit = w.events.filter!(e => e.match!((const Damaged d) => d.spell == ruin, (const _) => false)).array;
    assert(hit.length == 1);
    hit[0].match!((const Damaged d) { assert(d.amount == 750 || d.outcome == Outcome.critical || !d.outcome.landed, text(d.amount)); }, (const _) {});
}

unittest // Blur: 300 at once, and after 90 steps 1,100 along each of three lines, x 0.86752855 = 954. Whoever has left them takes nothing.
{
    foreach (leaves; [false, true])
    {
        auto w = pair(machine, 10);
        auto hits = play(w, 2, use(one, blur.value));
        assert(w.zones.length == 3 && hits.count!(h => h.spell == blur) == 1);
        foreach (ref zone; w.zones)
            assert(zone.ends - zone.begins == Ticks(90));
        play(w, 60);
        if (leaves)
            w.unit(two).body_.position = w.unit(two).body_.position + Vec3(4, 2.5f, 0);  // the lines are 14 long and 2 wide, 60 degrees apart
        hits = play(w, 40);
        assert(!w.zones.length && hits.count!(h => h.spell == blurHit) == (leaves ? 0 : 3), text(leaves, " ", hits.length));
        foreach (hit; hits.filter!(h => h.spell == blurHit))
            assert(hit.amount == 954 || hit.outcome == Outcome.critical || !hit.outcome.landed, text(hit.amount));
    }
}
