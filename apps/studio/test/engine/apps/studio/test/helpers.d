/// What the two healers and the psychic's support got on 23 December 2026, on the real rows. Worked out by hand: a Force of 4 takes 4% off.
module engine.apps.studio.test.helpers;

import engine.apps.studio.test.livingweapon : order, use;
import engine.apps.studio.test.rows : castSteps, even;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.space : isClear;
import engine.game.step : ChooseTalent, Command, step, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum feeder = ClassId(6), melee = ClassId(3), mender = ClassId(11), support = ClassId(12);
private enum me = UnitId(1), friend = UnitId(2), enemy = UnitId(3);
private enum pin = SpellId(61), shard = SpellId(65), thread = SpellId(109), mark = SpellId(129), detonate = SpellId(140), grip = SpellId(151), throw_ = SpellId(149),
    mend = SpellId(158), ward = SpellId(159), dome = SpellId(168), soulThread = SpellId(313), reversed = SpellId(299), reversedDetonate = SpellId(300),
    offeredArm = SpellId(314), feeding = SpellId(315), feedingShot = SpellId(316), heart = SpellId(317), beat = SpellId(318), reject = SpellId(319),
    slam = SpellId(332), throwAgain = SpellId(333), shutOut = SpellId(334), shutOutDome = SpellId(335);

/// The helper, a melee three yards beside, and an enemy ten yards away, who all stand still. With this talent in force.
private World team(ClassId first, SpellId talent = SpellId.init)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 3);
    w.spawn(first, 80, 0, Body(Vec3(-5, -3, 0), 0));
    w.spawn(melee, 80, 0, Body(Vec3(-2, -3, 0), 0));
    w.spawn(melee, 80, 1, Body(Vec3(5, -3, 0), PI));
    if (talent)
    {
        w.now = Tick(2400);
        foreach (ref row; rules.tables.talents)
            if (row.class_ == first && row.spell == talent)
                step(w, [order(me, ChooseTalent(row.id))]);
        assert(w.unit(me).talents.length == 1);
        w.unit(me).uses = null;
    }
    return w;
}

private int most(World w, UnitId who) => cast(int) w.unit(who).stat(Stat.maxHealth);
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private Command on(UnitId whom, SpellId spell) => order(me, UseSpell(spell, whom));

private struct Seen
{
    Healed[] heals;
    Damaged[] hits;
}

private Seen run(World w, int steps, Command[] commands...)
{
    Seen all;
    foreach (_; 0 .. steps)
    {
        step(w, commands);
        commands = null;
        foreach (ref event; w.events)
            event.match!((const Healed h) { all.heals ~= h; }, (const Damaged d) { all.hits ~= d; }, (const _) {});
    }
    return all;
}

unittest // Offered Arm: a fifth of 480,000 is 96,000. It heals 50,000 x 0.96, and twice that through the Thread, which stays. Never the last of it.
{
    foreach (tied; [false, true])
    {
        auto w = team(feeder);
        w.unit(friend).health = 100_000;
        if (tied)
            trigger(w, w.unit(me), thread, friend);
        const before = w.unit(me).health;
        const seen = run(w, castSteps(w, me, offeredArm) + 2, on(friend, offeredArm)).heals.filter!(h => h.spell == offeredArm).array;
        assert(seen.length == 1 && seen[0].amount == (tied ? 96_000 : 48_000), text(seen));
        assert(before - w.unit(me).health == 96_000 && has(w, friend, thread) == tied, text(tied, " ", before - w.unit(me).health));
    }
    auto w = team(feeder);
    w.unit(me).health = 50_000;
    w.unit(friend).health = 100_000;
    run(w, castSteps(w, me, offeredArm) + 2, on(friend, offeredArm));
    assert(w.unit(me).alive && w.unit(me).health == 1);
    assert(whyNot(w, w.unit(me), offeredArm, me, false) != CastFailure.none);       // not for oneself
}

unittest // Feeding Shard: 16,000 x 0.96 is 15,360, and half of it heals the friend on the Thread. Nobody without one.
{
    foreach (tied; [false, true])
    foreach (hidden; [false, true])         // behind the pillar: the Thread has its own limit
    {
        auto w = team(feeder, feeding);
        if (hidden)
        {
            w.unit(me).body_.position = Vec3(-12, 6, 0);
            w.unit(friend).body_.position = Vec3(0, 6, 0);
            w.unit(enemy).body_.position = Vec3(-12, -4, 0);
            w.unit(me).body_.facing = -PI / 2;
            assert(!isClear(w, w.unit(me), w.unit(friend)) && isClear(w, w.unit(me), w.unit(enemy)));
        }
        assert(current(w, w.unit(me), shard) == feedingShot);
        w.unit(friend).health = 100_000;
        if (tied)
            trigger(w, w.unit(me), thread, friend);
        const seen = run(w, 50, on(enemy, shard));
        assert(seen.hits.count!(h => h.spell == feedingShot && h.amount == 15_360) == 1, text(seen.hits));
        const fed = seen.heals.filter!(h => h.spell == feedingShot).array;
        assert(fed.length == tied && (!tied || fed[0].target == friend && fed[0].amount == 7680), text(fed));
    }
}

unittest // Second Heart: at once and every second for eight, 5,000 x 0.96 for both of the side, until an enemy treads on it.
{
    auto w = team(feeder, heart);
    w.unit(friend).health = w.unit(me).health = 100_000;
    const seen = run(w, 482, order(me, UseSpell(heart))).heals.filter!(h => h.spell == beat).array;
    assert(seen.count!(h => h.target == friend) == 8 && seen.count!(h => h.target == me) == 8 && seen.length == 16 && seen[0].amount == 4800, text(seen.length));
    assert(!w.zones.length);

    w = team(feeder, heart);
    run(w, 100, order(me, UseSpell(heart)));
    assert(w.zones.length == 1);
    w.unit(enemy).body_.position = w.zones[0].at;
    run(w, 1);
    assert(!w.zones.length);
}

unittest // Mend 22,000 x 0.96, and twice that on whoever has the Ward, which is gone then.
{
    foreach (warded; [false, true])
    {
        auto w = team(mender);
        w.unit(friend).health = 100_000;
        if (warded)
            trigger(w, w.unit(me), ward, friend);
        const seen = run(w, castSteps(w, me, mend) + 2, on(friend, mend)).heals.filter!(h => h.spell == mend).array;
        assert(seen.length == 1 && seen[0].amount == (warded ? 42_240 : 21_120) && !has(w, friend, ward), text(seen));
    }
}

unittest // Reversed Curse: Detonate with three marks is (10,000 + 21,000) x 0.96 = 29,760. Half of it is shared by the two who are wounded.
{
    auto w = team(mender, reversed);
    assert(current(w, w.unit(me), detonate) == reversedDetonate);
    foreach (_; 0 .. 3)
        trigger(w, w.unit(me), mark, enemy);
    w.unit(friend).health = w.unit(me).health = 100_000;
    const seen = run(w, castSteps(w, me, detonate) + 2, on(enemy, detonate));
    assert(seen.hits.count!(h => h.spell == reversedDetonate && h.amount == 29_760) == 1, text(seen.hits));
    const healed = seen.heals.filter!(h => h.spell == reversedDetonate).array;
    assert(healed.length == 2 && healed[0].amount == 7440 && healed[0].amount == healed[1].amount, text(healed));
}

unittest // Soul Thread: 40% of a friend's damage goes to whoever tied it, and never their last health.
{
    auto w = team(mender, soulThread);
    run(w, 1, on(friend, soulThread));
    assert(has(w, friend, soulThread));
    Hit blow = {source: enemy, target: friend, spell: SpellId(53), schools: Schools(School.physical), outcome: Outcome.hit, amount: 10_000};
    const mine = w.unit(me).health, theirs = w.unit(friend).health;
    apply(w, blow);
    const lost = theirs - w.unit(friend).health, taken = mine - w.unit(me).health;
    assert(taken > 0 && abs(taken - (lost + taken) * 0.4) <= 1, text(taken, " ", lost));
    trigger(w, w.unit(me), SpellId(164), friend);      // a shield takes it first, and then there is nothing to share
    const before = w.unit(me).health;
    assert(apply(w, blow).absorbed == 10_000 && w.unit(me).health == before && w.unit(me).inCombat);
    foreach (ref aura; w.unit(friend).auras)
        foreach (ref effect; aura.effects)
            if (aura.spell == SpellId(164))
                effect.amount = 0;
    w.unit(me).health = 100;
    apply(w, blow);
    assert(w.unit(me).alive && w.unit(me).health == 1);
    run(w, 361);
    assert(!has(w, friend, soulThread));
}

unittest // Reject: the health of four seconds ago, at most 100,000 more. What was lost before that stays lost, and it brings nobody back.
{
    auto w = team(support);
    run(w, 300);
    const whole = w.unit(friend).health;
    w.unit(friend).health = whole - 50_000;
    run(w, 200);                                // 3.3 s ago
    w.unit(friend).health -= 20_000;
    auto seen = run(w, 1, on(friend, reject)).heals.filter!(h => h.spell == reject).array;
    assert(seen.length == 1 && seen[0].amount == 70_000 && w.unit(friend).health == whole, text(seen));

    w = team(support);
    run(w, 300);
    w.unit(friend).health = whole - 300_000;
    seen = run(w, 1, on(friend, reject)).heals.filter!(h => h.spell == reject).array;
    assert(seen.length == 1 && seen[0].amount == 100_000, text(seen));          // a most, whatever its caster's Force

    w = team(support);
    w.unit(friend).health = whole - 50_000;
    run(w, 300);                                // five seconds ago: nothing to undo
    assert(!run(w, 1, on(friend, reject)).heals.any!(h => h.amount > 0));
    assert(whyNot(w, w.unit(me), reject, me, false) != CastFailure.none);
}

unittest // Slam 25,000 x 0.96 and twice that on whoever is held. Grip is only Throw with the talent.
{
    foreach (open; [false, true])
    {
        auto w = team(support, slam);
        if (open)
            trigger(w, w.unit(me), grip, enemy);
        assert(current(w, w.unit(me), grip) == grip);
        const seen = run(w, castSteps(w, me, slam) + 2, on(enemy, slam)).hits.filter!(h => h.spell == slam).array;
        assert(seen.length == 1 && seen[0].amount == (open ? 48_000 : 24_000), text(seen));
    }
    foreach (talent; [false, true])
    {
        auto w = talent ? team(support, throwAgain) : team(support);
        run(w, castSteps(w, me, grip) + 2, on(enemy, grip));
        assert(hasAura(w, w.unit(enemy), AuraKind.stun));
        assert(current(w, w.unit(me), grip) == (talent ? throw_ : grip));
    }
}

unittest // Shut Out: whoever stands in the Dome as it rises is thrown out of it. The friend is not.
{
    auto w = team(support, shutOut);
    w.unit(enemy).body_.position = Vec3(-1, -3, 0);
    w.unit(me).powers[Power.pressure] = PowerPool(100 * powerUnit);
    const stood = w.unit(friend).body_.position;
    assert(current(w, w.unit(me), dome) == shutOutDome);
    run(w, 60, order(me, UseSpell(dome)));
    assert(length(w.unit(enemy).body_.position - w.unit(me).body_.position) > 8 && w.unit(friend).body_.position == stood, text(w.unit(enemy).body_.position));
    assert(w.zones.length == 1);
}
