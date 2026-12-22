/// The machine body on the real rows: Heat, its steps, and the rush. Steps and yards are worked out by hand.
module engine.apps.studio.test.machine;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : timesOf, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.space : limitsOf;
import engine.game.step : Move, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : beside;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum machine = ClassId(5), melee = ClassId(3);
private enum one = UnitId(1), two = UnitId(2);
private enum strike = SpellId(94), rush = SpellId(95), rushHit = SpellId(96), wall = SpellId(97), launcher = SpellId(99), hamstring = SpellId(100),
    vent = SpellId(101), reboot = SpellId(102), overdrive = SpellId(103), alarm = SpellId(223), shutdown = SpellId(224), spent = SpellId(202);

private int heat(World w) => w.unit(one).powers[Power.heat].whole;
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private World ready(int points = 0, float apart = 3)
{
    auto w = duel(machine, 5, melee);      // no Second Engine with this seed
    w.unit(two).body_.position.x = w.unit(one).body_.position.x + apart;
    assert(heat(w) == 0);
    if (points)
        gain(w, w.unit(one), Power.heat, points);
    return w;
}

unittest // Fourteen for a Strike. They stay for four seconds, 240 steps, and then five a second go away. Never below nothing.
{
    auto w = ready();
    play(w, 1, use(one, strike.value), order(one, StopAttack()));
    assert(heat(w) == 14);
    play(w, 239);
    assert(heat(w) == 14);
    play(w, 60);            // 4.4 less: 5 a second, and 12% slower with a Vows of 3
    assert(heat(w) == 9);
    play(w, 60 * 4);
    assert(heat(w) == 0 && w.unit(one).powers[Power.heat].parts == 0);
}

unittest // A step at 25, 50 and 75: a tenth faster each. Only the highest counts, and it goes with the heat.
{
    foreach (points, share; [24: 0, 26: 10, 51: 20, 76: 30, 99: 30])
    {
        auto w = ready(points);
        play(w, 1);
        assert(abs(limitsOf(w, w.unit(one)).forward - 1.06f * (1 + share / 100f)) < 1e-5, text(points));
        assert(timesOf(w, w.unit(one), w.rules.spell(strike)).globalMs == [0: 910, 10: 819, 20: 728, 30: 700][share]);      // 9% less with a Speed of 8, but never under 0.7 s
        assert(abs(w.unit(one).stat(Stat.meleeSpeed) - 109 * (1 + share / 100.0)) < 1e-3);
        assert(w.unit(one).auras.count!(a => a.spell.value >= 105 && a.spell.value <= 107) == (share > 0));
    }
    auto w = ready(26);
    play(w, 1);
    assert(has(w, one, SpellId(105)));
    play(w, 300);
    assert(!has(w, one, SpellId(105)));
}

unittest // At a hundred the alarm: 120 steps as fast as glowing, and the heat stays. Nobody answers it: empty and stunned for 120 steps. Reboot is no way out.
{
    auto w = ready(95);
    play(w, 1, use(one, launcher.value), order(one, StopAttack()));
    gain(w, w.unit(one), Power.heat, 10);
    play(w, 1);
    assert(heat(w) == 100 && has(w, one, alarm) && !has(w, one, SpellId(107)) && abs(limitsOf(w, w.unit(one)).forward - 1.06f * 1.3f) < 1e-5);
    play(w, 118);
    assert(heat(w) == 100 && has(w, one, alarm) && !has(w, one, shutdown));
    play(w, 3);
    assert(heat(w) == 0 && !has(w, one, alarm) && has(w, one, shutdown) && limitsOf(w, w.unit(one)).held);
    foreach (id; [strike, vent, reboot, SpellId(70)])
        assert(whyNot(w, w.unit(one), id, two, false) != CastFailure.none);
    play(w, 116);
    assert(has(w, one, shutdown));
    play(w, 5);
    assert(!has(w, one, shutdown) && whyNot(w, w.unit(one), reboot, two, false) == CastFailure.none);
}

unittest // Overdrive takes 50 or more. 480 steps without heat, half as fast again, and then the price: 90 steps.
{
    auto w = ready(49);
    assert(whyNot(w, w.unit(one), overdrive, two, false) == CastFailure.notEnoughPower);
    gain(w, w.unit(one), Power.heat, 10);
    play(w, 1, use(one, overdrive.value));
    assert(heat(w) == 0 && abs(limitsOf(w, w.unit(one)).forward - 1.59f) < 1e-5);
    assert(timesOf(w, w.unit(one), w.rules.spell(strike)).globalMs == 700);        // half of a second, but never under 0.7 s
    play(w, 1, use(one, strike.value));
    assert(heat(w) == 0);
    play(w, 478);
    assert(has(w, one, overdrive) && !has(w, one, spent));
    play(w, 1);
    assert(!has(w, one, overdrive) && has(w, one, spent));
    assert(whyNot(w, w.unit(one), strike, two, false) == CastFailure.lockedOut);
    play(w, 90);
    assert(!has(w, one, spent) && whyNot(w, w.unit(one), strike, two, false) == CastFailure.none);
}

unittest // Vent: 500 for each point, within 8 yards. From 50 on it throws whoever it hits back 8 yards.
{
    double[2] dealt = 0;
    foreach (i, points; [30, 60])
    {
        auto w = ready(points, 7.9f);
        foreach (hit; play(w, 1, use(one, vent.value)))
            if (hit.spell == vent)
                dealt[i] = hit.amount / (hit.outcome == Outcome.critical ? w.rules.combat.spellCritFactor : 1);
        assert(heat(w) == 0 && !has(w, one, vent));
    }
    assert(dealt == [15_600, 31_200], text(dealt));          // x 1.04
    foreach (points; [49, 50])
    {
        auto near = ready(points);
        const from = near.unit(two).body_.position.x;
        play(near, 40, use(one, vent.value), order(one, StopAttack()));
        assert(abs(near.unit(two).body_.position.x - from - (points < 50 ? 0 : 8)) < 0.01f, text(points));
    }
    auto w = ready(60, 8.1f);
    assert(!play(w, 1, use(one, vent.value)).length);
    assert(whyNot(w, w.unit(one), vent, two, false) != CastFailure.none);
}

unittest // The nearest part of a line, from above.
{
    assert(beside(Vec3(0, 0, 0), Vec3(10, 0, 5), Vec3(5, 2, 1)) == 2);      // the path is 2.5 up there
    assert(beside(Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(5, 0, 3.1f)) == float.infinity);
    assert(beside(Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(13, 4, 0)) == 5);
    assert(beside(Vec3(1, 1, 0), Vec3(1, 1, 0), Vec3(4, 5, 0)) == 5);
}

unittest // Through the target to six yards behind it. Everybody within two yards of the line is hit, once, and nobody else.
{
    auto w = duel(machine, 1, melee);
    w.unit(one).body_.position.x = -12;
    w.unit(two).body_.position.x = 0;
    w.spawn(melee, 80, 1, Body(Vec3(-5, -1.1f, 0)));
    w.spawn(melee, 80, 1, Body(Vec3(-5, -5.1f, 0)));
    w.spawn(melee, 80, 0, Body(Vec3(-7, -3, 0)));
    auto hits = play(w, 40, use(one, rush.value));
    assert(abs(w.unit(one).body_.position.x - 6) < 0.01f && !w.unit(one).rush.spell);
    foreach (id, times; [2: 1, 3: 1, 4: 0, 5: 0])
        assert(hits.count!(h => h.target == UnitId(id) && h.spell == rushHit) == times, text(id));
    assert(!has(w, one, wall) && heat(w) == 20);
}

unittest // Steering back stops it at once and costs 15. A key that was down from the start works from the sixth step on.
{
    foreach (after; [0, 9])
    {
        auto w = ready(0, 15);
        const from = w.unit(one).body_.position.x;
        play(w, 1, use(one, rush.value));
        if (after)
            play(w, after);
        auto hits = play(w, 1, order(one, Move(Vec3(-1, 0, 0))));
        while (w.unit(one).body_.travel.remaining)
            hits ~= play(w, 1);
        const steps = after ? 1 + after : 6;       // it moves in the step of its launch, too
        assert(abs(w.unit(one).body_.position.x - from - steps * 40 / 60f) < 0.01f, text(w.unit(one).body_.position.x - from));
        assert(heat(w) == 35 && !hits.length);
    }
}

unittest // A wall behind the target: he crashes, and is stunned for 60 steps. A stun on the way is no crash and no brake.
{
    foreach (stunned; [false, true])
    {
        auto w = ready(0, 8);
        w.unit(one).body_.position.x = 10;
        w.unit(two).body_.position.x = 18;
        play(w, 5, use(one, rush.value));
        if (stunned)
            trigger(w, w.unit(two), SpellId(61), one);
        play(w, 20);
        assert(has(w, one, wall) != stunned);
        if (!stunned)
            assert(abs(w.unit(one).body_.position.x - (22 - 1f / 3)) < 0.01f && w.unit(one).auras[$ - 1].length == Ticks(60));
        assert(heat(w) == 20);
    }
}

unittest // Reboot takes slows, roots and a stun away, and works during one.
{
    auto w = ready();
    trigger(w, w.unit(two), hamstring, one);
    trigger(w, w.unit(two), SpellId(78), one);
    assert(limitsOf(w, w.unit(one)).held);
    play(w, 1, use(one, reboot.value));
    assert(!limitsOf(w, w.unit(one)).held && abs(limitsOf(w, w.unit(one)).forward - 1.06f) < 1e-5);
    auto other = ready();
    trigger(other, other.unit(two), SpellId(61), one);
    assert(limitsOf(other, other.unit(one)).held);
    play(other, 1, use(one, reboot.value));
    assert(!limitsOf(other, other.unit(one)).held && !hasAura(other, other.unit(one), AuraKind.stun));
}

unittest // Nobody ends what they brought on themselves: the stun at the wall and the end of Overdrive.
{
    import engine.game.step : CancelAura;

    foreach (spell; [wall, spent])
    {
        auto w = ready(50);
        trigger(w, w.unit(one), spell, one);
        assert(has(w, one, spell));
        play(w, 1, order(one, CancelAura(spell)));
        assert(has(w, one, spell), text(spell));
    }
}

unittest // Launcher from 15 yards, on the move: 20,000 x 1.04, and the fist brings them into reach. Who is held stays where they are, also in the root of a Burst (78), which this blow is too weak to break: 20,800 of 32,000.
{
    foreach (held; [SpellId.init, SpellId(61), SpellId(78)])
    {
        auto w = ready(0, 15);
        play(w, 1, use(one, launcher.value));
        play(w, 10, order(one, Move(Vec3(0, -1, 0), 0)));
        assert(w.unit(one).isCasting);
        play(w, 60, order(one, Move(Vec3.init, 0)));
        if (held)
            trigger(w, w.unit(one), held, two);
        const hits = play(w, 60, order(one, StopAttack())).filter!(h => h.spell == launcher).array;
        assert(hits.length == 1 && hits[0].amount == 20_800, text(hits));
        const gap = w.unit(two).body_.position - w.unit(one).body_.position;
        assert(held ? gap.x > 14 : length(gap) < 5.01f, text(gap));
        assert(has(w, two, SpellId(61)) == (held == SpellId(61)) && has(w, two, SpellId(78)) == (held == SpellId(78)));
    }
}
