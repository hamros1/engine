/// The curse user's healer and the psychic's support on the real rows. Worked out by hand.
module engine.apps.studio.test.supports;

import engine.apps.studio.test.rows : even;
import engine.apps.studio.test.livingweapon : order, use;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.step : Command, step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, max, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum healer = ClassId(11), support = ClassId(12), melee = ClassId(3);
private enum me = UnitId(1), friend = UnitId(2), enemy = UnitId(3);
private enum mark = SpellId(129), mend = SpellId(158), ward = SpellId(159), tithe = SpellId(160), cleanse = SpellId(161), return_ = SpellId(162),
    pulse = SpellId(163), shield = SpellId(164), rescue = SpellId(165), calm = SpellId(166), push = SpellId(167), dome = SpellId(168);
private enum bolt = SpellId(153);      // 700 to 900 + 0.2 x 2984: a plain spell that hits one enemy
private enum rend = SpellId(54), hamstring = SpellId(100);

/// The helper, a melee three yards beside, and somebody ten yards away.
private World team(ClassId first, ulong seed = 3)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed);
    w.spawn(first, 80, 0, Body(Vec3(-5, -3, 0), 0));
    w.spawn(melee, 80, 0, Body(Vec3(-2, -3, 0), 0));
    w.spawn(melee, 80, 1, Body(Vec3(5, -3, 0), PI));
    return w;
}

private int most(World w, UnitId who) => cast(int) w.unit(who).stat(Stat.maxHealth);
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private Healed[] run(World w, int steps, Command[] commands...)
{
    Healed[] all;
    foreach (_; 0 .. steps)
    {
        step(w, commands);
        commands = null;
        foreach (ref event; w.events)
            event.match!((const Healed h) { all ~= h; }, (const _) {});
    }
    return all;
}

private Command on(UnitId whom, SpellId spell) => order(me, UseSpell(spell, whom));

/// What this hit takes, and what was healed at that moment.
private Healed[] strike(World w, UnitId by, UnitId whom, SpellId with_ = bolt)
{
    w.events.length = 0;
    trigger(w, w.unit(by), with_, whom);
    Healed[] all;
    foreach (ref event; w.events)
        event.match!((const Healed h) { all ~= h; }, (const _) {});
    return all;
}

unittest // Ward: 900 at each direct hit, four times, and then it is gone.
{
    auto w = team(healer);
    run(w, 1, on(friend, ward));
    assert(has(w, friend, ward));
    int healed;
    foreach (_; 0 .. 40)
        foreach (ref h; strike(w, enemy, friend))
        {
            assert(h.target == friend && h.spell == ward && h.amount + h.tooMuch == 5760, text(h));
            healed++;
        }
    assert(healed == 4 && !has(w, friend, ward), text(healed));
}

unittest // Tithe: who strikes the marked enemy gets a quarter of the damage back. The enemy gets nothing, and neither does a tick.
{
    auto w = team(healer);
    run(w, 1, on(enemy, tithe));
    assert(has(w, enemy, tithe) && has(w, enemy, mark));
    w.unit(friend).health = 10_000;
    const before = w.unit(enemy).health;
    Healed[] got;
    foreach (_; 0 .. 20)            // some miss
        if (!got.length)
            got = strike(w, friend, enemy);
    const lost = before - w.unit(enemy).health;
    assert(got.length == 1 && got[0].target == friend && abs(got[0].amount - lost / 4) <= 1, text(got, lost));
    assert(!run(w, 200).length);    // the mark ticks
}

unittest // Tithe pays for the blow that kills, too: a quarter of what was left.
{
    auto w = team(healer);
    run(w, 1, on(enemy, tithe));
    assert(has(w, enemy, tithe));
    w.unit(friend).health = 10_000;
    w.unit(enemy).health = 400;
    Healed[] got;
    foreach (_; 0 .. 20)
        if (w.unit(enemy).alive)
            got = strike(w, friend, enemy);
    assert(!w.unit(enemy).alive && got.length == 1 && got[0].amount == 100, text(got));
}

unittest // Return: the blow that would kill gives 40% of all health instead, once.
{
    auto w = team(healer);
    assert(whyNot(w, w.unit(me), return_, friend, false) == CastFailure.notEnoughPower);
    gain(w, w.unit(me), Power.spite, 100);
    run(w, 1, on(friend, return_));
    assert(has(w, friend, return_));
    foreach (_; 0 .. 20)
        if (has(w, friend, return_))
        {
            w.unit(friend).health = 1;
            strike(w, enemy, friend);
        }
    assert(w.unit(friend).alive && abs(w.unit(friend).health - most(w, friend) * 0.4) <= 1, text(w.unit(friend).health));
    foreach (_; 0 .. 20)
    {
        w.unit(friend).health = 1;
        strike(w, enemy, friend);
    }
    assert(!w.unit(friend).alive);
}

unittest // Cleanse and Calm take two magic effects of enemies, the newest first. A bleed stays, and so does help from friends.
{
    foreach (which; [cleanse, calm])
    {
        auto w = team(which == cleanse ? healer : support);
        foreach (spell; [rend, SpellId(117), SpellId(58), SpellId(142)])        // Rend, Virus, Infest, Silence
            foreach (_; 0 .. 20)
                if (!has(w, friend, spell))
                    trigger(w, w.unit(enemy), spell, friend);
        trigger(w, w.unit(friend), ward, friend);       // the newest of all, but from a friend
        run(w, 1, on(friend, which));
        assert(!has(w, friend, SpellId(142)) && !has(w, friend, SpellId(58)));
        assert(has(w, friend, SpellId(117)) && has(w, friend, rend) && has(w, friend, ward));
    }
}

unittest // The label decides, not how a spell can miss: the root of Burst is magic, and the stun of the bones is not.
{
    enum rootOfBurst = SpellId(78), bones = SpellId(237);
    foreach (spell; [rootOfBurst, bones])
    {
        auto w = team(healer);
        foreach (_; 0 .. 20)
            if (!has(w, friend, spell))
                trigger(w, w.unit(enemy), spell, friend);
        assert(has(w, friend, spell));
        run(w, 1, on(friend, cleanse));
        assert(has(w, friend, spell) == (spell == bones), text(spell));
        // A friend who is held cannot be pulled, and the press costs nothing.
        w = team(support);
        w.unit(friend).body_.position.x = 4;
        assert(whyNot(w, w.unit(me), rescue, friend, false) == CastFailure.none);
        foreach (_; 0 .. 20)
            if (!has(w, friend, spell))
                trigger(w, w.unit(enemy), spell, friend);
        assert(whyNot(w, w.unit(me), rescue, friend, false) == CastFailure.cannotMove);
    }
}

unittest // Pulse heals 9,000 less 4% for a Force of 4, shared by the wounded. Who is whole takes no share.
{
    foreach (wounded; [1, 2])
    {
        auto w = team(support);
        w.unit(friend).health -= 50_000;
        if (wounded == 2)
            w.unit(me).health -= 50_000;
        const got = run(w, 1, on(enemy, pulse));
        assert(got.length == wounded, text(got));
        foreach (ref h; got)
            assert(h.amount == 8640 / wounded, text(h));
    }
}

unittest // Pull brings a friend to arm's length, and Push sends an enemy ten yards back.
{
    auto w = team(support);
    w.unit(friend).body_.position = Vec3(12, -3, 0);
    run(w, 1, on(friend, rescue));
    run(w, 60);
    assert(length(w.unit(friend).body_.position - w.unit(me).body_.position) < 3, text(w.unit(friend).body_.position));
    run(w, 1, on(enemy, push));
    run(w, 60);
    assert(abs(w.unit(enemy).body_.position.x - 15) < 0.1f, text(w.unit(enemy).body_.position));
}

unittest // The dome: half from outside, all from inside, and only for its own side.
{
    int loss(bool enemyInside, bool friendInside)
    {
        auto w = team(support, 5);
        gain(w, w.unit(me), Power.pressure, 100);
        run(w, 1, order(me, UseSpell(dome)));
        assert(w.zones.length == 1);
        w.unit(enemy).body_.position.x = enemyInside ? 0 : 5;       // eight yards from -5 is 3
        w.unit(friend).body_.position.x = friendInside ? 2 : 4;
        const before = w.unit(friend).health;
        w.random = typeof(w.random)(7);
        strike(w, enemy, friend);
        return before - w.unit(friend).health;
    }
    // It does not help an enemy inside against the friend outside.
    int[2] taken;
    foreach (i, up; [false, true])
    {
        auto w = team(support, 5);
        if (up)
        {
            gain(w, w.unit(me), Power.pressure, 100);
            run(w, 1, order(me, UseSpell(dome)));
        }
        else
            run(w, 1);
        w.unit(enemy).body_.position.x = 0;
        w.unit(friend).body_.position.x = 4;
        const before = w.unit(enemy).health;
        w.random = typeof(w.random)(7);
        strike(w, friend, enemy);
        taken[i] = before - w.unit(enemy).health;
    }
    assert(taken[0] > 0 && taken[0] == taken[1], text(taken));
    const full = loss(true, true);
    assert(full > 0 && abs(loss(false, true) - full / 2) <= 1 && loss(false, false) == full, text(full, " ", loss(false, true), " ", loss(false, false)));
}

unittest // Held to the ground by a root that is magic, the computer uses Calm and walks again. Without one it never does, in the same five seconds
{
    import engine.apps.studio.test.practice : drill;

    enum rootOfBurst = SpellId(78);
    foreach (seed; 0 .. 4)
    foreach (held; [false, true])
    {
        auto w = team(support, seed + 1);
        auto mind = drill(w, seed, me);
        foreach (_; 0 .. 20)
            if (held && !has(w, me, rootOfBurst))
                trigger(w, w.unit(enemy), rootOfBurst, me);
        assert(has(w, me, rootOfBurst) == held);
        int calmed;
        foreach (_; 0 .. 60 * 5)
        {
            step(w, mind.think(w, me, enemy));
            foreach (ref event; w.events)
                event.match!((const CastLaunched go) { calmed += go.caster == me && go.spell == calm; }, (const _) {});
            if (calmed)
                assert(!has(w, me, rootOfBurst));
        }
        assert(calmed == held, text(seed, " ", held, " ", calmed));
    }
}

unittest // Two against two between computers: they use what they have, and every fight ends.
{
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.practice : drill;

    bool[SpellId] used;
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    foreach (helper; [healer, support])
    foreach (seed; 0 .. 48)        // Cleanse and Return are rare
    {
        auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed + 1);
        w.spawn(helper, 80, 0, Body(Vec3(helper == support || seed % 2 ? -8 : -12, -3, 0), 0));        // in front it is hit first, and needs its Barrier and its way out
        w.spawn(melee, 80, 0, Body(Vec3(-10, 0, 0), 0));
        w.spawn(ClassId(5), 80, 1, Body(Vec3(10, 0, 0), PI));
        w.spawn(ClassId(4), 80, 1, Body(Vec3(12, -3, 0), PI));
        typeof(drill(w, 1, me))[] minds;
        foreach (i; 1 .. 5)
            minds ~= drill(w, seed * 7 + i, UnitId(i));
        int steps;
        bool stands(int side) => w.units.any!(u => u.side == side && u.alive);
        while (stands(0) && stands(1))
        {
            if (steps < 60 * 60)        // nobody falls so early: the last row of talents opens after 40 s, and Float waits for a slow
                foreach (ref unit; w.units)
                    unit.health = max(unit.health, 100_000);
            Command[] all;
            foreach (i, ref mind; minds)
            {
                const self = &w.units[i];
                if (!self.alive)
                    continue;
                UnitId target;
                float near = float.infinity;
                foreach (ref other; w.units)
                    if (other.alive && other.side != self.side && length(other.body_.position - self.body_.position) < near)
                    {
                        near = length(other.body_.position - self.body_.position);
                        target = other.id;
                    }
                all ~= mind.think(w, self.id, target).dup;
            }
            step(w, all);
            foreach (ref event; w.events)
                event.match!((const CastLaunched go) { if (go.caster == me) used[go.spell] = true; }, (const _) {});
            assert(++steps < 60 * 240, text(helper, " ", seed));
        }
    }
    foreach (ref move; content.load!LookTables.practiceMoves)
        if (move.practice >= 9 && move.spell != calm)       // nobody holds it there but in one fight of a hundred: see the test above
            assert(move.spell in used, text(move.spell));
}

unittest // Dampening: nothing for 90 s, then 4% every 5 s on everybody. After ten times a heal and a new shield are worth 60%, after 25 nothing.
{
    import engine.game.heal : heal;
    import engine.core.time : Tick;
    enum dampening = SpellId(287), field = SpellId(126);        // the machine's Field takes off 45,000
    auto w = team(melee);
    int healed()
    {
        w.unit(me).health = 100_000;
        heal(w, me, w.unit(me), SpellId.init, 50_000, Outcome.hit, false);
        return w.unit(me).health - 100_000;
    }
    ubyte worn(UnitId who)
    {
        foreach (ref aura; w.unit(who).auras)
            if (aura.spell == dampening)
                return aura.stacks;
        return 0;
    }
    void until(uint seconds)
    {
        while (w.now < Tick(seconds * 60))
            step(w, null);
    }
    until(89);
    assert(!worn(me) && healed == 50_000);
    until(90);
    assert(worn(me) == 1 && worn(UnitId(2)) == 1 && healed == 48_000);
    until(135);
    assert(worn(me) == 10 && healed == 30_000, text(worn(me), healed));
    assert(trigger(w, w.unit(me), field, me));
    foreach (ref aura; w.unit(me).auras)
        assert(aura.spell != field || abs(aura.effects[0].amount - 27_000) < 1, text(aura.effects[0].amount));
    until(400);
    assert(worn(me) == 25 && healed == 0 && !w.ended);
}
