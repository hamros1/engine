/// Units that come while the game runs, leave it, and are brought back to life. Steps are worked out by hand.
module engine.game.test.presence;

import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : all, any, canFind, filter;
import std.array : array;
import std.conv : text;
import std.math : isClose;

/// Somebody far away for each side, so that the match goes on without the other two. They are 3 and 4.
private World withBystanders(Tables tables, ClassId a, ClassId b, float yards) @safe
{
    auto world = duel(tables, a, b, yards);
    foreach (ubyte side; 0 .. 2)
        world.spawn(mage, 80, side, Body(Vec3(0, 150 + side, 0), 0));
    return world;
}

private GameEvent[] steps(World world, int count) @safe
{
    GameEvent[] all;
    foreach (_; 0 .. count)
        all ~= step(world, null).dup;
    return all;
}

@safe unittest // a place rests for 30 s, 1,800 steps. Then it has another life, and the old id is nobody
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    UnitId spawn() => world.spawn(rogue, 80, 1, Body(Vec3(50, 0, 0), 0));
    steps(world, 10);
    world.leave(second);
    assert(!world.exists(second) && !world.at(2) && !world.unit(second).alive);
    assert(spawn() == UnitId(3));
    steps(world, 1799);
    assert(spawn() == UnitId(4));
    steps(world, 1);
    const later = spawn();
    assert(later == UnitId(65_538) && later.place == 2 && world.units.length == 4);
    assert(!world.exists(second) && world.exists(later) && world.at(2) == later);
    assert(world.unit(later).health == world.unit(UnitId(3)).health && world.unit(later).auras.length == world.unit(UnitId(3)).auras.length);
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastFailed[0].reason == CastFailure.noTarget);
}

@safe unittest // the last life of a place is the last
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    const last = unitId(2, lastLife);
    world.units[1].id = last;
    foreach (ref aura; world.units[1].auras)
        aura.caster = last;
    world.leave(last);
    world.spawn(rogue, 80, 1, Body(Vec3(50, 0, 0), 0));
    steps(world, 1800);
    assert(world.spawn(rogue, 80, 1, Body(Vec3(50, 0, 0), 0)) == UnitId(4));
}

@safe unittest // a missile: 28 yards at 28 yards a second are 60 steps. Whoever of the two leaves in between, it hits nobody
{
    foreach (leaver; [UnitId.init, first, second])
    {
        auto world = withBystanders(withoutLuck(), mage, rogue, 28);
        step(world, [use(first, "frostbolt", second)]);
        while (!world.projectiles.length)
            step(world, null);
        assert((world.projectiles[0].arrives - world.now).count == 60);
        steps(world, 30);
        if (leaver)
            world.leave(leaver);
        const events = steps(world, 60);
        assert(events.only!SpellLanded.any!(hit => hit.spell == spell("frostbolt")) == !leaver && !world.projectiles.length);
        assert(!events.only!UnitDied.length);
    }
}

@safe unittest // Rupture with five points: 16 s and 8 ticks. Its caster leaves after the third, and five more come, all the same
{
    auto world = withBystanders(withoutLuck(), rogue, mage, 3);
    world.unit(first).comboTarget = second;
    world.unit(first).comboPoints = 5;
    play(world, 50, useOnly(first, "rupture", second));
    Damaged[] before;
    while (before.length < 3)
        before ~= step(world, null).only!Damaged;
    assert(world.unit(first).inCombat && world.unit(second).inCombat);
    world.leave(first);
    assert(!world.unit(first).inCombat && !world.unit(second).inCombat);
    const events = steps(world, 1200);
    const after = events.only!Damaged;
    assert(after.length == 5 && after.all!((ref hit) => hit == before[0]) && before[2] == before[0], text(after));
    assert(!events.only!PowerGained.any!(gain => gain.unit == first) && !world.unit(second).inCombat);
    assert(!world.unit(second).auras.any!(aura => aura.caster == first));
}

@safe unittest // a place is not given while an aura names who had it: 100 steps longer than the rest, here. In the first step after it, it is
{
    auto world = withBystanders(withoutLuck(), mage, rogue, 10);
    step(world, [use(first, "frostbolt", second)]);
    while (!world.unit(second).auras.any!(aura => aura.spell == spell("frostbolt")))
        step(world, null);
    world.leave(first);
    foreach (ref aura; world.unit(second).auras)
        if (aura.caster == first)
            aura.ends = world.now + Ticks(1900);
    steps(world, 1899);
    assert(world.spawn(mage, 80, 0, Body(Vec3(0, 50, 0), 0)) == UnitId(5));
    steps(world, 1);
    assert(world.spawn(mage, 80, 0, Body(Vec3(0, 50, 0), 0)) == unitId(1, 1));
}

@safe unittest // a cast and a waiting press at somebody who leaves are over, and the next step says so once
{
    auto world = withBystanders(withoutLuck(), mage, rogue, 10);
    play(world, 1000, use(first, "fireball", second));
    world.unit(first).queued = Cast(spell("ice_lance"), second);
    assert(world.unit(first).isCasting);
    world.leave(second);
    assert(!world.unit(first).isCasting && !world.unit(first).queued.spell);
    const heard = steps(world, 1);
    assert(heard.only!CastStopped == [CastStopped(first, spell("fireball"), first)] && !heard.only!CastFailed.length);
    assert(!steps(world, 1).only!CastStopped.length);
}

@safe unittest // so are an attack and the points against them
{
    auto world = withBystanders(withoutLuck(), mage, rogue, 3);
    play(world, 50, use(second, "sinister_strike", first), order(second, StartAttack(first)));
    assert(world.unit(second).comboPoints && world.unit(second).comboTarget == first && world.unit(second).attacking == first);
    world.leave(first);
    assert(!world.unit(second).comboPoints && !world.unit(second).comboTarget && !world.unit(second).attacking);
    assert(!steps(world, 300).only!Damaged.length);
}

@safe unittest // two against each other, and one leaves for good: the other has won, and nobody has died
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    steps(world, 10);
    world.leave(second);
    const events = steps(world, 1);
    assert(world.ended && events.only!MatchEnded == [MatchEnded(0, false)] && !events.only!UnitDied.length);
}

@safe unittest // somebody comes into a fight: whole and with the passives of the class, and the match goes on after the other one of that side is dead
{
    auto world = duel(withoutLuck(), mage, rogue, 10);
    play(world, 4000, use(first, "fireball", second));
    const whole = duel(withoutLuck(), mage, rogue, 10).unit(second).health;
    assert(world.unit(second).health < whole);
    const third = world.spawn(rogue, 80, 1, Body(Vec3(15, 0, 0), 0));
    assert(world.unit(third).health == whole && world.unit(third).powers[Power.energy].whole == 100);
    Hit hit = {source: first, target: second, schools: Schools(School.fire), amount: 1e6};
    apply(world, hit);
    assert(!world.unit(second).alive && !steps(world, 10).only!MatchEnded.length);
    assert(play(world, 50, use(first, "ice_lance", third)).only!CastLaunched.length == 1);
}

@safe unittest // back to life: the same id with all health and mana. The missile from before hits nobody, and a cooldown of 30 s goes on
{
    auto world = withBystanders(withoutLuck(), mage, mage, 28);
    play(world, 1600, use(second, "ice_barrier"));
    step(world, [use(first, "frostbolt", second)]);
    while (!world.projectiles.length)
        step(world, null);
    const free = world.unit(second).cooldowns.filter!(entry => entry.spell == spell("ice_barrier")).front.ends;
    world.unit(second).body_.travel.serial = 7;
    world.unit(second).powers[Power.mana].parts = 0;
    Hit hit = {source: first, target: second, schools: Schools(School.fire), amount: 1e6};
    apply(world, hit);
    assert(!world.unit(second).alive);
    steps(world, 30);

    const place = Vec3(20, 5, 0);
    world.restore(second, Body(place, 1));
    const unit = &world.unit(second);
    assert(world.exists(second) && unit.id == second && unit.alive && unit.body_.position == place && unit.body_.travel.serial == 7);
    assert(unit.health == cast(int) unit.stat(Stat.maxHealth) && unit.powers[Power.mana].whole == cast(int) unit.stat(Stat.maxMana));
    assert(unit.auras.all!((ref const aura) => world.rules.isPassive(aura.spell)) && unit.auras.length == world.unit(UnitId(4)).auras.length);
    assert(whyNot(world, *unit, spell("ice_barrier"), UnitId.init, false) == CastFailure.cooldown);
    const events = steps(world, 120);
    assert(!events.only!SpellLanded.length && world.unit(second).health == cast(int) world.unit(second).stat(Stat.maxHealth));
    assert(world.unit(second).cooldowns.canFind!(entry => entry.ends == free));
}

@safe unittest // Passives that a mage is given, both the rogue's own: Lightning Reflexes is 6% dodge, Malice 5% critical hits. They stay when it is brought back, each once
{
    auto world = withBystanders(baseline(), mage, rogue, 20);
    const reflexes = spell("lightning_reflexes"), malice = spell("malice");
    size_t count(UnitId who, SpellId of) => world.unit(who).auras.filter!(aura => aura.spell == of).array.length;
    double more(UnitId who, Stat stat) => world.unit(who).stat(stat) - world.unit(first).stat(stat);
    const who = world.spawn(mage, 80, 0, Body(Vec3(0, 100, 0), 0), [reflexes]);
    assert(count(who, reflexes) == 1 && !count(first, reflexes) && isClose(more(who, Stat.dodge), 6, 1e-9) && !more(who, Stat.meleeCrit));
    world.restore(who, Body(Vec3(0, 100, 0), 0));
    assert(count(who, reflexes) == 1 && isClose(more(who, Stat.dodge), 6, 1e-9));
    world.restore(who, Body(Vec3(0, 100, 0), 0), [malice, reflexes]);
    world.restore(who, Body(Vec3(0, 100, 0), 0));
    assert(count(who, reflexes) == 1 && count(who, malice) == 1);
    assert(isClose(more(who, Stat.dodge), 6, 1e-9) && isClose(more(who, Stat.meleeCrit), 5, 1e-9));
    assert(world.unit(who).auras.length == world.unit(first).auras.length + 2);
}

@safe unittest // Given twice, or given what the class has already: once
{
    auto world = withBystanders(baseline(), mage, rogue, 20);
    const malice = spell("malice");
    size_t count(UnitId who) => world.unit(who).auras.filter!(aura => aura.spell == malice).array.length;
    const place = Body(Vec3(0, 100, 0), 0);
    const one = world.spawn(mage, 80, 0, place, [malice, malice]), other = world.spawn(rogue, 80, 0, place, [malice]);
    assert(count(one) == 1 && count(other) == 1);
    world.restore(one, place, [malice, malice]);
    world.restore(other, place, [malice]);
    assert(count(one) == 1 && count(other) == 1);
}

@safe unittest // In force before the health is filled. No passive in the rows changes health, so Malice gives 1,000 of it here instead of its 5%
{
    auto tables = baseline();
    foreach (ref row; tables.effects)
        if (row.spell == spell("malice"))
        {
            row.stat = Stat.maxHealth;
            row.min = row.max = 1000;
        }
    auto world = withBystanders(tables, mage, rogue, 20);
    const plain = world.unit(first).health;
    const who = world.spawn(mage, 80, 0, Body(Vec3(0, 100, 0), 0), [spell("malice")]);
    assert(world.unit(who).health == plain + 1000);
    world.unit(who).health = 1;
    world.restore(who, Body(Vec3(0, 100, 0), 0));
    assert(world.unit(who).health == plain + 1000);
}
