/// What makes a creature another thing than a person: its reach, what it shakes off, and its attacks. The numbers are worked out by hand from the real rows.
module engine.apps.studio.test.creature;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.lessons : learntBy;
import engine.game.space : inMeleeReach, limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs, atan2, isClose;

private enum weapon = ClassId(3), person = ClassId(4), machine = ClassId(7), narai = ClassId(13);
private enum player = UnitId(1), boss = UnitId(2);

/// Both on one line, so many yards apart. Nobody plays the boss: it only does what a test tells it.
private World apart(ClassId who, float yards, ClassId target = narai)
{
    auto w = duel(who, 1, target);
    w.unit(boss).body_.position = Vec3(8, -3, 0);
    w.unit(player).body_.position = Vec3(8 - yards, -3, 0);
    return w;
}

private int[] taken(const Damaged[] hits, UnitId who, uint spell)
{
    return hits.filter!(hit => hit.target == who && hit.spell == SpellId(spell)).map!((ref const hit) => int(hit.amount)).array;
}

/// What one spell does to the other from here.
private int[] from(float yards, uint spell, ClassId target = narai)
{
    auto w = apart(weapon, yards, target);
    const before = w.unit(boss).health;
    trigger(w, w.unit(player), SpellId(spell), boss);
    const lost = before - w.unit(boss).health;
    return lost ? [lost] : [];
}

unittest // It is 2.5 yards wider than a person: 5 yards of reach are 7.5, 15 are 17.5 and 10 are 12.5. A person stays as narrow as ever.
{
    enum uint bite = 231, crack = 229, reap = 234;
    foreach (target; [narai, person])
    {
        const more = target == narai ? 2.5f : 0;
        foreach (beyond; [false, true])
        {
            const off = beyond ? 0.1f : -0.1f;
            auto w = apart(weapon, 5 + more + off, target);
            assert(inMeleeReach(w, w.unit(player), w.unit(boss)) == !beyond);
            assert(from(5 + more + off, bite, target) == (beyond ? [] : [2600]), text(target, off, from(5 + more + off, bite, target)));       // 2,500 x 1.04, a cone
            assert(from(15 + more + off, crack, target) == (beyond ? [] : [8320]), text(target, off, from(15 + more + off, crack, target)));     // 8,000 x 1.04, a line
            assert(from(10 + more + off, reap, target).length == !beyond);                 // a circle
        }
    }
    assert(from(6.4f, bite) == [2600]);
}

unittest // Nothing pulls it, slows it or silences it. A person is pulled 10 yards, runs 30% slower, and is silenced.
{
    enum uint haul = 232, crack = 229, silence = 142;
    foreach (target; [narai, person])
    {
        auto w = apart(weapon, 12, target);
        const before = limitsOf(w, w.unit(boss)).forward;
        trigger(w, w.unit(player), SpellId(crack), boss);
        trigger(w, w.unit(player), SpellId(silence), boss);
        play(w, 2);
        assert(isClose(limitsOf(w, w.unit(boss)).forward, target == narai ? before : before * 0.7f, 1e-4));
        assert(hasAura(w, w.unit(boss), AuraKind.silence) == (target == person));
        trigger(w, w.unit(player), SpellId(haul), boss);
        play(w, 60);
        const moved = 8 - w.unit(boss).body_.position.x;
        assert(target == narai ? moved == 0 : abs(moved - 10) < 0.3f, text(moved));
    }
}

unittest // Healing gets weaker from 90 s on in a match between people: twice after 96 s. Never in a fight against a creature.
{
    import engine.core.time : Tick;
    enum dampened = SpellId(287);
    foreach (target; [narai, person])
    {
        auto w = apart(weapon, 14, target);
        while (w.now < Tick(96 * 60))
            step(w, null);
        assert(!w.ended);
        uint stacks;
        foreach (ref aura; w.unit(player).auras)
            if (aura.spell == dampened)
                stacks = aura.stacks;
        assert(stacks == (target == narai ? 0 : 2), text(target, stacks));
    }
}

unittest // Swap finds nothing to move. With a person the two change places.
{
    foreach (target; [narai, person])
    {
        auto w = apart(ClassId(10), 12, target);
        play(w, 35, use(player, 255));      // its cast is 0.5 s
        assert(w.unit(player).cooldowns.length);
        assert(isClose(w.unit(boss).body_.position.x, target == narai ? 8 : -4, 1e-3), text(w.unit(boss).body_.position));
    }
}

unittest // Two Tides: 60,000 within 8 yards after 2 s, and 60,000 beyond them after 3.5 s. Whoever stands near is free of the second, and the other way round.
{
    enum uint tides = 327, hit = 328;
    foreach (yards; [4, 12])
    {
        auto w = apart(weapon, yards);
        const first = taken(play(w, 150, use(boss, tides)), player, hit), then = taken(play(w, 90), player, hit);
        assert(first == (yards == 4 ? [60_000] : []) && then == (yards == 4 ? [] : [60_000]), text(yards, first, then));
    }
}

unittest // Needle Star: the ability that hits it does nothing, and whoever is within 12 yards takes 60,000. From 14 yards nobody does. Left alone it goes out.
{
    enum uint star = 325, answer = 326, virus = 117;
    foreach (yards; [11, 14])
    {
        auto w = apart(machine, yards);
        play(w, 45, use(boss, star));           // 0.7 s are 42 steps
        assert(hasAura(w, w.unit(boss), AuraKind.counter));
        const hits = play(w, 100, use(player, virus));
        assert(!hasAura(w, w.unit(boss), AuraKind.counter) && !hasAura(w, w.unit(boss), AuraKind.periodicDamage));
        assert(taken(hits, player, answer) == (yards == 11 ? [60_000] : []), text(yards, hits));
    }
    auto w = apart(machine, 11);
    assert(!play(w, 45 + 121, use(boss, star)).length && !hasAura(w, w.unit(boss), AuraKind.counter));
}

unittest // Cross of Light: two beams of 45,000 for whoever stands still. Lash eats it, and then nothing lies on the ground. A silence slides off.
{
    enum uint cross = 323, beam = 324, lash = 57, silence = 142;
    foreach (answer; [0, lash, silence])
    {
        auto w = apart(weapon, 4);
        play(w, 60, use(boss, cross));
        assert(w.unit(boss).cast_.spell == SpellId(cross));
        if (answer)
            trigger(w, w.unit(player), SpellId(answer), boss);
        const hits = play(w, 240);
        assert(taken(hits, player, beam) == (answer == lash ? [] : [45_000, 45_000]), text(answer, hits));
    }
}

unittest // A held spell teaches: Wire bites every 0.5 s, and a tooth comes at most every 0.7 s. 7,500, then with one tooth twice 6,000, with two twice 4,500, and 3,000.
{
    enum uint wire = 116;
    auto w = apart(machine, 10);
    const hits = taken(play(w, 190, use(player, wire)), boss, wire);
    assert(hits == [7500, 6000, 6000, 4500, 4500, 3000], text(hits));
    assert(learntBy(w, w.unit(boss)).spell == SpellId(305) && learntBy(w, w.unit(boss)).stacks == 3);
}

/// One step round somebody at so many yards, looking at them.
package Command around(const World w, UnitId who, UnitId middle, float yards, int side)
{
    const way = w.unit(who).body_.position - w.unit(middle).body_.position;
    const far = length(way), outwards = way / far;
    const go = Vec3(-outwards.y, outwards.x, 0) * side + outwards * (yards - far);
    return order(who, Move(go / length(go), cast(float) atan2(-way.y, -way.x)));
}

unittest // Long Arms lies still for 0.9 s where whoever runs round it will be: 6.3 yards further on. Going on is 30,000, as is standing. Whoever stops or turns after 0.3 s is free.
{
    enum uint arms = 320;
    enum Answer { stands, goesOn, stops, turns }
    foreach (answer; [Answer.stands, Answer.goesOn, Answer.stops, Answer.turns])
    {
        auto w = apart(weapon, 5.5f);
        int[] hits;
        int lies;
        foreach (i; 0 .. 180)
        {
            Command[] now;
            if (answer != Answer.stands)
            {
                now ~= around(w, player, boss, 5.5f, answer == Answer.turns && lies > 18 ? -1 : 1);
                if (answer == Answer.stops && lies > 18)
                    now = [order(player, Move(Vec3.init, w.unit(player).body_.facing))];
            }
            if (i == 20)
                now ~= use(boss, arms);
            hits ~= taken(play(w, 1, now), player, arms);
            lies += w.zones.length > 0;
        }
        assert(hits == (answer <= Answer.goesOn ? [30_000] : []), text(answer, hits));
    }
}
