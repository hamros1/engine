/// The tether, The Hunt and Break Free on the real rows. Steps and yards are worked out by hand.
module engine.apps.studio.test.tether;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.talents : with_;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura, removeAuras, strongest;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : distance;
import engine.game.step : Move, StopAttack;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : any, count, find;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum tether = SpellId(89), snap = SpellId(90), root = SpellId(92), breakFree = SpellId(93), pin = SpellId(61), lunge = SpellId(68);

private bool has(World w, UnitId who, SpellId spell)
{
    return w.unit(who).auras.any!(a => a.spell == spell);
}

private World tied(ulong seed = 1)
{
    auto w = duel(caster, seed, melee);
    w.unit(one).body_.position.x = -10;
    w.unit(two).body_.position.x = 0;
    play(w, 1, use(one, tether.value));
    assert(has(w, two, tether) && strongest(w, w.unit(two), AuraKind.speedDown) == 30);
    return w;
}

unittest // Fifteen yards still hold. One step further it snaps, once, and nothing is left. Whoever moved.
{
    foreach (mover; [one, two])
    {
        auto w = tied();
        const sign = mover == one ? -1 : 1;
        w.unit(mover).body_.position.x += sign * 4.99f;
        assert(!play(w, 1).length && has(w, two, tether));
        w.unit(mover).body_.position.x += sign * 0.02f;
        const hits = play(w, 1);
        assert(hits.length == 1 && hits[0].spell == snap && hits[0].source == one && hits[0].target == two);
        assert(hits[0].amount == 21_320);       // 20,500 x 1.04
        assert(!has(w, two, tether) && !play(w, 60).any!(h => h.spell == snap));
    }
}

unittest // Eight seconds near its owner, and 6% more with a Control of 3: it ends by itself and costs nothing.
{
    auto w = tied();
    assert(!play(w, 506).any!(h => h.spell == snap) && has(w, two, tether));
    play(w, 3);
    assert(!has(w, two, tether));
    w.unit(two).body_.position.x = 20;
    assert(!play(w, 5).any!(h => h.spell == snap));
}

unittest // The caster's own Lunge tears it: from 10 yards to more than 15, while still in the air.
{
    auto w = tied();
    size_t snaps, steps;
    play(w, 1, use(one, 69));
    while (w.unit(one).body_.travel.remaining)
    {
        snaps += play(w, 1).count!(h => h.spell == snap);
        assert(++steps < 40);
    }
    assert(snaps == 1);
}

unittest // Nobody holds the other end of a dead caster's tether.
{
    auto w = tied();
    w.unit(one).alive = false;      // and the two stay near each other
    assert(!play(w, 2).length && !has(w, two, tether));
}

unittest // The Hunt: 60 steps to cast, 35 yards, and a root of 150 steps from the hook on. The plain Lunge neither reaches so far nor winds up.
{
    auto plain = duel(melee);
    plain.unit(one).body_.position.x = -20;
    plain.unit(two).body_.position.x = 10;
    assert(whyNot(plain, plain.unit(one), lunge, two, false) == CastFailure.outOfRange);

    auto w = with_(melee, SpellId(91), caster);
    w.unit(one).body_.position.x = -20;
    w.unit(two).body_.position.x = 15.1f;
    assert(whyNot(w, w.unit(one), lunge, two, false) == CastFailure.outOfRange);
    w.unit(two).body_.position.x = 14.9f;
    play(w, 1, use(one, lunge.value));
    assert(w.unit(one).cast_.length == Ticks(64) && stored(w.unit(one), w.rules.spell(lunge)).count == 1);
    play(w, 63);
    assert(w.unit(one).isCasting && !w.unit(one).body_.travel.remaining);
    play(w, 1);
    assert(!w.unit(one).isCasting && w.unit(one).body_.travel.wait && !stored(w.unit(one), w.rules.spell(lunge)).count);
    int hook, flight, held;
    while (w.unit(one).body_.travel.remaining)
    {
        play(w, 1);
        ++flight;
        hook += !has(w, two, root);
        held += hasAura(w, w.unit(two), AuraKind.hold);
    }
    assert(hook >= 8 && hook <= 9);                             // 150 ms
    assert(flight >= 9 + 47 && flight <= 9 + 48);               // 33.4 of 34.9 yards at 42 a second
    assert(held + hook >= flight - 1);                          // held all the way, so it stands where he lands
    assert(abs(distance(w.unit(one), w.unit(two)) - w.rules.combat.combatReach) < 0.01f);
    foreach (_; flight - hook .. 145)
    {
        assert(has(w, two, root));
        play(w, 1);
    }
    play(w, 1);
    assert(!has(w, two, root));
}

unittest // A step breaks it off, and so does an interrupt, which also locks it. Neither costs the use.
{
    foreach (interrupt; [false, true])
    {
        auto w = with_(melee, SpellId(91), melee);
        w.unit(one).body_.position.x = -10;
        w.unit(two).body_.position.x = 0;
        play(w, 20, use(one, lunge.value));
        assert(w.unit(one).isCasting);
        if (interrupt)
        {
            w.unit(two).body_.position.x = -8;
            play(w, 1, use(two, 57));
            w.unit(two).body_.position.x = 0;
            assert(whyNot(w, w.unit(one), lunge, two, false) == CastFailure.lockedOut);
        }
        else
            play(w, 1, order(one, Move(Vec3(0, 1, 0))));
        assert(!w.unit(one).isCasting && stored(w.unit(one), w.rules.spell(lunge)).count == 1);
    }
}

unittest // Break Free: out of a stun, for half of Strain, and whoever stands within 8 yards flies 8 more. Not without a stun's owner near, and not twice.
{
    foreach (gap; [3f, 8.1f])
    {
        auto w = duel(melee);
        w.unit(one).body_.position.x = -gap;
        trigger(w, w.unit(one), pin, two);
        assert(hasAura(w, w.unit(two), AuraKind.stun));
        assert(whyNot(w, w.unit(two), SpellId(69), one, false) == CastFailure.stunned);
        const before = w.unit(two).powers[Power.strain].whole;
        assert(before == 50);
        play(w, 1, use(two, breakFree.value), order(one, StopAttack()));
        assert(!hasAura(w, w.unit(two), AuraKind.stun) && !w.unit(two).powers[Power.strain].whole);
        assert(whyNot(w, w.unit(two), breakFree, one, false) == CastFailure.notEnoughPower);
        play(w, 30);
        assert(abs(w.unit(one).body_.position.x - (gap > 8 ? -gap : -gap - 8)) < 0.01f);
    }
}

unittest // The practice opponent frees itself, but only once it has had its 300 ms to notice.
{
    import engine.apps.studio.practice : Practice;
    import engine.apps.studio.tables : LookTables;
    import engine.assets.content : Content;
    import engine.core.random : Random;
    import engine.game.step : step;

    const looks = Content.named("../..", "free").load!LookTables;
    foreach (class_; [melee, caster])
    {
        auto w = duel(melee, 1, class_);
        foreach (ref row; looks.practice)
            if (row.class_ == class_)
            {
                auto bot = new Practice(row, looks.practiceMoves, w.rules, Random(3));
                foreach (_; 0 .. 5)
                    step(w, bot.think(w, two, one, true));
                foreach (ref unit; w.units)
                    unit.cooldowns ~= Cooldown(SpellId(62), w.now + Ticks(600));
                removeAuras(w, w.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == SpellId(62));
                trigger(w, w.unit(one), pin, two);
                int waited;
                while (hasAura(w, w.unit(two), AuraKind.stun))
                {
                    step(w, bot.think(w, two, one, true));
                    assert(++waited < 60);
                }
                assert(waited >= 18 && waited <= 20 && !w.unit(two).powers[Power.strain].whole);
            }
    }
}
