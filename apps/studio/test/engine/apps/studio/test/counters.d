/// A blow answered in time, a place to go back to, and a cast that a wall no longer stops. On the real rows, worked out by hand.
module engine.apps.studio.test.counters;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps, cooldownSteps;
import engine.core.math : length, Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.step : Move, step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.conv : text;

private enum caster = ClassId(4), machine = ClassId(5), mind = ClassId(10);
private enum one = UnitId(1), two = UnitId(2);
private enum beam = SpellId(59), launcher = SpellId(99), crush = SpellId(148), debris = SpellId(147), catch_ = SpellId(169), ghost = SpellId(171), sink = SpellId(172);

private World pair(ClassId first, ClassId other, float gap = 10, ulong seed = 3)
{
    auto w = duel(first, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

private bool up(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

unittest // Heat Sink lasts 60 steps. A Beam in time does nothing, gives 30 Heat and makes Launcher ready. Too early, it hits.
{
    foreach (early; [false, true])
    {
        auto w = pair(caster, machine);
        const winds = castSteps(w, one, beam);
        w.unit(two).cooldowns ~= Cooldown(launcher, Tick(9000));
        step(w, [use(one, beam.value)]);
        play(w, winds - (early ? 70 : 20));
        const before = w.unit(two).health;
        const hits = play(w, 1, use(two, sink.value));
        assert(!hits.length && up(w, two, sink));
        play(w, early ? 71 : 21);
        assert(!w.unit(one).isCasting && !up(w, two, sink));
        assert((w.unit(two).health < before) == early, text(early));
        const heat = w.unit(two).powers[Power.heat].whole;
        assert(early ? !heat : heat >= 28 && heat <= 30, text(heat));       // it falls by a twelfth a step
        assert((cooldownEnds(w.unit(two), w.rules.spell(launcher)) <= w.now) == !early);
    }
}

unittest // A Detonate that is countered keeps its marks. One that misses does not use the counter up.
{
    int misses;
    foreach (seed; 1 .. 200)
    {
        auto w = pair(ClassId(9), machine, 10, seed);
        foreach (_; 0 .. 12)
            trigger(w, w.unit(one), SpellId(129), two);
        const before = marksOn(w, one, w.unit(two));
        assert(before > 0);
        play(w, 1, use(two, sink.value));
        step(w, [use(one, 140)]);
        assert(w.unit(one).lastUsed == SpellId(140));
        assert(marksOn(w, one, w.unit(two)) == before && !w.unit(one).powers[Power.spite].whole);
        if (!up(w, two, sink))
            continue;
        ++misses;
    }
    assert(misses > 0 && misses < 40, text(misses));
}

unittest // The ghost calls back from 40 yards and not from 41.
{
    foreach (far; [39.9f, 41])
    {
        auto w = pair(mind, machine);
        step(w, [use(one, ghost.value)]);
        play(w, 31);
        w.unit(one).body_.position.x += far;
        assert(whyNot(w, w.unit(one), ghost, one, false) == (far < 40 ? CastFailure.none : CastFailure.outOfRange));
    }
}

unittest // The psychic catches a Beam and throws it back at whoever cast it. Crush is ready again.
{
    auto w = pair(caster, mind);
    const winds = castSteps(w, one, beam);
    w.unit(two).cooldowns ~= Cooldown(crush, Tick(9000));
    step(w, [use(one, beam.value)]);
    play(w, winds - 20);
    const mine = w.unit(one).health, theirs = w.unit(two).health;
    play(w, 30, use(two, catch_.value));
    assert(w.unit(two).health == theirs && w.unit(one).health < mine);
    assert(cooldownEnds(w.unit(two), w.rules.spell(crush)) <= w.now);
}

unittest // Two psychics catch: the Debris that comes back is not thrown a third time, although the other hand was up as well.
{
    auto w = pair(mind, mind);
    const winds = castSteps(w, one, debris);
    step(w, [use(one, debris.value)]);
    play(w, winds + 5);
    w.unit(one).globalCooldownEnds = w.unit(two).globalCooldownEnds = w.now;
    const mine = w.unit(one).health, theirs = w.unit(two).health;
    play(w, 45, use(one, catch_.value), use(two, catch_.value));
    assert(w.unit(two).health == theirs && w.unit(one).health < mine);
}

unittest // The ghost: go 15 yards away and come back with the same key. Only then the 25 seconds begin.
{
    auto w = pair(mind, machine);
    const from = w.unit(one).body_.position;
    step(w, [use(one, ghost.value)]);
    assert(w.zones.length == 1 && cooldownEnds(w.unit(one), w.rules.spell(ghost)) <= w.now + Ticks(30));    // half a second of rest
    w.unit(one).body_.position = from + Vec3(-10, 4, 0);
    play(w, 40);
    step(w, [use(one, ghost.value)]);
    play(w, 2);
    assert(length(w.unit(one).body_.position - from) < 0.1f && !w.zones.length, text(w.unit(one).body_.position));
    assert(cooldownEnds(w.unit(one), w.rules.spell(ghost)) > w.now + Ticks(1400));
    assert(whyNot(w, w.unit(one), ghost, one, false) == CastFailure.cooldown);
}

unittest // Left alone for ten seconds, the ghost is gone and the cooldown begins as well.
{
    auto w = pair(mind, machine);
    step(w, [use(one, ghost.value)]);
    play(w, 601);
    assert(!w.zones.length && cooldownEnds(w.unit(one), w.rules.spell(ghost)) > w.now + Ticks(1400));
}

unittest // A Beam that is half done reaches whoever then steps behind a pillar. Before that the pillar saves them.
{
    foreach (late; [false, true])
    {
        auto w = duel(caster, 3, machine);
        w.unit(one).body_.position = Vec3(2, 6, 0);
        w.unit(two).body_.position = Vec3(10, -2, 0);
        const winds = castSteps(w, one, beam), whole = w.unit(two).health;
        assert(whyNot(w, w.unit(one), beam, two, false) == CastFailure.none);
        step(w, [use(one, beam.value)]);
        play(w, late ? winds / 2 + 2 : winds / 2 - 10);
        w.unit(two).body_.position = Vec3(10, 6, 0);        // the pillar at (6, 6) stands between
        play(w, winds);
        assert((w.unit(two).health < whole) == late, text(late));
    }
}

unittest // Debris may be cast on the run, but a jump ends it.
{
    foreach (jumps; [false, true])
    {
        auto w = pair(mind, machine);
        step(w, [use(one, debris.value), order(one, Move(Vec3(0, 1, 0), 0))]);
        play(w, 10);
        assert(w.unit(one).isCasting);
        if (jumps)
            step(w, [order(one, Move(Vec3(0, 1, 0), 0, true))]);
        play(w, 5);
        assert(w.unit(one).isCasting, text(jumps));     // rubble does not mind, only Beam does
    }
}
