/// The psychic on the real rows: rubble, a lift, throws into walls and two places that move whoever is in them. Worked out by hand.
module engine.apps.studio.test.psychic;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : baseOf;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step : Command, step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, max;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum mind = ClassId(10), melee = ClassId(3), caster = ClassId(4), machine = ClassId(5), blader = ClassId(8);
private enum one = UnitId(1), two = UnitId(2);
private enum debris = SpellId(147), throw_ = SpellId(149), wall = SpellId(150), grip = SpellId(151), wave = SpellId(152),
    waveHit = SpellId(153), barrier = SpellId(154), collapse = SpellId(155), pull = SpellId(156), blast = SpellId(157);

package bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

package World pair(ClassId other = melee, float gap = 10, ulong seed = 3)
{
    auto w = duel(mind, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

unittest // Five pieces from the start. A Debris takes one at once, without a cast, and 120 steps later it is back.
{
    auto w = pair;
    assert(w.unit(one).powers[Power.rubble].whole == 5);
    const hits = play(w, 40, use(one, debris.value));
    assert(hits.length == 1 && hits[0].amount == 18_360, text(hits));       // 17,000 and 8% with a Force of 7
    assert(w.unit(one).powers[Power.rubble].whole == 4 && w.unit(one).powers[Power.pressure].whole == 8);
    play(w, 75);
    assert(w.unit(one).powers[Power.rubble].whole == 4);
    play(w, 10);
    assert(w.unit(one).powers[Power.rubble].whole == 5);
}

unittest // Grip: two and a half seconds, 6% longer on somebody with a Control of 3, so 159 steps. Damage does not free.
{
    auto w = pair;
    play(w, 40, use(one, grip.value));
    assert(has(w, two, grip) && whyNot(w, w.unit(two), SpellId(53), one, false) == CastFailure.stunned);
    trigger(w, w.unit(one), waveHit, two);
    play(w, 110);
    assert(has(w, two, grip));
    play(w, 50);
    assert(!has(w, two, grip));
}

unittest // Throw takes Grip's button once that has landed: the enemy flies 15 yards and no wall is there.
{
    auto w = pair;
    assert(whyNot(w, w.unit(one), throw_, two, false) != CastFailure.none);
    play(w, 95, use(one, grip.value));
    const before = w.unit(two).body_.position;
    const hits = play(w, 60, use(one, grip.value));
    assert(hits.length == 1 && hits[0].spell == throw_ && hits[0].amount == 9288, text(hits));
    assert(abs(w.unit(two).body_.position.x - before.x - 15) < 0.1f, text(w.unit(two).body_.position));
    assert(!has(w, two, wall) && w.unit(one).powers[Power.pressure].whole == 20);
}

unittest // A wall in the way: 13,000 more, a second stun, and two loose pieces. The court ends at x = 22.
{
    auto w = pair;
    w.unit(one).body_.position.x = 5;
    w.unit(two).body_.position.x = 15;
    play(w, 80, use(one, grip.value));
    w.unit(one).powers[Power.rubble].parts = 0;
    const hits = play(w, 40, use(one, grip.value));
    assert(hits.count!(h => h.spell == wall && h.amount == 14_040) == 1 && has(w, two, wall) && w.unit(two).body_.position.x < 22, text(hits));
    assert(w.unit(one).powers[Power.rubble].whole == 2);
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

unittest // Whoever is held stays where they are, although the wave hits them.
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
        hit += has(w, two, grip) && play(w, 60).any!(h => h.spell == waveHit);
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
    foreach (seed; 0 .. 8)          // enough for each talent to be chosen
    {
        auto w = duel(mind, seed + 1, other);
        w.unit(one).body_.position.x = -10;
        w.unit(two).body_.position.x = 10;
        auto left = drill(w, (other.value * 8 + seed) * 1_000_003, one), right = drill(w, seed * 2 + 2);     // far apart, for other talents
        int steps;
        while (w.unit(one).alive && w.unit(two).alive)
        {
            if (steps < 40 * 60)        // nobody falls so early, so the last row of talents opens too
                foreach (ref unit; w.units)
                    unit.health = max(unit.health, 200_000);
            step(w, left.think(w, one, two).dup ~ right.think(w, two, one).dup);
            foreach (ref event; w.events)
            {
                import std.sumtype : match;
                event.match!((const CastLaunched go) { if (go.caster == one) used[baseOf(w.rules.spell(go.spell))] = true; }, (const _) {});
            }
            assert(++steps < 60 * 120, text(other, " ", seed));
        }
    }
    foreach (ref move; Content.named("../..", "free").load!LookTables.practiceMoves)
        assert(move.practice != 8 || move.spell in used, text(move.spell));
}
