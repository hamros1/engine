/// Things that happen between two players.
module engine.game.test.situations;

import engine.core.math : Vec3;
import engine.game.auras;
import engine.game.defs;
import engine.game.events;
import engine.game.movement : MoveLimits;
import engine.game.space : canSee, limitsOf;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import std.algorithm : canFind, map;
import std.math : PI;

@safe unittest // an interrupt stops the cast and locks its school, and only that
{
    auto world = duel(withoutLuck(), mage, rogue, 3);
    play(world, 1000, use(first, "fireball", second));
    auto events = play(world, 50, use(second, "kick", first));
    assert(events.only!CastStopped == [CastStopped(first, spell("fireball"), second)]);
    events = play(world, 4800, use(first, "fireball", second));
    assert(events.only!CastFailed[0].reason == CastFailure.lockedOut);
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastLaunched.length == 1);
    play(world, 1500);
    assert(play(world, 50, use(first, "fireball", second)).only!CastStarted.length == 1);
}

@safe unittest // moving stops a cast, and a moving unit cannot start one
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    play(world, 500, use(first, "fireball", second));
    auto events = play(world, 100, order(first, Move(Vec3(0, 1, 0), 0)));
    assert(events.only!CastStopped.length == 1 && !world.unit(first).isCasting);
    assert(play(world, 50, use(first, "fireball", second)).only!CastFailed[0].reason == CastFailure.moving);
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastLaunched.length == 1);
    const y = world.unit(first).body_.position.y;
    play(world, 1000);
    assert(world.unit(first).body_.position.y - y > 6.99 && world.unit(first).body_.position.y - y < 7.01);
}

@safe unittest // stealth: the opener needs it and ends it, and a stunned unit can do nothing
{
    auto world = duel(withoutLuck(), rogue, mage, 3);
    assert(play(world, 50, use(first, "cheap_shot", second)).only!CastFailed[0].reason == CastFailure.needsStealth);
    play(world, 50, use(first, "stealth"));
    assert(hasAura(world, world.unit(first), AuraKind.stealth));
    world.unit(second).body_.facing = 0;        // looks away
    assert(!canSee(world, world.unit(second), world.unit(first)));
    assert(play(world, 50, use(second, "fire_blast", first)).only!CastFailed[0].reason == CastFailure.cannotSee);
    play(world, 50, use(first, "cheap_shot", second));
    assert(!hasAura(world, world.unit(first), AuraKind.stealth));
    assert(world.unit(first).comboPoints == 2);
    assert(play(world, 50, use(second, "ice_barrier")).only!CastFailed[0].reason == CastFailure.stunned);
    assert(play(world, 50, use(first, "stealth")).only!CastFailed[0].reason == CastFailure.cooldown);
}

@safe unittest // vanish ends combat, roots and the enemy's cast
{
    auto world = duel(withoutLuck(), rogue, mage, 8);
    play(world, 50, use(second, "frost_nova"));
    assert(limitsOf(world, world.unit(first)).held && world.unit(first).inCombat);
    play(world, 1500, order(first, StartAttack(second)));
    play(world, 500, use(second, "frostbolt", first));
    assert(world.unit(second).isCasting);
    play(world, 50, use(first, "vanish"));
    assert(!world.unit(second).isCasting && !world.unit(first).inCombat && !world.unit(second).inCombat);
    assert(limitsOf(world, world.unit(first)) == MoveLimits.init);
    assert(!world.unit(first).attacking);
    assert(hasAura(world, world.unit(first), AuraKind.stealth));
}

@safe unittest // a shield takes the damage, and while it does, casts are not pushed back
{
    auto world = duel(withoutLuck(), mage, rogue, 3);
    play(world, 1600, use(first, "ice_barrier"));
    const health = world.unit(first).health;
    play(world, 17, use(first, "frostbolt", second));
    const ends = world.unit(first).cast_.ends;
    auto hit = play(world, 50, useOnly(second, "sinister_strike", first)).only!Damaged[0];
    assert(hit.amount == 0 && hit.absorbed > 0 && world.unit(first).health == health);
    assert(world.unit(first).cast_.ends == ends);
    removeAuras(world, world.unit(first), AuraEnd.removed, (const ref a) => a.spell == spell("ice_barrier"));
    play(world, 1000);
    play(world, 50, useOnly(second, "sinister_strike", first));
    assert((world.unit(first).cast_.ends - ends).count == 30);
}

@safe unittest // ice block frees from everything, stops everything, and can be left early
{
    auto world = duel(withoutLuck(), mage, rogue, 3);
    play(world, 1000, useOnly(second, "sinister_strike", first));
    play(world, 1000, useOnly(second, "rupture", first));
    assert(hasAura(world, world.unit(first), AuraKind.periodicDamage));
    play(world, 50, use(first, "ice_block"));
    assert(!hasAura(world, world.unit(first), AuraKind.periodicDamage));
    const health = world.unit(first).health;
    const events = play(world, 1000, use(second, "sinister_strike", first), order(second, StartAttack(first)));
    assert(world.unit(first).health == health && events.only!SpellLanded[0].outcome == Outcome.immune);
    assert(events.only!PowerGained.map!(p => p.amount).canFind(36));    // 80% of 45 comes back
    play(world, 50, order(first, CancelAura(spell("ice_block"))));
    assert(!hasAura(world, world.unit(first), AuraKind.stun));
}

@safe unittest // enough damage breaks a root
{
    auto world = duel(withoutLuck(), mage, rogue, 5);
    play(world, 1600, use(first, "frost_nova"));
    assert(hasAura(world, world.unit(second), AuraKind.root));
    assert(play(world, 50, use(first, "ice_lance", second)).length);
    play(world, 1500);
    assert(hasAura(world, world.unit(second), AuraKind.root));          // about 1500 of 2943
    const events = play(world, 1000, use(first, "fire_blast", second));
    assert(events.only!AuraRemoved.map!(a => a.reason).canFind(AuraEnd.broken));
}

@safe unittest // a button pressed a moment early still counts, much too early does not
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    play(world, 1000, use(first, "ice_lance", second));                  // the global cooldown is 1500 / 1.2391 = 1210 ms
    assert(play(world, 500, use(first, "ice_lance", second)).only!CastLaunched.length == 1);
    assert(play(world, 50, use(first, "ice_lance", second)).only!CastFailed[0].reason == CastFailure.globalCooldown);
}

@safe unittest // nonsense from a player changes nothing
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    play(world, 100, use(UnitId(99), "fireball", second), use(first, "fireball", UnitId(99)),
        use(first, "sinister_strike", second), use(first, "fireball", first), order(first, StartAttack(UnitId(0))),
        order(first, Move(Vec3(float.nan, 0, 0), 0)), order(first, Move(Vec3(1, 0, 0), float.infinity)),
        order(first, Move(Vec3(1e30, 1e30, 0), 0)));
    const unit = world.unit(first);
    assert(unit.body_.position == Vec3.init && unit.body_.facing == 0 && !unit.isCasting && !unit.attacking);
    play(world, 1000, order(first, Move(Vec3(50, 0, 0), 0)));
    assert(world.unit(first).body_.position.x < 7.01);
}

@safe unittest // a place that somebody has had before: only the present id is anybody, and a spell at the old one finds nobody
{
    auto world = duel(withoutLuck(), mage, rogue, 20);
    const later = unitId(2, 1);
    world.units[1].id = later;
    foreach (ref aura; world.units[1].auras)
        aura.caster = later;
    assert(later.value == 65_538 && world.exists(later) && !world.exists(second) && !world.exists(UnitId(3)) && !world.exists(UnitId.init));
    assert(world.at(2) == later && world.at(1) == first && !world.at(0) && !world.at(3));
    assert(play(world, 50, use(first, "fireball", second)).only!CastFailed[0].reason == CastFailure.noTarget);
    play(world, 6000, use(first, "fireball", later));
    assert(world.unit(later).health < world.unit(later).stat(Stat.maxHealth));
}

@safe unittest // an ability begins the auto attack, and each blow says which hand struck. The sword takes 2.6 s, the dagger 1.4 s
{
    auto world = duel(withoutLuck(), rogue, mage, 3);
    assert(play(world, 3000).only!Damaged.length == 0);
    const events = play(world, 2000, use(first, "sinister_strike", second)).only!Damaged;
    assert(world.unit(first).attacking == second);
    size_t[2] blows;
    foreach (ref blow; events)
        if (!blow.spell)
            blows[blow.hand]++;
    assert(blows[Hand.main] == 1 && blows[Hand.off] == 2);      // both were ready, so they strike at once and go on
}

@safe unittest // a hit during a cast: it begins again at most, whatever the hit would add
{
    auto tables = withoutLuck();
    foreach (ref effect; tables.effects)
        if (effect.property == SpellProperty.pushback)
            effect.min = effect.max = 0;                    // without the talent that protects it
    auto world = duel(tables, mage, rogue, 3);
    const begun = play(world, 200, use(first, "frostbolt", second)).only!CastStarted[0];
    const events = play(world, 5000, order(second, StartAttack(first)));
    const delays = events.only!CastDelayed;
    // the sword strikes 200 ms after the beginning and the dagger 200 ms after the sword: each time less than the 500 that a hit takes
    assert(delays.length == 2 && delays[0] == CastDelayed(first, begun.spell, 200) && delays[1] == delays[0]);
    assert(begun.castMs > 1000 && events.only!CastLaunched.length == 1);
}
