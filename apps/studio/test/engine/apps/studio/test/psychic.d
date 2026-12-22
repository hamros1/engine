/// The psychic on the real rows: rubble, a hold that grows, a lift, throws into walls and two places that move whoever is in them. Worked out by hand.
module engine.apps.studio.test.psychic;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.channel : heldBy;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step : Command, step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum mind = ClassId(10), melee = ClassId(3), caster = ClassId(4), machine = ClassId(5), blader = ClassId(8);
private enum one = UnitId(1), two = UnitId(2);
private enum debris = SpellId(147), crush = SpellId(148), throw_ = SpellId(149), wall = SpellId(150), grip = SpellId(151), wave = SpellId(152),
    waveHit = SpellId(153), barrier = SpellId(154), collapse = SpellId(155), pull = SpellId(156), blast = SpellId(157);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private World pair(ClassId other = melee, float gap = 10, ulong seed = 3)
{
    auto w = duel(mind, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

unittest // Crush: 7,400, then 3,400 more with each second, all of it 8% more with a Force of 7: 7,992, 11,664, 15,336, 19,008. It adds 15 Pressure once.
{
    auto w = pair;
    const hits = play(w, 245, use(one, crush.value));
    assert(hits.length == 4, text(hits.length));
    foreach (i, ref hit; hits)
        assert(abs(hit.amount - (7992 + 3672 * cast(int) i)) <= 1, text(i, " ", hit.amount));
    assert(!heldBy(w, one).spell && w.unit(one).powers[Power.pressure].whole == 15);
}

unittest // Grip: nothing for four seconds, and any damage frees.
{
    auto w = pair;
    play(w, 1, use(one, grip.value));
    assert(has(w, two, grip) && whyNot(w, w.unit(two), SpellId(53), one, false) == CastFailure.stunned);
    play(w, 230);
    assert(has(w, two, grip));
    play(w, 26);            // 6% longer on somebody with a Control of 3
    assert(!has(w, two, grip));

    w = pair;
    play(w, 20, use(one, grip.value));
    trigger(w, w.unit(one), waveHit, two);
    assert(!has(w, two, grip));
}

unittest // Throw works on a lifted enemy: the lift ends, and he flies 15 yards.
{
    auto w = pair;
    play(w, 95, use(one, grip.value));
    assert(has(w, two, grip));
    const before = w.unit(two).body_.position;
    play(w, 1, use(one, throw_.value));
    assert(!has(w, two, grip));
    play(w, 60);
    assert(abs(w.unit(two).body_.position.x - before.x - 15) < 0.1f, text(w.unit(two).body_.position));
    assert(!has(w, two, wall));
}

unittest // A wall in the way: 1,500 more before armour, and a stun of a second and a half. The court ends at x = 22.
{
    auto w = pair;
    w.unit(one).body_.position.x = 5;
    w.unit(two).body_.position.x = 15;
    const hits = play(w, 40, use(one, throw_.value));
    assert(hits.count!(h => h.spell == wall) == 1 && has(w, two, wall) && w.unit(two).body_.position.x < 22);
}

unittest // The wave: after a second everybody within nine yards goes 12 yards from its middle, its owner too, and who has left stays.
{
    foreach (stays; [true, false])
    {
        auto w = pair(melee, 6);
        play(w, 1, use(one, wave.value));
        const middle = w.zones[0].at;
        w.unit(one).body_.position = middle + Vec3(-2, 0, 0);
        w.unit(two).body_.position = middle + Vec3(stays ? 6 : 9.5f, 0, 0);
        const hits = play(w, 100);
        assert(hits.count!(h => h.spell == waveHit) == stays);
        assert(abs(w.unit(one).body_.position.x - (middle.x - 14)) < 0.1f, text(w.unit(one).body_.position, middle));
        assert(abs(w.unit(two).body_.position.x - (middle.x + (stays ? 18 : 9.5f))) < 0.1f, text(w.unit(two).body_.position, middle));
    }
}

unittest // Whoever is held stays where they are, although the damage ends the hold.
{
    int hit;
    foreach (seed; 1 .. 5)
    {
        auto w = pair(melee, 6, seed);
        play(w, 1, use(one, wave.value));
        const middle = w.zones[0].at;
        w.unit(two).body_.position = middle + Vec3(6, 0, 0);
        play(w, 55);
        trigger(w, w.unit(one), grip, two);
        hit += has(w, two, grip) && play(w, 60).any!(h => h.spell == waveHit) && !has(w, two, grip);
        assert(!hit || length(w.unit(two).body_.position - middle) < 6.01f, text(seed, w.unit(two).body_.position));
    }
    assert(hit);
}

unittest // The barrier takes what comes from the front, and nothing from behind or what ticks already.
{
    foreach (front; [true, false])
    {
        auto w = pair(caster);
        play(w, 1, use(one, barrier.value));
        w.unit(one).body_.facing = front ? 0 : PI;
        trigger(w, w.unit(two), debris, one);
        play(w, 60);
        const full = w.unit(one).health == cast(int) w.unit(one).stat(Stat.maxHealth);
        assert(full == front, text(front, w.unit(one).health));
    }
    auto w = pair(caster);
    play(w, 1, use(two, 58));        // Infest
    play(w, 1, use(one, barrier.value));
    play(w, 185);
    assert(w.unit(one).health < cast(int) w.unit(one).stat(Stat.maxHealth) && has(w, one, barrier));
}

unittest // Collapse: a pull after a second, the burst after two, and time between them to run out of the inner five yards.
{
    foreach (runs; [false, true])
    {
        auto w = pair;
        assert(whyNot(w, w.unit(one), collapse, two, false) == CastFailure.notEnoughPower);
        gain(w, w.unit(one), Power.pressure, 100);
        play(w, 1, use(one, collapse.value));
        assert(w.zones.length == 2 && !w.unit(one).powers[Power.pressure].whole);
        const middle = w.zones[0].at;
        w.unit(two).body_.position = middle + Vec3(8, 0, 0);
        play(w, 90);
        assert(length(w.unit(two).body_.position - middle) < 0.5f && w.zones.length == 1);
        if (runs)
            w.unit(two).body_.position = middle + Vec3(5.5f, 0, 0);
        const hits = play(w, 40);
        assert(hits.count!(h => h.spell == blast) == !runs && !w.zones.length);
    }
}

unittest // The computer uses all of it, and every fight ends.
{
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.practice : drill;
    import engine.assets.content : Content;

    bool[SpellId] used;
    foreach (other; [melee, caster, machine, blader])
    foreach (seed; 0 .. 5)
    {
        auto w = duel(mind, seed + 1, other);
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
            assert(++steps < 60 * 120, text(other, " ", seed));
        }
    }
    foreach (ref move; Content.named("../..", "free").load!LookTables.practiceMoves)
        assert(move.practice != 8 || move.spell in used, text(move.spell));
}
