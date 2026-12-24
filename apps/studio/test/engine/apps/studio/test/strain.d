/// Real health pools and kit rows. Fixed damage inputs isolate the accounting
/// from the armour, attack table and independent checks of real attacks below.
module engine.apps.studio.test.strain;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps, hardenFull, impaleHit;
import engine.core.time : Ticks;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.modifiers : damageDoneFactor, damageTakenFactor;
import engine.game.powers : secondaryOf;
import engine.game.step : CancelAura, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.math : isClose;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum transform = SpellId(71);

/// Without the points that a round begins with.
private World empty(ClassId who, ulong seed = 1, ClassId against = caster)
{
    auto world = duel(who, seed, against);
    foreach (ref unit; world.units)
        unit.powers[Power.strain] = PowerPool.init;
    return world;
}

unittest // A round begins at 50 for both, and everybody can see it.
{
    foreach (who; [melee, caster])
    {
        auto world = duel(who, 1, caster);
        foreach (unit; [one, two])
            assert(stock(world, unit) == 50 && stock(world, unit, false) == 50);
        lose(world, two, 240_000);   // 53% of 450,000, and 6% less with a Spirit of 4
        assert(stock(world, one) == 100 && stock(world, two) == 100);
    }
}

private void lose(World world, UnitId victim, int amount)
{
    Hit hit = {source: victim == one ? two : one, target: victim, amount: amount, schools: Schools(School.nature)};
    apply(world, hit);
}

private int stock(World world, UnitId who, bool owner = true)
{
    return secondaryOf(world, world.unit(who), owner);
}

unittest // Whole points for the owner, reached quarters for others. A single point of damage can cross a threshold.
// With a Spirit of 4 a point comes from 450,000 / 94 = 4,787.2 damage on the caster, and from 5,106.4 on the melee.
{
    auto world = empty(melee, 1, caster);
    assert(stock(world, one) == 0 && stock(world, two) == 0);
    lose(world, two, 119_680);   // 24.99993
    assert(stock(world, one) == 24 && stock(world, one, false) == 0);
    lose(world, two, 1);
    assert(stock(world, two) == 25 && stock(world, two, false) == 25);
    lose(world, two, 119_680);
    lose(world, one, 255_319);  // 49.99985 + 49.99997
    assert(stock(world, one) == 99 && stock(world, two, false) == 75);
    assert(whyNot(world, world.unit(one), transform, UnitId.init, false) == CastFailure.notEnoughPower);
    play(world, 1, use(one, 71));
    assert(stock(world, one) == 99);
    lose(world, two, 1);
    assert(stock(world, one) == 100 && stock(world, two) == 100);
    assert(stock(world, one, false) == 100);
    assert(whyNot(world, world.unit(two), transform, one, false) == CastFailure.unknownSpell);
    const growths = world.unit(one).powers[Power.growths].parts;
    play(world, 1, use(one, 71), use(one, 71));
    assert(stock(world, one) == 99 && stock(world, two) == 100);         // it does not take the 100, it burns them: 10 a second
    assert(world.unit(one).powers[Power.growths].parts == growths);
    assert(world.unit(one).globalCooldownEnds == world.now + Ticks(90));
    assert(world.unit(one).auras.length == 2);
    assert(world.unit(one).auras[$-1].ends == world.now + Ticks(1200));
    play(world, 1, order(one, CancelAura(transform)));
    const schools = Schools(School.physical);
    assert(isClose(damageDoneFactor(world.rules, world.unit(one), schools), 1.5 * 1.04));
    assert(damageTakenFactor(world.rules, world.unit(one), schools) == 1.2);
    const before = world.unit(one).health;
    lose(world, one, 10_000);
    assert(world.unit(one).health == before - 12_000);
    assert(stock(world, one) == 99); // wounds feed nothing meanwhile
    play(world, 592);
    assert(isClose(damageDoneFactor(world.rules, world.unit(one), schools), 1.5 * 1.04));
    play(world, 1);
    assert(isClose(damageDoneFactor(world.rules, world.unit(one), schools), 1.04));
    assert(damageTakenFactor(world.rules, world.unit(one), schools) == 1);
}

unittest // Seed 1's critical Impale, with and without a full Harden. Only what gets through counts.
{
    foreach (shield; [false, true])
    {
        auto world = empty(melee);
        world.unit(two).powers[Power.growths].parts = powerUnit;        // one, and a second one half way: 14,500
        play(world, castSteps(world, one, SpellId(55)), use(one, 55));
        const held = shield ? 14_500 : 0;
        const hits = shield
            ? play(world, 1, use(two, 62), order(one, StopAttack()))
            : play(world, 1, order(one, StopAttack()));
        const impale = impaleHit(world) - held;
        assert(hits[0].spell == SpellId(55) && hits[0].amount == impale, text(hits));
        // Launch also starts an ordinary swing in reach.
        assert(hits.length == 2 && !hits[1].spell && hits[1].amount == 4992, text(hits));
        assert(world.unit(two).health == 450_000 - impale - 4992);
        assert(stock(world, one) == (impale + 4992) * 94 / 450_000);
        // What the shield takes counts half.
        assert(stock(world, two) == ((impale + 4992) * 94 + held * 47) / 450_000);
    }
}

unittest // What a shield takes counts half for its owner and not for the attacker. Excess damage gives nothing. Death clears stock.
{
    auto world = empty(melee);
    play(world, 1, use(two, 62));
    lose(world, two, hardenFull(world));
    assert(stock(world, one) == 0 && stock(world, two) == 6);      // 58,000 x 47 / 450,000 = 6.06
    world.unit(two).health = 5000;
    lose(world, two, 12_000);       // 5,000 x 94 / 450,000 = 1.04, and 12,000 would be 2.5
    assert(stock(world, one) == 1 && stock(world, two) == 0);
}

unittest // A bleed applied while boosted retains its snapshot after both factors expire.
{
    import engine.apps.studio.test.tooltips : tipsOf;
    import std.algorithm : canFind;
    {
        auto world = empty(melee, 1, caster);
        auto tips = tipsOf(world);
        lose(world, one, 255_320);      // 50.0
        lose(world, two, 240_000);      // 50.1
        play(world, 1, use(one, 71));
        play(world, 420);
        assert(stock(world, one) == 29);
        play(world, 1, use(one, 54), order(one, StopAttack()));
        const actual = world.unit(two).auras[$-1];
        assert(actual.spell == SpellId(54));
        // 5,200 x 1.04 x 1.5 = 8,112 a tick.
        assert(tips.auraTooltip(world, actual).description.canFind("8,112 damage"));
        play(world, 359);
        const hits = play(world, 1);
        assert(hits.length == 1 && hits[0].periodic && hits[0].amount == 8112);
        assert(tips.auraTooltip(world, world.unit(two).auras[$-1]).description.canFind("8,112 damage"));
    }
}

unittest // Five opponents losing just over a fifth each can fund a full repeat.
{
    auto world = empty(melee);
    foreach (i; 0 .. 4)
        world.spawn(caster, 80, 1, world.unit(two).body_);
    foreach (round; 0 .. 2)
    {
        foreach (i; 1 .. 6)
        {
            Hit hit = {source: one, target: world.units[i].id, amount: 95_850, schools: Schools(School.nature)};
            apply(world, hit);
        }
        assert(stock(world, one) == 100);
        play(world, 1, use(one, 71));
        assert(stock(world, one) == 99 && world.unit(one).auras.length == 2);
        assert(world.unit(one).auras[$-1].ends == world.now + Ticks(1200));
        play(world, 600);        // hungry, so all of it burns away in ten seconds
        assert(stock(world, one) == 0 && world.unit(one).auras.length == 1);
        world.unit(one).cooldowns = null;       // 60 s
    }
}
