/// Worked examples: the numbers on the right were computed by hand from the data.
module engine.game.test.numbers;

import engine.core.random : Random;
import engine.core.time : fromMs, Ticks;
import engine.game.auras;
import engine.game.damage : Hit, resolve;
import engine.game.defs;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.stats : computeStats;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import std.algorithm : all, map, sum;
import std.math : isClose;

@safe unittest // stats
{
    auto world = duel(baseline(), rogue, mage, 10);
    const d = world.unit(first), a = world.unit(second);
    assert(d.stat(Stat.maxHealth) == 7604 + 20 + (109 + 1300 - 20) * 10);
    assert(a.stat(Stat.maxHealth) == 6963 + 20 + (59 + 1300 - 20) * 10);
    assert(a.stat(Stat.maxMana) == 3268 + 20 + (181 + 800 - 20) * 15);
    assert(d.stat(Stat.maxMana) == 0);
    assert(d.stat(Stat.attackPower) == 2 * 80 - 20 + 113 + 189 + 1100 + 1400);
    assert(d.stat(Stat.armour) == 4200 + 2 * (189 + 1100));
    assert(isClose(d.stat(Stat.meleeCrit), -0.295 + 1289 * 0.012 + 500 / 45.906 + 5, 1e-5));
    assert(isClose(a.stat(Stat.castSpeed), 100 + 300 / 32.79, 1e-5));
    assert(isClose(a.stat(Stat.spellHit), 3 + 80 / 26.232, 1e-5));
    // 1100 bonus agility are 22.957 before diminishing: 145.56 x 22.957 / (22.957 + 145.56 x 0.988) = 20.039
    assert(isClose(d.stat(Stat.dodge), 2.0957 + 189 * 0.02087 + 20.039, 1e-3));
    assert(d.health == d.stat(Stat.maxHealth) && d.powers[Power.energy].whole == 100);
}

@safe unittest // stats do not depend on the order of the auras
{
    auto world = duel(baseline(), rogue, rogue, 10);
    auto unit = world.unit(first);
    foreach (name; ["evasion", "slice_and_dice", "icy_veins"])
        foreach (i; 0 .. 3)
        {
            Aura aura = {id: 100 + i, spell: spell(name)};
            foreach (ref effect; world.rules.effectsOf(aura.spell))
                aura.effects ~= AuraEffect(effect.id, effect.min + i * 0.1);
            unit.auras ~= aura;
        }
    const expected = computeStats(world.rules, unit);
    auto random = Random(7);
    foreach (_; 0 .. 200)
    {
        foreach_reverse (i; 1 .. unit.auras.length)
        {
            const j = random.below(cast(uint) i + 1);
            auto kept = unit.auras[i];
            unit.auras[i] = unit.auras[j];
            unit.auras[j] = kept;
        }
        assert(computeStats(world.rules, unit) == expected);
    }
}

@safe unittest // the order of armour, critical hits and resilience
{
    auto world = duel(baseline(), rogue, rogue, 3);
    Hit hit = {source: first, target: second, schools: Schools(School.physical), defense: Defense.melee, amount: 1000};
    // armour 6778 / (6778 + 15232.5) = 30.794%; resilience 800 / 94.2712 = 8.4862%, twice that less damage
    assert(resolve(world, hit) == cast(int)(1000 * 0.69206 * 0.830276));
    hit.outcome = Outcome.critical;
    // 8.4862 x 2.2 = 18.67% less from a critical hit, which is 2 x 0.8133
    assert(resolve(world, hit) == cast(int)(1000 * 0.69206 * 2 * 0.813304 * 0.830276));
    hit.defense = Defense.magic;
    hit.schools = Schools(School.fire);
    assert(resolve(world, hit) == cast(int)(1000 * 1.5 * 0.813304 * 0.830276));
}

@safe unittest // a fireball: time, flight, damage, mana, then its burn
{
    auto world = duel(withoutLuck(), mage, rogue, 30);
    const mana = world.unit(first).powers[Power.mana].whole;
    auto events = play(world, 2700, use(first, "fireball", second));
    assert(events.only!CastStarted[0].castMs == 2748);  // (3500 - 500) / 1.09149
    assert(events.only!CastLaunched.length == 0);
    assert(world.unit(first).powers[Power.mana].whole == mana);
    events = play(world, 100);
    assert(events.only!CastLaunched.length == 1 && events.only!Damaged.length == 0);
    assert(world.unit(first).powers[Power.mana].whole == mana - 601);  // 19% of 3268 = 620, less 3%
    events = play(world, 1250);     // 30 yards at 24 a second
    const damaged = events.only!Damaged;
    assert(damaged.length == 1);
    const low = cast(int)((888 + 10 + 2200) * 0.830276), high = cast(int)((1132 + 10 + 2200) * 0.830276);
    assert(damaged[0].amount >= low && damaged[0].amount <= high);
    const burn = play(world, 9000).only!Damaged;
    assert(burn.length == 4 && burn.all!(d => d.periodic && d.amount == 24));    // 29 x 0.83
    assert(!hasAura(world, world.unit(second), AuraKind.periodicDamage));
}

@safe unittest // combo points and finishers
{
    auto world = duel(withoutLuck(), rogue, mage, 3);
    auto events = play(world, 1000, use(first, "sinister_strike", second));
    assert(world.unit(first).comboPoints == 1 && world.unit(first).powers[Power.energy].whole == 65);
    play(world, 1000, use(first, "sinister_strike", second));
    assert(world.unit(first).comboPoints == 2);
    events = play(world, 10_050, use(first, "rupture", second));
    const ticks = events.only!Damaged;
    // 10 s with two points. Each tick: (127 + 36 + 2942 x 0.12 / 5) x 0.8303, and armour does not count
    assert(ticks.length == 5 && ticks.all!(d => d.periodic && d.amount == cast(int)((163 + 2942 * 0.12 / 5) * 0.830276)));
    assert(world.unit(first).comboPoints <= 1);         // 1 when ruthlessness gave one back
    world.unit(first).comboPoints = 0;
    events = play(world, 100, use(first, "eviscerate", second));
    assert(events.only!CastFailed[0].reason == CastFailure.needsComboPoints);
}

@safe unittest // energy comes back at 10 a second, mana from spirit only after a pause
{
    auto world = duel(withoutLuck(), rogue, mage, 3);
    play(world, 17, use(first, "sinister_strike", second));
    const energy = world.unit(first).powers[Power.energy].parts;
    play(world, 1000);
    assert(world.unit(first).powers[Power.energy].parts == energy + 10 * powerUnit);

    auto quiet = duel(withoutLuck(), mage, rogue, 25);
    play(quiet, 17, use(first, "ice_lance", second));
    const mana = quiet.unit(first).powers[Power.mana].parts;
    play(quiet, 4900);
    assert(quiet.unit(first).powers[Power.mana].parts == mana);
    play(quiet, 1100);
    // sqrt(981) x 379 x 0.003345 = 39.7 a second
    assert(quiet.unit(first).powers[Power.mana].whole - mana / powerUnit >= 38);
}

@safe unittest // auto attacks keep their rhythm
{
    auto world = duel(withoutLuck(), rogue, mage, 3);
    auto events = play(world, 10_000, order(first, StartAttack(second)));
    // 2.6 s and 1.4 s, 6.1% faster: one at the start, then one every 2.4505 s and every 1.3195 s
    assert(world.unit(second).alive);
    assert(events.only!Damaged.length == 1 + 4 + 1 + 7);
}

@safe unittest // each use of the same kind of control is shorter
{
    auto world = duel(withoutLuck(), mage, rogue, 5);
    const root = world.rules.spell(spell("frost_nova"));
    AuraEffect[] effects = [AuraEffect(world.rules.effectsOf(root.id)[1].id)];
    long[] lengths;
    foreach (_; 0 .. 4)
    {
        applyAura(world, first, world.unit(second), root, effects.dup, 0);
        const auras = world.unit(second).auras;
        lengths ~= hasAura(world, world.unit(second), AuraKind.root) ? (auras[$ - 1].ends - world.now).count : 0;
        removeAuras(world, world.unit(second), AuraEnd.removed, (const ref a) => a.spell == root.id);
    }
    assert(lengths == [480, 240, 120, 0]);
    play(world, 14_900);
    applyAura(world, first, world.unit(second), root, effects.dup, 0);
    assert(!hasAura(world, world.unit(second), AuraKind.root));
    play(world, 200);
    applyAura(world, first, world.unit(second), root, effects.dup, 0);
    assert(hasAura(world, world.unit(second), AuraKind.root));
}
