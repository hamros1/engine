/// The living weapon's melee: three shapes for three buttons, on the real rows. Amounts and steps are worked out by hand. Force 6 is 4% more.
module engine.apps.studio.test.shapes;

import engine.apps.studio.test.talents : with_;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.space : limitsOf;
import engine.game.step : StopAttack, UseSpell;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : canFind, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

package enum weapon = ClassId(3), caster = ClassId(4);
package enum one = UnitId(1), two = UnitId(2);
package enum slash = SpellId(53), rend = SpellId(54), impale = SpellId(55), root = SpellId(78), harden = SpellId(62), overgrowth = SpellId(71),
    change = SpellId(225), surprise = SpellId(228), crack = SpellId(229), bite = SpellId(231), haul = SpellId(232), rupture = SpellId(233),
    reap = SpellId(234), bore = SpellId(235), forest = SpellId(236), bone = SpellId(237), skin = SpellId(239), lastBite = SpellId(240);

/// The first of them `gap` yards in front of the other, with its arms changed so many times and nothing left of the surprise.
package World shaped(int changes, float gap = 3, bool misses = false, ClassId against = caster)
{
    auto w = duel(weapon, 1, against, misses);
    w.unit(two).body_.position.x = w.unit(one).body_.position.x + gap;
    foreach (_; 0 .. changes)
        play(w, 1, order(one, UseSpell(change)));
    if (changes)
        play(w, 241);
    assert(!has(w, one, surprise));
    return w;
}

package bool has(const World w, UnitId who, SpellId spell) => w.unit(who).auras.canFind!(a => a.spell == spell);

/// What this button does within so many steps, without white blows.
package int[] amounts(World w, uint steps, SpellId button, SpellId counted)
{
    return play(w, steps, order(one, UseSpell(button, two)), order(one, StopAttack())).filter!(hit => hit.spell == counted).map!(hit => hit.amount).array;
}

/// Why this button does nothing now, whatever it is.
package CastFailure why(const World w, SpellId button) => whyNot(w, w.unit(one), current(w, w.unit(one), button), two, false);

private int growths(const World w) => w.unit(one).powers[Power.growths].whole;

unittest // Blades, Whip, Drill, and round again. Two are stored, and the second comes back 8 s after the first. It costs no global cooldown.
{
    auto w = duel(weapon);
    const def = w.rules.spell(change);
    SpellId[] shapes() => w.unit(one).auras.filter!(a => [225, 226, 227].canFind(a.spell.value)).map!(a => a.spell).array;
    assert(!shapes.length && stored(w.unit(one), def).count == 2);
    play(w, 1, order(one, UseSpell(change)));
    assert(shapes == [SpellId(226)] && stored(w.unit(one), def).count == 1 && w.unit(one).globalCooldownEnds <= w.now);
    play(w, 1, order(one, UseSpell(change)));
    assert(shapes == [SpellId(227)] && stored(w.unit(one), def).count == 0);
    play(w, 1, order(one, UseSpell(change)));
    assert(shapes == [SpellId(227)]);
    play(w, 477);
    assert(stored(w.unit(one), def).count == 0);
    play(w, 1);
    assert(stored(w.unit(one), def).count == 1);
    play(w, 1, order(one, UseSpell(change)));
    assert(shapes == [change]);
    assert(amounts(w, 1, slash, slash) == [9360]);
}

unittest // The first blow after a change needs no wind-up and finds even an enemy that everything misses. It works once, and for 4 s.
{
    auto w = duel(weapon, 1, caster, true);
    play(w, 1, order(one, UseSpell(change)));
    assert(amounts(w, 1, impale, reap) == [31_200]);        // (14,000 + 4 x 4,000) x 1.04
    assert(growths(w) == 0 && !has(w, one, surprise));
    play(w, 60);
    assert(!amounts(w, 1, slash, crack).length);        // a miss

    w = shaped(0);
    play(w, 1, order(one, UseSpell(change)));
    play(w, 239);
    assert(has(w, one, surprise));
    play(w, 1);
    assert(!has(w, one, surprise));
    amounts(w, 1, impale, reap);
    assert(w.unit(one).isCasting);
}

unittest // A shield holds against a surprise all the same.
{
    auto w = duel(weapon);
    trigger(w, w.unit(two), harden, two);      // 4 x 14,500
    play(w, 1, order(one, UseSpell(change)));
    assert(amounts(w, 1, impale, reap) == [0]);
    assert(w.unit(two).health == 450_000);
}

unittest // Crack: everybody on a line of 15 yards, slowed by 30% for 3 s. It shares its stored uses with Slash.
{
    auto w = shaped(0, 6);
    const far = w.spawn(caster, 80, 1, Body(Vec3(11, -3, 0), PI));        // 14 yards away
    const aside = w.spawn(caster, 80, 1, Body(Vec3(6, 1, 0), PI));
    play(w, 1, order(one, UseSpell(change)));
    play(w, 1, use(one, slash.value), order(one, StopAttack()));
    foreach (who; [two, far])
        assert(w.unit(who).health == 450_000 - 8320 && abs(limitsOf(w, w.unit(who)).forward - 0.686) < 0.001, text(limitsOf(w, w.unit(who)).forward));
    assert(w.unit(aside).health == 450_000);
    assert(stored(w.unit(one), w.rules.spell(slash)).count == 2);
}

unittest // Grind: five bites of 2,500 in a second and a half, each 0.2 s of a Growth. Whoever steps back is out of its reach of 5 yards.
{
    auto w = shaped(2);
    assert(amounts(w, 91, slash, bite) == [2600, 2600, 2600, 2600, 2600]);
    w = shaped(2);
    assert(amounts(w, 40, slash, bite) == [2600, 2600]);
    w.unit(two).body_.position.x += 6;
    assert(!play(w, 60).filter!(hit => hit.spell == bite).array.length);
}

unittest // Haul: 10,000 from up to 20 yards, and ten yards nearer. Its 12 s are its own: Rend is ready in the other shapes.
{
    auto w = shaped(1, 15);
    assert(amounts(w, 1, rend, haul) == [10_400]);
    play(w, 30);
    const apart = w.unit(two).body_.position.x - w.unit(one).body_.position.x;
    assert(abs(apart - 5) < 0.01, text(apart));
    play(w, 60);
    assert(why(w, rend) == CastFailure.cooldown);
    play(w, 480, order(one, UseSpell(change)));
    w.unit(one).body_.position.x = w.unit(two).body_.position.x - 3;
    assert(why(w, rend) == CastFailure.needsBleeding);
    play(w, 1, order(one, UseSpell(change)));
    assert(why(w, rend) == CastFailure.none);
}

unittest // Rupture: what a Rend still has to give, at once and half as much again. 3 x 5,200 x 1.04 x 1.5 = 24,336, and a third less for each tick that is over.
{
    foreach (over; [0, 1])
    {
        auto w = shaped(2);
        assert(why(w, rend) == CastFailure.needsBleeding);
        trigger(w, w.unit(one), rend, two);
        play(w, over ? 181 : 1);
        assert(amounts(w, 1, rend, rupture) == [over ? 16_224 : 24_336]);
        assert(!hasAura(w, w.unit(two), AuraKind.periodicDamage));
    }
}

unittest // Reap: everybody within 10 yards, after the same wind-up as Impale: 1.5 s and 6% for a Control of 3.
{
    auto w = shaped(0, 9);
    const behind = w.spawn(caster, 80, 1, Body(Vec3(-11, -3, 0), 0));
    const far = w.spawn(caster, 80, 1, Body(Vec3(8, 0, 0), PI));
    play(w, 1, order(one, UseSpell(change)));
    play(w, 241);
    assert(!amounts(w, 96, impale, reap).length && w.unit(one).isCasting);
    play(w, 1);
    foreach (who; [two, behind])
        assert(w.unit(who).health == 450_000 - 31_200, text(w.unit(who).health));
    assert(w.unit(far).health == 450_000 && growths(w) == 0);
}

unittest // Bore: let go at 1.59 s it deals 25,000 + 4 x 5,000. Each further moment adds to it, 15,000 for all of 1.5 s, and then it goes by itself.
{
    foreach (held; [0, 45, 90])
    {
        auto w = shaped(2);
        trigger(w, w.unit(two), harden, two);
        assert(!amounts(w, 96 + held, impale, bore).length, text(held));
        const hits = held < 90 ? amounts(w, 1, impale, bore) : play(w, 1).filter!(hit => hit.spell == bore).map!(hit => hit.amount).array;
        assert(hits == [held == 0 ? 46_800 : held == 45 ? 54_600 : 62_400], text(held, " ", hits));
        assert(!hasAura(w, w.unit(two), AuraKind.absorb));      // the shield is gone first
    }
    foreach (early; [true, false])      // Whoever hammers the key wants the cast. Later, a press lets go as soon as the wind-up is over
    {
        auto w = shaped(2);
        amounts(w, early ? 10 : 50, impale, bore);
        amounts(w, 1, impale, bore);
        play(w, 40);
        assert(w.unit(one).isCasting);
        const hits = play(w, 40).filter!(hit => hit.spell == bore).map!(hit => hit.amount).array;
        assert(hits == (early ? [] : [46_800]), text(early, hits));
    }
}

unittest // Bone Forest: 0.7 s of warning, 15,000 within 10 yards, and a way behind somebody who stands in it, for five seconds.
{
    auto w = shaped(0, 9);
    const at = w.unit(two).body_.position;
    assert(!amounts(w, 42, forest, bone).length);
    assert(why(w, forest) == CastFailure.outOfRange);
    const hits = play(w, 2).filter!(hit => hit.spell == bone).array;
    assert(hits.length == 1 && hits[0].amount == 15_600, text(hits));
    play(w, 1, order(one, UseSpell(forest, two)), order(one, StopAttack()));
    const self = w.unit(one);
    assert(abs(self.body_.position.x - at.x - 2) < 0.01 && abs(abs(self.body_.facing) - PI) < 0.01);      // it looks at us, we look at its back
    play(w, 20);                                // the global cooldown
    assert(why(w, forest) == CastFailure.cooldown);

    w = shaped(0, 9);                           // whoever has left it cannot be reached
    amounts(w, 50, forest, bone);
    w.unit(two).body_.position.x += 3;
    assert(why(w, forest) == CastFailure.outOfRange);
    play(w, 342);
    assert(why(w, forest) == CastFailure.cooldown);
}

unittest // Impale fits into the stun of Bone Forest, at the pace a player has: (25,000 + 4 x 5,000) x 1.04, and twice that.
{
    foreach (opened; [false, true])
    {
        auto w = shaped(0);
        if (opened)
            amounts(w, 61, forest, bone);
        w.unit(one).powers[Power.growths].parts = 4 * powerUnit;
        const hits = amounts(w, 100, impale, impale);
        assert(hits == [opened ? 93_600 : 46_800], text(opened, hits));
    }
}

unittest // The third Slash is a small blow: 4,500 x 1.04, also on somebody who is stunned.
{
    enum third = SpellId(176), pin = SpellId(61);
    auto w = shaped(0);
    amounts(w, 61, slash, third);
    amounts(w, 61, slash, third);
    trigger(w, w.unit(one), pin, two);
    assert(hasAura(w, w.unit(two), AuraKind.stun));
    const hits = amounts(w, 10, slash, third);
    assert(hits == [4680], text(hits));
}

unittest // Shed Skin: no root, no slow, no bleeding, and the next thing aimed at it hits a skin. The one after that hits.
{
    auto w = with_(weapon, skin, weapon);
    trigger(w, w.unit(two), rend, one);
    trigger(w, w.unit(two), root, one);
    assert(limitsOf(w, w.unit(one)).held && hasAura(w, w.unit(one), AuraKind.periodicDamage));
    play(w, 1, order(one, UseSpell(skin)));
    assert(!limitsOf(w, w.unit(one)).held && !hasAura(w, w.unit(one), AuraKind.periodicDamage));
    const health = w.unit(one).health;
    play(w, 1, use(two, slash.value), order(two, StopAttack()));
    assert(w.unit(one).health == health && !has(w, one, skin));
    play(w, 60);
    play(w, 1, use(two, slash.value), order(two, StopAttack()));
    assert(w.unit(one).health == health - 9360);
}

unittest // Overgrowth burns 10 Strain each second. A Slash that costs health gives some back, one that hits a shield gives nothing. Last Bite takes the rest.
{
    foreach (shield; [false, true])
    {
        auto w = shaped(0);
        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        if (shield)
            trigger(w, w.unit(two), harden, two);
        double strain() => w.unit(one).powers[Power.strain].parts / double(powerUnit);
        play(w, 61, order(one, UseSpell(overgrowth)));
        assert(abs(strain - 90) < 0.25, text(strain));
        play(w, 30);
        play(w, 1, use(one, slash.value), order(one, StopAttack()));
        assert(abs(strain - (shield ? 84.67 : 92.19)) < 0.02, text(strain));      // 92 steps, and 8 less 6% for a Spirit of 4
        play(w, 59);
        w.unit(one).health = 100_000;
        const before = w.unit(two).health;
        const left = w.unit(one).powers[Power.strain].whole;
        play(w, 1, use(one, overgrowth.value), order(one, StopAttack()));
        assert(w.unit(one).powers[Power.strain].whole == 0 && !has(w, one, overgrowth));
        assert(abs(w.unit(one).health - 100_000 - (before - w.unit(two).health) / 2) <= 1, text(w.unit(one).health));
        if (!shield)
            assert(abs(450_000 - w.unit(two).health - (9_000 + left * 400) * 1.04 * 1.5) < 1000, text(left, " ", w.unit(two).health));
    }
}
