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
        lose(world, two, 13_477);   // half of 26,953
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
{
    auto world = empty(melee, 1, caster);
    assert(stock(world, one) == 0 && stock(world, two) == 0);
    lose(world, two, 6738);
    assert(stock(world, one) == 24 && stock(world, one, false) == 0);
    lose(world, two, 1);
    assert(stock(world, two) == 25 && stock(world, two, false) == 25);
    lose(world, two, 6737);
    lose(world, one, 14717); // 50% + 13,476 / 26,953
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
    assert(stock(world, one) == 0 && stock(world, two) == 100);
    assert(world.unit(one).powers[Power.growths].parts == growths);
    assert(world.unit(one).globalCooldownEnds == world.now + Ticks(90));
    assert(world.unit(one).auras.length == 2);
    assert(world.unit(one).auras[$-1].ends == world.now + Ticks(720));
    play(world, 1, order(one, CancelAura(transform)));
    const schools = Schools(School.physical);
    assert(damageDoneFactor(world.rules, world.unit(one), schools) == 1.3);
    assert(damageTakenFactor(world.rules, world.unit(one), schools) == 1.2);
    const before = world.unit(one).health;
    lose(world, one, 1000);
    assert(world.unit(one).health == before - 1200);
    assert(stock(world, one) == 4); // 1200 / 29,434
    play(world, 718);
    assert(damageDoneFactor(world.rules, world.unit(one), schools) == 1.3);
    play(world, 1);
    assert(damageDoneFactor(world.rules, world.unit(one), schools) == 1);
    assert(damageTakenFactor(world.rules, world.unit(one), schools) == 1);
}

unittest // Seed 1's critical Impale, with and without a full Harden. Only what gets through counts.
{
    foreach (shield; [false, true])
    {
        auto world = empty(melee);
        play(world, castSteps(world, one, SpellId(55)), use(one, 55));
        const hits = shield
            ? play(world, 1, use(two, 62), order(one, StopAttack()))
            : play(world, 1, order(one, StopAttack()));
        const impale = impaleHit(world, 737, true) - (shield ? hardenFull(world) : 0);
        assert(hits[0].spell == SpellId(55) && hits[0].amount == impale, text(hits));
        // Launch also starts an ordinary swing in reach.
        assert(hits.length == 2 && !hits[1].spell && hits[1].amount == 995, text(hits));
        assert(world.unit(two).health == 26953 - impale - 995);
        assert(stock(world, one) == (impale + 995) * 100 / 26953);
        // The shield's 5,700 count half.
        assert(stock(world, two) == ((impale + 995) * 100 + (shield ? hardenFull(world) * 50 : 0)) / 26953);
    }
}

unittest // What a shield takes counts half for its owner and not for the attacker. Excess damage gives nothing. Death clears stock.
{
    auto world = empty(melee);
    play(world, 1, use(two, 62));
    lose(world, two, hardenFull(world));
    assert(stock(world, one) == 0 && stock(world, two) == 10);     // 5,700 x 50 / 26,953 = 10.57
    world.unit(two).health = 300;
    lose(world, two, 4000);
    assert(stock(world, one) == 1 && stock(world, two) == 0);
}

unittest // A bleed applied while boosted retains its snapshot after both factors expire.
{
    import engine.apps.studio.test.tooltips : tipsOf;
    import std.algorithm : canFind;
    {
        auto world = empty(melee, 1, caster);
        auto tips = tipsOf(world);
        lose(world, one, 14717);
        lose(world, two, 13477);
        play(world, 1, use(one, 71));
        play(world, 420);
        play(world, 1, use(one, 54), order(one, StopAttack()));
        const actual = world.unit(two).auras[$-1];
        assert(actual.spell == SpellId(54));
        // (358 + 4677 x 0.06) x 1.3 = 830.21 per tick before defences.
        assert(tips.auraTooltip(world, actual).description.canFind("830 damage"));
        play(world, 359);
        const hits = play(world, 1);
        assert(hits.length == 1 && hits[0].periodic && hits[0].amount == 830);
        assert(tips.auraTooltip(world, world.unit(two).auras[$-1]).description.canFind("830 damage"));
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
            Hit hit = {source: one, target: world.units[i].id, amount: 5391, schools: Schools(School.nature)};
            apply(world, hit);
        }
        assert(stock(world, one) == 100);
        play(world, 1, use(one, 71));
        assert(stock(world, one) == 0 && world.unit(one).auras.length == 2);
        assert(world.unit(one).auras[$-1].ends == world.now + Ticks(720));
        play(world, 89);
    }
}
