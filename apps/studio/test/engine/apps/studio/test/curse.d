/// The curse user on the real rows: marks that each keeps alone, what uses them up, and the four places on the ground. Worked out by hand.
module engine.apps.studio.test.curse;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.powers : gain;
import engine.game.step : Command, step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum blader = ClassId(8), hexer = ClassId(9), melee = ClassId(3), caster = ClassId(4), machine = ClassId(5), wirer = ClassId(7);
private enum one = UnitId(1), two = UnitId(2);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), chain = SpellId(132), guard = SpellId(133), answer = SpellId(134),
    sigil = SpellId(135), chains = SpellId(136), blade = SpellId(137), bladeHit = SpellId(138), hex = SpellId(139), detonate = SpellId(140), circle = SpellId(141),
    silence = SpellId(142), wreath = SpellId(143), burn = SpellId(144), domain = SpellId(145), price = SpellId(146);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private ubyte marks(World w, UnitId whose = one, UnitId on = two) => marksOn(w, whose, w.unit(on));
private int malice(World w, UnitId who = one) => w.unit(who).powers[Power.spite].whole;
private CastFailure why(World w, SpellId spell, UnitId who = one, UnitId whom = two) => whyNot(w, w.unit(who), spell, whom, false);

/// In the open, so many yards apart, looking at each other.
private World pair(ClassId first, ClassId other, float gap, ulong seed = 3)
{
    auto w = duel(first, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

/// As many marks as wanted, without dice.
private void brand(World w, int n, UnitId whose = one, UnitId on = two)
{
    const before = marks(w, whose, on);
    for (int i; marks(w, whose, on) < before + n && i < 60; i++)
        trigger(w, w.unit(whose), mark, on);
}

unittest // Five at most, each caster has their own, and nothing goes off without one.
{
    auto w = pair(hexer, hexer, 10);
    assert(why(w, detonate) == CastFailure.needsMarks);
    brand(w, 3);
    assert(marks(w) == 3 && marks(w, two, two) == 0);
    foreach (i; 0 .. 20)
        trigger(w, w.unit(one), mark, two);
    assert(marks(w) == 5);
    // Another caster's do not touch them, on the same victim.
    trigger(w, w.unit(two), mark, one);
    assert(marks(w) == 5 && w.unit(two).auras.count!(a => a.spell == mark) == 1);
    assert(why(w, detonate) == CastFailure.none);
}

unittest // A mark hurts for 70 every three seconds, and three of them for 210.
{
    auto w = pair(hexer, melee, 10);
    brand(w, 3);
    const hits = play(w, 181).filter!(h => h.spell == mark).array;
    assert(hits.length == 1 && abs(hits[0].amount - 210) <= 1, text(hits));
}

unittest // Hex leaves one. Detonate deals 500 to 600 + 700 for each + 0.3 x 2984, and gives 15 Malice for each.
{
    auto w = pair(hexer, melee, 10);
    play(w, 1, use(one, hex.value));
    assert(marks(w) == 1);
    brand(w, 3);
    w.unit(one).globalCooldownEnds = w.now;
    const hits = play(w, 1, use(one, detonate.value)).filter!(h => h.spell == detonate).array;
    assert(hits.length == 1 && hits[0].outcome != Outcome.miss);
    const least = 500 + 4 * 700 + 895, most = 600 + 4 * 700 + 896;
    const share = hits[0].outcome == Outcome.critical ? 1.5 : 1;
    // Resilience of the other takes a little of it.
    assert(hits[0].amount <= most * share && hits[0].amount >= least * share * 0.7, text(hits[0]));
    assert(marks(w) == 0 && malice(w) == 60);
}

unittest // The circle uses up one mark of three, and the two that are left go on hurting by two thirds. It goes with its owner's first step outside.
{
    auto w = pair(hexer, melee, 10);
    brand(w, 3);
    play(w, 2, use(one, circle.value));
    assert(marks(w) == 2 && malice(w) == 15 && has(w, one, circle) && w.zones.length == 1);
    const hits = play(w, 179).filter!(h => h.spell == mark).array;
    assert(hits.length == 1 && abs(hits[0].amount - 140) <= 1, text(hits));
    w.unit(one).body_.position.x -= 3.9f;
    play(w, 1);
    assert(has(w, one, circle));
    w.unit(one).body_.position.x -= 0.2f;
    play(w, 1);
    assert(!has(w, one, circle) && !w.zones.length);
}

unittest // Execute needs a mark, and melee reach.
{
    auto w = pair(blader, caster, 3);
    assert(why(w, execute) == CastFailure.needsMarks);
    brand(w, 5);
    const hits = play(w, 1, use(one, execute.value)).filter!(h => h.spell == execute).array;
    assert(hits.length == 1 && (hits[0].amount == 0 || malice(w) == 75 && !marks(w)), text(hits));
}

unittest // Cursed Blade: a Cut also counts the marks, and leaves them. It costs 100 Malice.
{
    auto w = pair(blader, caster, 3);
    gain(w, w.unit(one), Power.spite, 99);
    assert(why(w, blade) == CastFailure.notEnoughPower);
    gain(w, w.unit(one), Power.spite, 1);
    brand(w, 3);
    play(w, 1, use(one, blade.value));
    assert(malice(w) == 0 && has(w, one, blade));
    const hits = play(w, 1, use(one, cut.value));
    assert(hits.any!(h => h.spell == cut && h.amount > 0) && marks(w) == 4);
    const extra = hits.filter!(h => h.spell == bladeHit).array;
    // Three or four marks at 250 and a tenth more, whichever of the two comes first.
    assert(extra.length == 1 && extra[0].amount > 3 * 250 * 0.7 && extra[0].amount <= 4 * 250 * 1.1 * 1.5, text(extra));
}

unittest // The guard answers a direct hit with a mark. Two guards do not answer each other, and a tick is not answered.
{
    auto w = pair(blader, blader, 3);
    play(w, 1, use(one, guard.value), use(two, guard.value));
    const hits = play(w, 1, use(one, cut.value), order(one, StopAttack()));
    assert(hits.count!(h => h.spell == answer) == 1, text(hits));
    assert(marks(w, two, one) == 1, text(marks(w, two, one), hits));
    w = pair(blader, hexer, 3);
    brand(w, 1, two, one);
    play(w, 100);
    play(w, 1, use(one, guard.value));
    const ticks = play(w, 100);
    assert(ticks.any!(h => h.spell == mark) && !ticks.any!(h => h.spell == answer));
}

unittest // The chain brings the enemy to arm's length.
{
    auto w = pair(blader, caster, 20);
    play(w, 1, use(one, chain.value));
    play(w, 60);
    const gap = length(w.unit(one).body_.position - w.unit(two).body_.position);
    assert(gap < 3 && marks(w) == 1, text(gap));
}

unittest // The seal: two seconds to walk out. Whoever stays is pulled to its middle, marked twice in all, and slowed.
{
    foreach (stays; [true, false])
    {
        auto w = pair(hexer, melee, 10);
        play(w, 1, use(one, sigil.value));
        assert(w.zones.length == 1 && marks(w) == 1);
        const middle = w.zones[0].at;
        w.unit(two).body_.position = middle + Vec3(0, stays ? 5.5f : 6.5f, 0);
        play(w, 118);
        assert(w.zones.length == 1 && !has(w, two, chains));
        play(w, 40);
        assert(!w.zones.length && has(w, two, chains) == stays && marks(w) == 1 + stays);
        assert((length(w.unit(two).body_.position - middle) < 0.5f) == stays, text(w.unit(two).body_.position, middle));
    }
}

unittest // The ring burns once for each step over its edge, in and out, and only the enemy.
{
    auto w = pair(hexer, melee, 10);
    play(w, 1, use(one, wreath.value));
    int burns(int steps) => cast(int) play(w, steps).count!(h => h.spell == burn);
    assert(burns(30) == 0);
    const middle = w.zones[0].at;
    w.unit(two).body_.position = middle + Vec3(0, -7.2f, 0);
    assert(burns(1) == 1 && burns(20) == 0);
    w.unit(two).body_.position = middle + Vec3(0, -6.8f, 0);
    assert(burns(1) == 1);
    w.unit(one).body_.position = middle + Vec3(1, 0, 0);
    assert(burns(20) == 0);
}

unittest // Silence stops a spell that can be silenced and nothing else. A cast under way ends.
{
    auto w = pair(hexer, caster, 10);
    play(w, 20, use(two, 59));
    assert(w.unit(two).isCasting);
    play(w, 1, use(one, silence.value));
    assert(!w.unit(two).isCasting && has(w, two, silence));
    assert(why(w, SpellId(59), two, one) == CastFailure.lockedOut, text(why(w, SpellId(59), two, one)));
    play(w, 181);
    assert(why(w, SpellId(59), two, one) == CastFailure.none);

    w = pair(hexer, melee, 3);
    play(w, 1, use(one, silence.value));
    assert(has(w, two, silence) && why(w, SpellId(53), two, one) == CastFailure.none, text(has(w, two, silence), why(w, SpellId(53), two, one)));
}

unittest // The domain: nobody aims in or out, and each ability costs an enemy inside a mark. Its owner pays nothing.
{
    auto w = pair(hexer, melee, 3);
    gain(w, w.unit(one), Power.spite, 100);
    play(w, 1, use(one, domain.value));
    play(w, 91);
    assert(w.zones.length == 1 && malice(w) == 0 && marks(w) == 0);
    play(w, 1, use(two, 53), order(two, StopAttack()));
    assert(marks(w) == 1);
    play(w, 1, use(one, hex.value));
    assert(marks(w, one, one) == 0);
    w.unit(one).globalCooldownEnds = w.now;
    w.unit(two).body_.position = w.zones[0].at + Vec3(12.5f, 0, 0);
    assert(why(w, hex) == CastFailure.notInSight);
}

unittest // A mark that is added does not put off when the others hurt: one tick in three seconds, whatever is added.
{
    auto w = pair(hexer, melee, 10);
    brand(w, 1);
    int ticks;
    foreach (i; 0 .. 4)
    {
        ticks += play(w, 60).count!(h => h.spell == mark);
        brand(w, 1);
    }
    assert(ticks == 1, text(ticks));
}

unittest // Silence lasts 3 s, then 1.5, then 0.75, and the fourth does nothing: 180, 90 and 45 steps.
{
    import engine.game.launch : trigger;
    auto w = pair(hexer, melee, 10);
    foreach (steps; [180, 90, 45])
    {
        foreach (_; 0 .. 30)
            if (!has(w, two, silence))
                trigger(w, w.unit(one), silence, two);
        play(w, steps - 1);
        assert(has(w, two, silence), text(steps));
        play(w, 2);
        assert(!has(w, two, silence), text(steps));
    }
    foreach (_; 0 .. 30)
        trigger(w, w.unit(one), silence, two);
    assert(!has(w, two, silence));
}

unittest // A Circle that misses leaves the mark and pays nothing, and a Seal that misses does not pull.
{
    int circles, seals;
    foreach (seed; 1 .. 160)
    {
        auto w = pair(hexer, melee, 10, seed);
        brand(w, 2);
        const hits = play(w, 1, use(one, circle.value));
        const missed = !hits.any!(h => h.spell == circle && h.amount > 0);
        circles += missed;
        assert(marks(w) == (missed ? 2 : 1) && malice(w) == (missed ? 0 : 15), text(seed));

        w = pair(hexer, melee, 10, seed);
        play(w, 1, use(one, sigil.value));
        const middle = w.zones[0].at;
        w.unit(two).body_.position = middle + Vec3(4, 0, 0);
        play(w, 160);
        const pulled = length(w.unit(two).body_.position - middle) < 0.5f;
        seals += !pulled;
        assert(pulled == has(w, two, chains), text(seed));
    }
    assert(circles && seals);
}

unittest // The computers use all of it, and every fight ends.
{
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.practice : drill;
    import engine.assets.content : Content;

    bool[SpellId] used;
    foreach (own; [blader, hexer])
    foreach (other; [melee, caster, machine, wirer])
    foreach (seed; 0 .. 5)
    {
        auto w = duel(own, seed + 1, other);
        w.unit(one).body_.position.x = -10;
        w.unit(two).body_.position.x = 10;
        auto left = drill(w, seed * 2 + 1, one), right = drill(w, seed * 2 + 2);
        int steps;
        while (w.unit(one).alive && w.unit(two).alive)
        {
            step(w, left.think(w, one, two).dup ~ right.think(w, two, one).dup);
            foreach (ref event; w.events)
            {
                import std.sumtype : match;
                event.match!((const CastLaunched go) { if (go.caster == one) used[go.spell] = true; }, (const _) {});
            }
            assert(++steps < 60 * 120, text(own, " ", other, " ", seed));
        }
    }
    foreach (ref move; Content.named("../..", "free").load!LookTables.practiceMoves)
        if (move.spell != domain)       // takes seven marks, and then a second and a half in peace
            assert(move.practice != 6 && move.practice != 7 || move.spell in used, text(move.spell));
}
