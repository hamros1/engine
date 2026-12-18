/// Frozen targets, stacks, charges and what weapons set off. The numbers on the right were computed by hand.
module engine.game.test.talents;

import engine.game.auras;
import engine.game.defs;
import engine.game.events;
import engine.game.hit : rollSpell;
import engine.game.procs : handChance;
import engine.game.rules : Rules, RulesException;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import std.algorithm : filter, map;
import std.array : array;
import std.exception : assertThrown;
import std.math : isClose;

private const(Damaged)[] by(const GameEvent[] events, string name) @safe
{
    return events.only!Damaged.filter!(d => d.spell == spell(name)).array;
}

private bool within(double value, double low, double high) @safe
{
    return value >= cast(int) low && value <= high;
}

@safe unittest // frostbolt: both talents on its cast time, and more of the spell power
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    const events = play(world, 4000, use(first, "frostbolt", second));
    assert(events.only!CastStarted[0].castMs == 1856);      // (3000 - 500 - 200) / 1.2391
    // (799 to 861, 4 for the level, 95.7% of 2984) x 1.06 x 0.708925
    const hit = events.by("frostbolt");
    assert(hit.length == 1 && within(hit[0].amount, (803 + 2855.69) * 1.06 * 0.708925, (865 + 2855.69) * 1.06 * 0.708925));
}

@safe unittest // ice lance does three times as much to a frozen target
{
    foreach (frozen; [false, true])
    {
        auto world = duel(withoutLuck(), mage, rogue, 5);
        if (frozen)
            play(world, 1600, use(first, "frost_nova"));
        const hit = play(world, 500, use(first, "ice_lance", second)).by("ice_lance");
        const factor = 1.06 * 0.708925 * (frozen ? 3 : 1);  // 221 to 255, 2 for the level, 14.3% of 2984
        assert(hit.length == 1 && within(hit[0].amount, (223 + 426.712) * factor, (257 + 426.712) * factor));
    }
}

@safe unittest // 50% more critical hits against frozen targets
{
    auto tables = withoutLuck();
    foreach (ref row; tables.classStats)
        if (row.class_ == mage && row.stat == Stat.spellCrit)
            row.value = 46.95;      // 65% in all, and the target's resilience takes 14.55 of it
    auto world = duel(tables, mage, rogue, 5);
    int criticals(string name)
    {
        int count;
        foreach (_; 0 .. 1000)
            count += rollSpell(world, world.unit(first), world.unit(second), world.rules.spell(spell(name))) == Outcome.critical;
        return count;
    }
    const before = criticals("ice_lance");
    assert(before > 440 && before < 570);                   // 50.5%
    play(world, 50, use(first, "frost_nova"));
    assert(criticals("ice_lance") == 1000);
}

@safe unittest // frost critical hits add twice as much, others do not
{
    auto tables = withoutLuck();
    foreach (ref row; tables.classStats)
        if (row.class_ == mage && row.stat == Stat.spellCrit)
            row.value = 1000;
    auto world = duel(tables, mage, rogue, 15);
    const lance = play(world, 1500, use(first, "ice_lance", second)).by("ice_lance")[0];
    assert(lance.outcome == Outcome.critical);
    const frost = 1.06 * 2 * 0.679817 * 0.708925;
    assert(within(lance.amount, (223 + 426.712) * frost, (257 + 426.712) * frost));
    const blast = play(world, 100, use(first, "fire_blast", second)).by("fire_blast")[0];
    const fire = 1.5 * 0.679817 * 0.708925;                 // 925 to 1095, 42.9% of 2984
    assert(within(blast.amount, (925 + 1280.136) * fire, (1095 + 1280.136) * fire));
}

@safe unittest // each frost hit adds a stack, up to five, whoever casts it
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    foreach (i; 1 .. 8)
    {
        play(world, 1500, use(first, "ice_lance", second));
        const stacks = world.unit(second).auras.filter!(a => a.spell == spell("winters_chill_effect")).array;
        assert(stacks.length == 1 && stacks[0].stacks == (i < 5 ? i : 5));
        assert(stacks[0].effects[0].amount == stacks[0].stacks);
    }
    play(world, 15_100);
    assert(!hasAura(world, world.unit(second), AuraKind.modCritTaken));
}

@safe unittest // fingers of frost: the next two spells, and only they, find the target frozen
{
    auto world = duel(withoutLuck().always("fingers_of_frost"), mage, rogue, 20);
    play(world, 3000, use(first, "frostbolt", second));
    assert(hasAura(world, world.unit(first), AuraKind.treatsFrozen));
    int[] amounts;
    foreach (_; 0 .. 3)
        amounts ~= play(world, 1500, use(first, "ice_lance", second)).by("ice_lance")[0].amount;
    assert(amounts[0] > 1460 && amounts[1] > 1460 && amounts[2] < 520);
    assert(!hasAura(world, world.unit(first), AuraKind.treatsFrozen));
}

@safe unittest // wound poison follows a main hand hit, and marks the target for physical damage
{
    auto world = duel(withoutLuck().always("wound_poison"), rogue, mage, 3);
    const poison = play(world, 50, useOnly(first, "sinister_strike", second)).by("wound_poison_effect");
    // (231 + 4% of 4864.08) x 0.700651, and armour does not count
    assert(poison.length == 1 && poison[0].amount == cast(int)(425.5632 * 0.700651));
    assert(hasAura(world, world.unit(second), AuraKind.modDamageTakenPercent));
    auto clean = duel(withoutLuck(), rogue, mage, 3);
    play(clean, 50, useOnly(first, "sinister_strike", second));
    assert(!hasAura(clean, clean.unit(second), AuraKind.modDamageTakenPercent));
}

@safe unittest // how often: by the speed of the weapon, or a plain chance
{
    const rules = new Rules(baseline());
    const sword = rules.weapon(rogue, Hand.main)[0], dagger = rules.weapon(rogue, Hand.off)[0];
    assert(isClose(handChance(rules.procsOf(spell("wound_poison"))[0], sword), 92.863, 1e-4));  // 21.43 x 2.6 / 60
    assert(handChance(rules.procsOf(spell("crippling_poison"))[0], dagger) == 50);
}

@safe unittest // the off hand: its damage, its poison and its energy
{
    auto world = duel(withoutLuck().always("crippling_poison").always("combat_potency"), rogue, mage, 3);
    world.unit(first).powers[Power.energy].parts = 0;
    const events = play(world, 500, order(first, StartAttack(second)));
    const hits = events.only!Damaged;
    assert(hits.length == 2);
    // (245 to 456, 4864.08 / 14 x 1.4) x 0.5 x 1.5; armour 2326 / 17558.5 = 13.247%, resilience 0.700651
    const factor = 0.75 * 0.867529 * 0.700651;
    assert(within(hits[1].amount, (245 + 486.408) * factor, (456 + 486.408) * factor));
    assert(events.only!PowerGained.map!(p => p.amount).array == [15]);
    assert(strongest(world, world.unit(second), AuraKind.speedDown) == 70);
}

@safe unittest // rows that make no sense are refused
{
    void broken(scope void delegate(ref Tables) @safe change)
    {
        auto tables = baseline();
        change(tables);
        assertThrown!RulesException(new Rules(tables));
    }

    broken((ref Tables t) { t.procs[0].on = typeof(t.procs[0].on).init; });
    broken((ref Tables t) { t.procs[0].tags = null; });
    broken((ref Tables t) { t.procs[0].perMinute = 5; });
    broken((ref Tables t) {
        foreach (ref row; t.procs)
            if (row.fromTriggered)
                row.trigger = spell("wound_poison_effect");
    });
}
