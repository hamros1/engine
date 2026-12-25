/// The curse user's setup, the great blows and the melee's talents on the real rows. Worked out by hand: a Force of 6 adds 4%.
module engine.apps.studio.test.cursesetup;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.apps.studio.test.talents : with_;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.step : Move, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;

private enum blader = ClassId(8), hexer = ClassId(9), melee = ClassId(3), caster = ClassId(4), mind = ClassId(10);
private enum one = UnitId(1), two = UnitId(2);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), chain = SpellId(132), guard = SpellId(133), sigil = SpellId(135),
    chains = SpellId(136), hex = SpellId(139), detonate = SpellId(140), again = SpellId(182), pin = SpellId(61), beam = SpellId(59),
    doll = SpellId(268), sparks = SpellId(269), spark = SpellId(272), early = SpellId(273), seven = SpellId(274), ownFlesh = SpellId(275),
    fleshHit = SpellId(276), smallCircle = SpellId(277), markedStep = SpellId(278), twoChains = SpellId(279);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private int marks(World w) => marksOn(w, one, w.unit(two));
private CastFailure why(World w, SpellId spell) => whyNot(w, w.unit(one), spell, two, false);

private World apart(World w, float gap)
{
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

private void brand(World w, int n)
{
    foreach (_; 0 .. n)
        trigger(w, w.unit(one), mark, two);
    assert(marks(w) == n);
}

unittest // The healer's Detonate with five marks: (10,000 + 5 x 7,000) x 0.96, and twice that on whoever is stunned.
{
    enum spell = detonate;
        foreach (open; [false, true])
        {
            auto w = apart(duel(ClassId(11), 3, melee), 3);
            brand(w, 5);
            if (open)
                trigger(w, w.unit(one), pin, two);
            const winds = castSteps(w, one, spell);
            assert(winds <= 64, text(winds));        // 1 s, and 6% more with a Control of 3
            const hits = play(w, winds + 1, use(one, spell.value), order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.spell == spell).array;
            assert(hits.length == 1 && hits[0].amount == 43_200 * (open ? 2 : 1), text(hits));
            assert(!marks(w) && cooldownEnds(w, w.unit(one), w.rules.spell(spell)) - w.now > Ticks(590));
        }
}

unittest // Execute goes on while its caster walks. A Cut does no more to somebody who is held: 14,000 x 1.04.
{
    auto w = apart(duel(blader, 3, melee), 3);
    brand(w, 1);
    play(w, 20, use(one, execute.value), order(one, StopAttack()), order(one, Move(Vec3(0, 1, 0), 0)));
    assert(w.unit(one).isCasting && w.unit(one).body_.position.y > -2.5f);
    w = apart(duel(blader, 3, melee), 3);
    trigger(w, w.unit(one), pin, two);
    const hits = play(w, 1, use(one, cut.value), order(one, StopAttack())).filter!(h => h.spell == cut).array;
    assert(hits.length == 1 && hits[0].amount == 14_560, text(hits));
}

unittest // The setup: the Seal lies under both, the enemy runs, the Chain brings them back into it, and after two seconds the chains hold them for 2.5.
{
    foreach (caught; [false, true])
    {
        auto w = apart(duel(blader, 3, caster), 4);
        play(w, 61, use(one, sigil.value));
        assert(w.zones.length == 1);
        w.unit(two).body_.position = Vec3(11, -3, 0);          // nine yards from the middle
        if (caught)
            play(w, 1, use(one, chain.value));
        play(w, 70);
        assert(has(w, two, chains) == caught);
        assert((whyNot(w, w.unit(two), SpellId(65), one, false) == CastFailure.stunned) == caught);
        play(w, 160);
        assert(!has(w, two, chains));
    }
}

unittest // The straw doll finds them behind a wall, stops their Beam and locks it for three seconds. 15,000 x 1.04 and a mark of theirs for it.
{
    auto w = duel(blader, 3, caster);
    w.unit(one).body_.position = Vec3(6, 3, 0);
    w.unit(two).body_.position = Vec3(6, 9, 0);
    assert(why(w, doll) == CastFailure.needsMarks && why(w, chain) != CastFailure.none);
    brand(w, 1);
    // It has begun where it could see somebody.
    import engine.core.time : Tick;
    w.unit(two).cast_.spell = beam;
    w.unit(two).cast_.target = one;
    w.unit(two).cast_.locked = true;
    w.unit(two).cast_.begins = w.now;
    w.unit(two).cast_.length = Ticks(110);
    w.unit(two).cast_.ends = w.now + Ticks(110);
    const hits = play(w, 1, use(one, doll.value));
    assert(hits.length == 1 && hits[0].amount == 15_600, text(hits));
    assert(!w.unit(two).isCasting && !marks(w) && w.unit(one).powers[Power.spite].whole == 15);
    assert(w.unit(two).lockedUntil[School.arcane] - w.now == Ticks(180));
}

/// One Cut, and the key again so many steps later. The second blow lands after 30 steps, and the moment lasts 24.
private World rhythm(int later, bool between = false)
{
    auto w = apart(with_(blader, sparks, melee), 3);
    play(w, 1, use(one, cut.value), order(one, StopAttack()), order(two, StopAttack()));
    if (between)
    {
        play(w, 10);
        play(w, 1, order(one, UseSpell(guard, one)));
        play(w, later - 11);
    }
    else
        play(w, later);
    return w;
}

unittest // Black Spark: 14,000 x 1.04 and a second mark in the moment of the second blow. Too early loses it, and so does anything else before. Too late is only a Cut that waits.
{
    foreach (later, lands; [15: false, 32: true, 45: true, 52: true, 56: false])
    {
        auto w = rhythm(later);
        const now = current(w, w.unit(one), cut);
        assert(now == (later == 15 ? early : lands ? spark : cut), text(later, " ", now));
        const before = marks(w);            // luck may have left more than one
        const hits = play(w, 1, use(one, cut.value));
        assert(hits.count!(h => h.spell == spark && h.amount == 14_560) == lands, text(later, hits));
        assert(marks(w) == before + lands, text(later, " ", marks(w), hits));
        assert(stored(w.unit(one), w.rules.spell(cut)).count == 2, text(later));     // neither the spark nor a press too early takes a stored Cut
        if (later == 15)                    // the second blow still lands, and no moment comes
        {
            assert(play(w, 16).count!(h => h.spell == again) == 1);
            foreach (_; 0 .. 20)
            {
                assert(current(w, w.unit(one), cut) == cut);
                play(w, 1);
            }
        }
        if (lands)                          // once
            assert(current(w, w.unit(one), cut) == cut);
    }
    assert(current(rhythm(35, true), rhythm(35, true).unit(one), cut) == cut);
    auto plain = apart(duel(blader, 3, melee), 3);
    play(plain, 33, use(one, cut.value));
    assert(current(plain, plain.unit(one), cut) == cut);
}

unittest // Seven to Three: the lines that open at 30% of their health count twice, a little above it they do not. One line, 8,000 x 1.04.
{
    foreach (low; [true, false])
    {
        auto w = apart(with_(blader, seven, melee), 3);
        brand(w, 1);
        const most = cast(int) w.unit(two).stat(Stat.maxHealth);
        w.unit(two).health = most * (low ? 30 : 34) / 100;
        const hits = play(w, 320, use(one, execute.value), order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.spell == SpellId(351)).array;
        assert(hits.length == 1 && hits[0].amount == (low ? 16_640 : 8_320), text(hits));
    }
}

unittest // Own Flesh: whoever strikes the Guard takes 3,200 from it, as always, and 6,000 more. Both x 1.04. Without the Guard nothing.
{
    foreach (guarded; [true, false])
    {
        auto w = apart(with_(blader, ownFlesh, melee), 3);
        if (guarded)
            play(w, 1, order(one, UseSpell(guard, one)));
        const hits = play(w, 1, use(two, 53), order(two, StopAttack()));
        assert(hits.count!(h => h.spell == fleshHit && h.target == two && h.amount == 6240) == guarded, text(hits));
    }
}

unittest // Small Circle: an enemy's Seal closes on nobody inside it. A step out of it and it is over.
{
    foreach (inside; [true, false])
    {
        auto w = apart(with_(blader, smallCircle, hexer), 10);
        play(w, 1, use(two, sigil.value));
        play(w, 60);
        play(w, 1, order(one, UseSpell(smallCircle, one)));
        assert(has(w, one, smallCircle));
        if (!inside)
            w.unit(one).body_.position.y += 3.5f;
        play(w, 60);
        assert(has(w, one, chains) == !inside && has(w, one, smallCircle) == inside);
    }
}

unittest // Marked Step: 28 yards at once, to somebody with a mark, and the mark stays. To nobody else.
{
    auto w = apart(with_(blader, markedStep, caster), 28);
    assert(why(w, markedStep) == CastFailure.needsMarks);
    brand(w, 1);
    play(w, 12, use(one, markedStep.value));
    assert(length(w.unit(one).body_.position - w.unit(two).body_.position) < 5 && marks(w) == 1, text(w.unit(one).body_.position));
}

unittest // Two Chains: a second one is ready at once, and a third is not.
{
    auto w = apart(with_(blader, twoChains, caster), 20);
    foreach (i; 0 .. 3)
    {
        assert(why(w, chain) == (i < 2 ? CastFailure.none : CastFailure.cooldown), text(i, why(w, chain)));
        play(w, 90, use(one, chain.value), order(one, StopAttack()));
        apart(w, 20);
    }
}

unittest // A Cut pressed too early is no ability: Glitch still locks the Cut, and an enemy's Domain asks no price. After a Black Spark Glitch locks the Cut as well.
{
    enum glitch = SpellId(120), domain = SpellId(145), price = SpellId(146);
    foreach (later; [15, 32])
    {
        auto w = rhythm(later);
        play(w, 1, use(one, cut.value));
        assert(w.unit(one).lastUsed == (later == 15 ? cut : spark));
        trigger(w, w.unit(two), glitch, one);
        play(w, 100);
        assert(why(w, cut) == CastFailure.cooldown, text(later, why(w, cut)));
    }
    auto w = with_(blader, sparks, hexer);
    apart(w, 3);
    w.unit(two).powers[Power.spite].parts = 100 * powerUnit;
    play(w, 100, order(two, UseSpell(domain, one)));
    assert(w.zones.length == 1);
    assert(why(w, cut) == CastFailure.none, text(why(w, cut)));
    auto hits = play(w, 16, use(one, cut.value), order(one, StopAttack()));
    assert(hits.count!(h => h.spell == price) == 1, text(hits));
    assert(current(w, w.unit(one), cut) == early);
    hits = play(w, 1, use(one, cut.value));
    assert(!hits.length && current(w, w.unit(one), cut) == cut, text(hits));
}
