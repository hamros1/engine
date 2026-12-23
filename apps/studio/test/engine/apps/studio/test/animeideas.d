/// The first four ideas from anime, on the real rows: Second Impact, Jackpot, Stored Blows and Hot Shells. Worked out by hand.
module engine.apps.studio.test.animeideas;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step : StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum weapon = ClassId(3), caster = ClassId(4), machine = ClassId(5), blader = ClassId(8), hexer = ClassId(9);
private enum one = UnitId(1), two = UnitId(2);
private enum impale = SpellId(55), harden = SpellId(62), vent = SpellId(101), cut = SpellId(130), hex = SpellId(139), domain = SpellId(145),
    again = SpellId(182), stored = SpellId(197), shell = SpellId(198), jackpot = SpellId(199);

private World pair(ClassId first, float gap, ClassId other = caster, ulong seed = 1)
{
    auto w = duel(first, seed, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

private const(Aura)[] on(World w, UnitId who, SpellId spell) => w.unit(who).auras.filter!(a => a.spell == spell).array;

unittest // Second Impact: 30 steps after every Cut, 2,000 against its 3,900, so 51%. Nobody counts to three any more, and it leaves no mark.
{
    auto w = pair(blader, 2);
    foreach (_; 0 .. 3)
    {
        const first = play(w, 1, use(one, cut.value), order(one, StopAttack())).filter!(h => h.spell == cut).array;
        assert(first.length == 1 && !play(w, 29).count!(h => h.spell == again));
        const second = play(w, 1).filter!(h => h.spell == again).array;
        assert(second.length == 1 && abs(second[0].amount - first[0].amount * 2000.0 / 3900) <= 1, text(first, second));
        assert(!play(w, 40).count!(h => h.spell == again));
    }
}

unittest // Stored Blows: Harden takes 10,000 and keeps 4,000, eight stacks. The next Impale deals 45,000 x 1.04 + 4,000, and uses them up.
{
    auto w = pair(weapon, 2);
    play(w, 1, order(one, UseSpell(harden)));
    Hit blow = {source: two, target: one, schools: Schools(School.physical), amount: 10_000};
    assert(apply(w, blow).absorbed == 10_000);
    assert(on(w, one, stored).length == 1 && on(w, one, stored)[0].stacks == 8);
    blow.amount = 1200;                             // 480 do not fill a stack
    apply(w, blow);
    assert(on(w, one, stored)[0].stacks == 8);
    gain(w, w.unit(one), Power.growths, 4);
    const hits = play(w, 97, order(one, UseSpell(impale, two)), order(one, StopAttack())).filter!(h => h.spell == impale).array;
    assert(hits.length == 1 && hits[0].amount == 50_800, text(hits));
    assert(!on(w, one, stored).length);
}

unittest // It holds 25,000 at most, for six seconds from the last blow. The caster's Harden keeps nothing.
{
    auto w = pair(weapon, 10);
    foreach (_; 0 .. 60)
        trigger(w, w.unit(one), stored, one);
    assert(on(w, one, stored)[0].stacks == 50 && on(w, one, stored)[0].effects[0].amount == 25_000, text(on(w, one, stored)));
    play(w, 359);
    assert(on(w, one, stored).length == 1);
    play(w, 2);
    assert(!on(w, one, stored).length);
    play(w, 1, order(two, UseSpell(harden)));
    Hit blow = {source: one, target: two, schools: Schools(School.physical), amount: 10_000};
    assert(apply(w, blow).absorbed == 10_000 && !on(w, two, stored).length);
}

unittest // Hot Shells: three images, 3.5 yards away, for 240 steps. Touching one costs an enemy 8,000 once. Its owner and friends walk through.
{
    auto w = pair(machine, 12);
    w.unit(one).body_.position = Vec3(0, -3, 0);        // no pillar near
    w.unit(two).body_.position = Vec3(9, -3, 0);
    gain(w, w.unit(one), Power.heat, 50);
    play(w, 1, order(one, UseSpell(vent)));
    assert(w.zones.length == 3);
    const home = w.unit(one).body_.position;
    foreach (ref zone; w.zones)
        assert(abs(length(Vec3(zone.at.x - home.x, zone.at.y - home.y, 0)) - 3.5f) < 0.01f, text(zone.at, home));
    const at = Vec3(w.zones[0].at.x, w.zones[0].at.y, home.z);
    w.unit(one).body_.position = at;
    assert(!play(w, 5).length && w.zones.length == 3);
    w.unit(one).body_.position = home;
    assert(!w.zones.canFind!(z => z.at.x > home.x + 2 && abs(z.at.y - home.y) < 1));       // none in front
    w.unit(two).body_.position = at;
    const share = w.unit(one).stat(Stat.forceBonus);
    const hits = play(w, 30, order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.spell == shell).array;
    assert(hits.length == 1 && abs(hits[0].amount - 8000 * (1 + share / 100)) <= 1 && w.zones.length == 2, text(hits));
    w.unit(two).body_.position = Vec3(10, 6, 0);
    play(w, 203);
    assert(w.zones.length == 2);
    play(w, 2);
    assert(!w.zones.length);
}

/// Hex so many times inside the domain. Which of them came back at once?
private bool[] luck(ulong seed, int times)
{
    auto w = pair(hexer, 6, caster, seed);
    w.unit(one).powers[Power.spite].parts = 100 * powerUnit;
    play(w, 74, use(one, domain.value));
    foreach (_; 0 .. 30)
        if (!w.zones.length)
            play(w, 1);
    assert(w.zones.length == 1 && !on(w, one, jackpot).length);     // the domain itself does not count
    bool[] won;
    foreach (_; 0 .. times)
    {
        w.unit(one).globalCooldownEnds = w.now;
        w.unit(two).health = 450_000;
        play(w, 1, use(one, hex.value), order(two, StopAttack()));
        won ~= w.unit(one).globalCooldownEnds <= w.now;
        assert(won[$ - 1] == (on(w, one, jackpot).length && on(w, one, jackpot)[0].ends - w.now == on(w, one, jackpot)[0].length), text(won));
    }
    return won;
}

unittest // Jackpot: never four misses in a row, never more than three wins, and with 1 in 4 and the sure fourth more than 25% of all, less than half.
{
    int wins, all;
    foreach (seed; 0 .. 40)
    {
        int misses, row;
        foreach (won; luck(seed + 1, 24))
        {
            misses = won ? 0 : misses + 1;
            row = won ? row + 1 : 0;
            assert(misses <= 3 && row <= 3);
            wins += won;
            all++;
        }
    }
    // A win ends each run of misses: on average 1 + 3/4 + 9/16 + 27/64 = 2.73 uses for one win, so 37% but for the rule of three.
    assert(abs(wins * 100.0 / all - 36.5) < 4, text(wins, " of ", all));
}

unittest // In the domain, after three misses: Guard is ready again and leaves the global cooldown of the Hex before it alone. Release is never given back.
{
    enum guard = SpellId(133), release = SpellId(195);
    auto w = pair(hexer, 6);
    w.unit(one).powers[Power.spite].parts = 100 * powerUnit;
    play(w, 74, use(one, domain.value));
    foreach (_; 0 .. 30)
        if (!w.zones.length)
            play(w, 1);
    w.zones[0].misses = 0;
    w.unit(one).globalCooldownEnds = w.now;
    play(w, 1, use(one, hex.value), order(two, StopAttack()));
    const runs = w.unit(one).globalCooldownEnds;
    w.zones[0].misses = 3;
    w.zones[0].wins = 0;
    play(w, 1, order(one, UseSpell(guard)));
    assert(on(w, one, guard).length == 1 && w.zones[0].misses == 0 && w.unit(one).globalCooldownEnds == runs);
    play(w, 1, order(one, UseSpell(guard)));
    assert(w.unit(one).cooldowns.canFind!(c => c.spell == guard && c.ends > w.now + 600.Ticks) && w.zones[0].misses == 1);    // it could be used again

    w.zones[0].misses = 3;
    w.unit(one).health = 1000;
    play(w, 1, order(one, UseSpell(release)));
    assert(on(w, one, release).length == 1 && w.zones[0].misses == 3);
    assert(w.unit(one).cooldowns.canFind!(c => c.spell == release && c.ends > w.now));
}

unittest // Outside the domain nothing comes back.
{
    auto w = pair(hexer, 6);
    foreach (_; 0 .. 12)
    {
        w.unit(one).globalCooldownEnds = w.now;
        play(w, 1, use(one, hex.value));
        assert(w.unit(one).globalCooldownEnds > w.now);
    }
}
