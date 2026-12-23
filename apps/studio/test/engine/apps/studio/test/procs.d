/// What lights a button up: when it comes, what it becomes and that it is there once. On the real rows. Worked out by hand: a Force of 6 adds 4%, one of 7 adds 8%.
module engine.apps.studio.test.procs;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.movement : Move;
import engine.game.step : step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum blader = ClassId(8), hexer = ClassId(9), mind = ClassId(10), helper = ClassId(11), melee = ClassId(3);
private enum one = UnitId(1), two = UnitId(2);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), guard = SpellId(133), hex = SpellId(139), debris = SpellId(147), wave = SpellId(152),
    waveHit = SpellId(398), meteor = SpellId(250), fall = SpellId(251), dead = SpellId(350), line = SpellId(351), grudge = SpellId(364), grudgeGuard = SpellId(365),
    point = SpellId(366), pointExecute = SpellId(367), resonance = SpellId(368), resonantHex = SpellId(369), resonantHit = SpellId(370), overflow = SpellId(371),
    overflowWave = SpellId(372), second = SpellId(373), again = SpellId(374);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private World ready(ClassId who, SpellId lit, float gap = 3)
{
    auto w = duel(who, 3, melee);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    if (lit)
        trigger(w, w.unit(one), lit, one);
    return w;
}

private void strike(World w, UnitId from, UnitId to, bool periodic = false)
{
    Hit hit = {source: from, target: to, schools: Schools(School.physical), defense: Defense.melee, periodic: periodic, amount: 100};
    apply(w, hit);
}

/// How often it comes in so many tries. Each try finds nothing left of the one before.
private int times(World w, SpellId lit, int tries, scope void delegate() attempt)
{
    int found;
    foreach (_; 0 .. tries)
    {
        attempt();
        found += has(w, one, lit);
        w.unit(one).auras = w.unit(one).auras.filter!(a => a.spell != lit).array;
        w.unit(one).resting = null;
    }
    return found;
}

unittest // A blow: one in four. What ticks, what comes from oneself, and a healer: never.
{
    foreach (who, lit; [blader: grudge, hexer: grudge, mind: overflow])
    {
        auto w = ready(who, SpellId.init);
        w.unit(one).health = 390_000;
        const hits = times(w, lit, 2000, { strike(w, two, one); w.unit(one).health = 390_000; });
        assert(hits > 440 && hits < 560, text(who, " ", hits));        // 500, and three times 19.4 to each side
        assert(!times(w, lit, 200, { strike(w, two, one, true); w.unit(one).health = 390_000; }));
        assert(!times(w, lit, 200, { strike(w, one, one); w.unit(one).health = 390_000; }));
    }
    auto w = ready(helper, SpellId.init);
    assert(!times(w, grudge, 200, { strike(w, two, one); w.unit(one).health = 390_000; }));
}

unittest // Then not again for eight seconds, 480 steps.
{
    auto w = ready(blader, SpellId.init);
    long last = long.min / 2;
    int all;
    foreach (step; 0 .. 6000)
    {
        w.now = Tick(step + 1);
        w.unit(one).health = 390_000;
        w.unit(one).auras = w.unit(one).auras.filter!(a => a.spell != grudge).array;
        strike(w, two, one);
        if (!has(w, one, grudge))
            continue;
        assert(step - last >= 480, text(step - last));
        last = step;
        ++all;
    }
    assert(all >= 11 && all <= 13, text(all));      // 480 steps and four blows on average between two
}

unittest // Grudge: a Guard of 40,000 beside the ordinary one, once.
{
    auto w = ready(blader, grudge);
    play(w, 1, use(one, guard.value), order(two, StopAttack()));
    assert(has(w, one, grudgeGuard) && !has(w, one, grudge) && current(w, w.unit(one), guard) == guard);
    assert(whyNot(w, w.unit(one), guard, one, false) == CastFailure.none);      // it has cost the button nothing
    Hit hit = {source: two, target: one, schools: Schools(School.physical), defense: Defense.melee, amount: 45_000};
    const done = apply(w, hit);
    assert(done.absorbed == 40_000 && done.lost == 5_000, text(done));
}

unittest // Death Point: one Cut in five. Execute at once, also while its button is still cooling, and the lines are there as ever.
{
    auto w = ready(blader, SpellId.init);
    const hits = times(w, point, 2000, { trigger(w, w.unit(one), cut, two); w.unit(two).health = 480_000; });
    assert(hits == 0, text(hits));              // what is itself set off sets nothing off
    int found;
    enum tries = 400;
    foreach (seed; 0 .. tries)
    {
        auto fresh = duel(blader, seed + 1, melee);
        play(fresh, 3, use(one, cut.value));
        found += has(fresh, one, point);
    }
    assert(found > 56 && found < 104, text(found));     // 80, and three times 8 to each side

    w = ready(blader, point);
    foreach (_; 0 .. 5)
        trigger(w, w.unit(one), mark, two);
    w.unit(one).cooldowns ~= Cooldown(execute, w.now + fromMs(9000));
    assert(current(w, w.unit(one), execute) == pointExecute);
    const blow = play(w, 1, use(one, execute.value), order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.spell == pointExecute).array;
    assert(blow.length == 1 && blow[0].amount == 5200, text(blow));      // 5,000 x 1.04
    assert(has(w, two, dead) && !has(w, one, point) && !marksOn(w, one, w.unit(two)));
    const opened = play(w, 241).filter!(h => h.spell == line).array;
    assert(opened.length == 1 && opened[0].amount == 41_600, text(opened));     // 5 x 8,000 x 1.04
}

unittest // Resonance: one tick of one's own marks in four, and only the caster's. The Hex costs no use: 18,000 and 9,000, each x 1.04, and two marks.
{
    foreach (who, wanted; [hexer: true, helper: false, blader: false])
    {
        int found;
        foreach (seed; 0 .. 400)
        {
            auto w = duel(who, seed + 1, melee);
            trigger(w, w.unit(one), mark, two);
            play(w, 185, order(two, StopAttack()));     // the first tick comes after three seconds
            found += has(w, one, resonance);
        }
        assert(wanted ? found > 74 && found < 126 : !found, text(who, " ", found));      // 100, and three times 8.7 to each side
    }
    auto w = ready(hexer, resonance, 12);
    w.unit(one).uses[hex] = Stored(0, w.now + fromMs(4000));
    const hits = play(w, 2, use(one, hex.value)).filter!(h => !h.periodic).array;
    assert(hits.map!(h => h.amount).array == [18_720, 9_360] || hits.map!(h => h.amount).array == [9_360, 18_720], text(hits));
    assert(marksOn(w, one, w.unit(two)) == 2 && !has(w, one, resonance) && w.unit(one).uses[hex].count == 0, text(marksOn(w, one, w.unit(two))));
}

unittest // Overflow: the Shockwave bursts three steps after the press, and throws whoever stands beside, but not the psychic, not even one who runs.
{
    auto w = ready(mind, overflow);
    w.unit(one).cooldowns ~= Cooldown(wave, w.now + fromMs(18_000));
    const at = w.unit(one).body_.position;
    const hits = play(w, 5, use(one, wave.value), order(two, StopAttack())).filter!(h => h.spell == waveHit).array;
    assert(hits.length == 1 && !has(w, one, overflow), text(hits));
    play(w, 60);
    assert(length(w.unit(two).body_.position - at) > 8 && length(w.unit(one).body_.position - at) < 0.01);
}

unittest // Whoever runs with Overflow goes no further than without it.
{
    float[2] gone;
    foreach (i, lit; [overflow, SpellId.init])
    {
        auto w = ready(mind, lit, 6);
        const at = w.unit(one).body_.position;
        play(w, 3, order(one, Move(Vec3(0, 1, 0), 0)), order(two, StopAttack()));
        if (lit)
            play(w, 1, use(one, wave.value));
        else
            play(w, 1);
        play(w, 40);
        gone[i] = length(w.unit(one).body_.position - at);
    }
    assert(gone[1] > 3 && abs(gone[0] - gone[1]) < 0.5, text(gone));
}

unittest // Sheathe is still the button while there are lines to open, in whatever order the auras lie. Death Point waits behind it.
{
    import engine.game.forms : current;
    foreach (turned; [false, true])
    {
        auto w = ready(blader, SpellId.init);
        trigger(w, w.unit(one), turned ? point : execute, turned ? one : two);
        trigger(w, w.unit(one), turned ? execute : point, turned ? two : one);
        assert(current(w, w.unit(one), execute) == SpellId(352), text(current(w, w.unit(one), execute)));
        w.unit(one).auras = w.unit(one).auras.filter!(a => a.spell != execute).array;
        assert(current(w, w.unit(one), execute) == pointExecute);
    }
}

unittest // Marks on somebody whom nothing can hurt light nothing up.
{
    foreach (seed; 0 .. 30)
    {
        auto w = duel(hexer, seed + 1, melee);
        trigger(w, w.unit(one), mark, two);
        Aura cover = {spell: SpellId(290), caster: two, ends: Tick(100_000)};       // living_weapon_burrow, only what it puts on
        foreach (ref effect; w.rules.effectsOf(cover.spell))
            if (effect.aura == AuraKind.schoolImmunity)
                cover.effects ~= AuraEffect(effect.id);
        assert(cover.effects.length == 1);
        w.unit(two).auras ~= cover;
        play(w, 185, order(two, StopAttack()));
        assert(!has(w, one, resonance));
    }
}

unittest // Second Meteor: one Debris in four. As strong as with three pieces when there are none or two, and with all five it takes all five.
{
    const force = 1 + ready(mind, SpellId.init).unit(one).stat(Stat.forceBonus) / 100;
    foreach (pieces, counted; [0: 3, 2: 3, 5: 5])
    {
        auto w = ready(mind, second, 12);
        w.unit(one).powers[Power.rubble].parts = pieces * powerUnit;
        w.unit(one).cooldowns ~= Cooldown(meteor, w.now + fromMs(12_000));
        assert(whyNot(w, w.unit(one), again, two, false) == CastFailure.none);
        const hits = play(w, 45, use(one, meteor.value), order(two, StopAttack())).filter!(h => h.spell == fall).array;
        assert(hits.length == 1 && hits[0].amount == cast(int)(counted * 15_000 * force + 0.5), text(pieces, " ", hits));
        assert(!has(w, one, second) && w.unit(one).powers[Power.rubble].whole == 0);
    }
    int found;
    foreach (seed; 0 .. 400)
    {
        auto w = duel(mind, seed + 1, melee);
        play(w, 40, use(one, debris.value), order(two, StopAttack()));
        found += has(w, one, second);
    }
    assert(found > 74 && found < 126, text(found));     // 100, and three times 8.7 to each side
}
