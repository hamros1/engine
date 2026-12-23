/// The three healers' payoffs on the real rows. Worked out by hand: a Force of 4 takes 4% off what a healer does.
module engine.apps.studio.test.harvest;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.rows : castSteps, even;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.auras : removeAuras;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.marks : marksOn;
import engine.game.rules : Rules;
import engine.game.step : ChooseTalent, Command, step, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum feeder = ClassId(6), mender = ClassId(11), support = ClassId(12), melee = ClassId(3);
private enum me = UnitId(1), friend = UnitId(2), enemy = UnitId(3);
private enum pin = SpellId(61), graft = SpellId(108), thread = SpellId(109), cocoon = SpellId(110), slash = SpellId(53), mark = SpellId(129), detonate = SpellId(140),
    mend = SpellId(158), ward = SpellId(159), return_ = SpellId(162), shield = SpellId(164), push = SpellId(167), reversed = SpellId(299),
    regrow = SpellId(314), reject = SpellId(319), bind = SpellId(359), release = SpellId(360), spare = SpellId(361);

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
    }
    foreach (ref unit; w.units)
        unit.health = cast(int) unit.stat(Stat.maxHealth) / 2;
    return w;
}

private struct Seen
{
    Healed[] heals;
    Damaged[] hits;
}

private Seen run(World w, int steps, Command[] commands...)
{
    Seen all;
    foreach (i; 0 .. steps)
    {
        step(w, i ? null : commands);
        foreach (ref event; w.events)
            event.match!((const Healed h) { all.heals ~= h; }, (const Damaged d) { all.hits ~= d; }, (const _) {});
    }
    return all;
}

private Command on(UnitId whom, SpellId spell) => order(me, UseSpell(spell, whom));
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private int stacks(World w, UnitId who, SpellId spell)
{
    foreach (ref aura; w.unit(who).auras)
        if (aura.spell == spell)
            return aura.stacks;
    return 0;
}

/// A blow of exactly so much, from the enemy.
private void blow(World w, UnitId whom, int amount, bool periodic = false)
{
    Hit hit = {source: enemy, target: whom, schools: Schools(School.shadow), defense: Defense.magic, outcome: Outcome.hit, periodic: periodic, amount: amount};
    apply(w, hit);
}

unittest // Graft: 14,000 at once and 4,000 every 2 s for each that grows, three at most, all x 0.96. Regrow eats them: 30,000 + 3 x 25,000.
{
    auto w = team(feeder);
    auto seen = run(w, 1, on(me, graft));
    assert(seen.heals.length == 1 && seen.heals[0].amount == 13_440 && stacks(w, me, graft) == 1, text(seen.heals));
    seen = run(w, 720);
    assert(seen.heals.map!(h => h.amount).sum == 6 * 3840 && !has(w, me, graft), text(seen.heals));
    foreach (_; 0 .. 4)
        trigger(w, w.unit(me), graft, me);
    assert(stacks(w, me, graft) == 3);
    seen = run(w, 121);
    assert(seen.heals.length == 1 && seen.heals[0].amount == 3 * 3840, text(seen.heals));
    removeAuras(w, w.unit(me), AuraEnd.removed, (const ref aura) => w.rules.spell(aura.spell).charges > 0);     // no Rebirth, which eats nothing
    seen = run(w, castSteps(w, me, regrow) + 1, on(me, regrow));
    assert(seen.heals.count!(h => h.spell == regrow && h.amount == 100_800) == 1 && !has(w, me, graft), text(seen.heals));
    w = team(feeder);
    assert(run(w, castSteps(w, me, regrow) + 1, on(friend, regrow)).heals.count!(h => h.spell == regrow && h.amount == 28_800) == 1);
}

unittest // Thread: half of what heals the friend heals the healer. What was too much gives nothing, and healing oneself gives no more.
{
    auto w = team(feeder);
    trigger(w, w.unit(me), thread, friend);
    auto seen = run(w, 1, on(friend, graft));
    assert(seen.heals.length == 2 && seen.heals.any!(h => h.target == me && h.amount == 6720 && h.spell == thread), text(seen.heals));
    w = team(feeder);
    trigger(w, w.unit(me), thread, friend);
    w.unit(friend).health = cast(int) w.unit(friend).stat(Stat.maxHealth) - 1000;
    seen = run(w, 1, on(friend, graft));
    assert(seen.heals.any!(h => h.target == me && h.amount == 500), text(seen.heals));
    w = team(feeder);
    trigger(w, w.unit(me), thread, friend);
    assert(run(w, 1, on(me, graft)).heals.length == 1);
}

unittest // Cocoon: out of a stun, 50,000, and when an enemy breaks it whoever stands within six yards flies ten. Nobody does if it ends by itself.
{
    foreach (broken; [true, false])
    {
        auto w = team(feeder);
        w.unit(enemy).body_.position = Vec3(-1, -3, 0);
        trigger(w, w.unit(enemy), pin, me);
        assert(whyNot(w, w.unit(me), graft, me, false) == CastFailure.stunned && whyNot(w, w.unit(me), cocoon, me, false) == CastFailure.none);
        run(w, 1, on(me, cocoon));
        const before = w.unit(me).health;
        blow(w, me, 49_000);
        assert(w.unit(me).health == before && has(w, me, cocoon));
        if (broken)
            blow(w, me, 2000);
        const seen = run(w, 310);
        assert(!has(w, me, cocoon) && seen.heals.any!(h => h.amount == 37_440) == !broken, text(seen.heals));
        const far = w.unit(enemy).body_.position.x + 1;
        assert(broken ? abs(far - 10) < 0.2 : abs(far) < 0.01, text(broken, w.unit(enemy).body_.position));
    }
}

unittest // Ward: each of four direct hits leaves a mark on whoever struck, a tick none. The fifth mark binds for two seconds, and a sixth hit would not again.
{
    auto w = team(mender);
    trigger(w, w.unit(me), mark, enemy);
    trigger(w, w.unit(me), ward, friend);
    blow(w, friend, 1000, true);
    assert(marksOn(w, me, w.unit(enemy)) == 1);
    foreach (i; 0 .. 4)
    {
        assert(!has(w, enemy, bind));
        blow(w, friend, 1000);
        assert(marksOn(w, me, w.unit(enemy)) == i + 2, text(i, " ", marksOn(w, me, w.unit(enemy))));
    }
    assert(has(w, enemy, bind) && !has(w, friend, ward));
    run(w, 140);        // 2 s, and a little more with a Control
    assert(!has(w, enemy, bind));
    trigger(w, w.unit(me), ward, friend);
    blow(w, friend, 1000);
    assert(!has(w, enemy, bind) && marksOn(w, me, w.unit(enemy)) == 5);
}

unittest // Detonate: (10,000 + 2 x 7,000) x 0.96 to the enemy, and the same shared by the wounded of the side.
{
    auto w = team(mender);
    foreach (_; 0 .. 2)
        trigger(w, w.unit(me), mark, enemy);
    const seen = run(w, castSteps(w, me, detonate) + 1, on(enemy, detonate));
    assert(seen.hits.count!(h => h.spell == detonate && h.amount == 23_040) == 1, text(seen.hits));
    assert(seen.heals.count!(h => h.spell == detonate && h.amount == 11_520) == 2, text(seen.heals));
}

unittest // Reversed Curse: what is too much becomes a shield, one on top of the other, up to 30,000. Without the talent it is lost. Mend is 22,000 x 0.96.
{
    foreach (talent; [reversed, SpellId.init])
    {
        auto w = team(mender, talent);
        w.unit(friend).health = cast(int) w.unit(friend).stat(Stat.maxHealth) - 1120;
        double worth()
        {
            foreach (ref aura; w.unit(friend).auras)
                if (aura.spell == spare)
                    return aura.effects[0].amount;
            return 0;
        }
        trigger(w, w.unit(me), mend, friend);
        assert(worth == (talent ? 20_000 : 0), text(worth));
        trigger(w, w.unit(me), mend, friend);
        assert(worth == (talent ? 30_000 : 0), text(worth));
    }
}

unittest // Return on oneself: the blow that would kill gives 40% of all health.
{
    auto w = team(mender);
    trigger(w, w.unit(me), return_, me);
    blow(w, me, 1_000_000);
    assert(w.unit(me).alive && abs(w.unit(me).health - w.unit(me).stat(Stat.maxHealth) * 0.4) <= 1);
}

unittest // Shield keeps what it takes, on a friend too, 1,000 at a time and 60,000 at most. Push gives it back: 4,300 x 0.96 + 25,000, and heals as much.
{
    auto w = team(support);
    trigger(w, w.unit(me), shield, friend);
    blow(w, friend, 25_400);
    assert(stacks(w, me, release) == 25 && !has(w, friend, release), text(stacks(w, me, release)));
    const seen = run(w, 1, on(enemy, push));
    assert(seen.hits.count!(h => h.spell == push && h.amount == 29_128) == 1, text(seen.hits));
    assert(seen.heals.count!(h => h.spell == push && h.amount == 14_564) == 2 && !has(w, me, release), text(seen.heals));
    foreach (_; 0 .. 3)
    {
        trigger(w, w.unit(me), shield, me);
        blow(w, me, 40_000);        // 30,000 of it, and that breaks the Shield
    }
    assert(stacks(w, me, release) == 60 && !has(w, me, shield));
}

unittest // Small blows add up on one Shield: 20 x 900 are 18 stacks. Of two Shields on a friend the older takes the blow, and only its caster is paid.
{
    auto w = team(support);
    trigger(w, w.unit(me), shield, friend);
    foreach (_; 0 .. 20)
        blow(w, friend, 900);
    assert(stacks(w, me, release) == 18, text(stacks(w, me, release)));
    w = team(support);
    const other = w.spawn(support, 80, 0, Body(Vec3(-8, -3, 0), 0));
    trigger(w, w.unit(me), shield, friend);
    trigger(w, w.unit(other), shield, friend);
    blow(w, friend, 10_000);
    assert(stacks(w, me, release) == 10 && stacks(w, other, release) == 0);
    blow(w, friend, 25_000);        // 20,000 were left of the older
    assert(stacks(w, me, release) == 30 && stacks(w, other, release) == 5);
}

unittest // Whoever leaps in and breaks the Cocoon flies as well: ten yards from where they stood, near or far.
{
    foreach (gap; [2, 5, 7])
    {
        auto w = team(feeder);
        w.unit(enemy).body_.position = w.unit(me).body_.position + Vec3(gap, 0, 0);
        trigger(w, w.unit(me), cocoon, me);
        blow(w, me, 49_999);
        assert(has(w, me, cocoon));
        run(w, 1, order(enemy, UseSpell(slash, me)));
        assert(!has(w, me, cocoon));
        run(w, 60);
        const far = w.unit(enemy).body_.position.x - w.unit(me).body_.position.x;
        assert(abs(far - gap - 10) < 0.2, text(gap, " ", far));
    }
}

unittest // Put up less than half a second before a direct hit the Shield is ready again. Before a tick, or earlier, it is not.
{
    foreach (wait, periodic; [28: false, 32: false, 10: true])
    {
        auto w = team(support);
        run(w, wait, on(me, shield));
        blow(w, me, 5000, periodic);
        run(w, 80 - wait);          // the global cooldown
        assert((whyNot(w, w.unit(me), shield, me, false) == CastFailure.none) == (wait == 28), text(wait));
    }
}

unittest // Reject also on oneself: what was lost in four seconds, but only 60,000 there and 100,000 on a friend.
{
    foreach (whom, least; [me: 60_000, friend: 100_000])
    {
        auto w = team(support);
        run(w, 10);
        blow(w, whom, 150_000);
        const seen = run(w, 1, on(whom, reject));
        assert(seen.heals.count!(h => h.target == whom && h.amount == least) == 1, text(whom, seen.heals));
    }
}
