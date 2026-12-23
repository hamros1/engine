/// The living weapon's healer on the real rows. Amounts, steps and yards are worked out by hand.
module engine.apps.studio.test.healer;

import engine.apps.studio.test.rows : even;
import engine.apps.studio.test.livingweapon : order, use;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.cast_ : whyNot;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.step : step, Command, Move, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum healer = ClassId(6), melee = ClassId(3);
private enum me = UnitId(1), friend = UnitId(2), third = UnitId(3), enemy = UnitId(4);
private enum graft = SpellId(108), thread = SpellId(109), cocoon = SpellId(110), shell = SpellId(111), gift = SpellId(112), given = SpellId(113),
    lunge = SpellId(114), overflow = SpellId(115), harden = SpellId(62);

/// The healer and two melees, three yards apart, and somebody twelve yards away. All stand still, and nobody has a growth more than it starts with.
private World team(ulong seed = 1, ClassId second = melee)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed);
    foreach (i, class_; [healer, second, melee])
        w.spawn(class_, 80, 0, Body(Vec3(-6 + 3.0f * i, -3, 0), 0));
    w.spawn(melee, 80, 1, Body(Vec3(12, -3, 0), PI));
    return w;
}

private int most(World w, UnitId who) => cast(int) w.unit(who).stat(Stat.maxHealth);
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private Command on(UnitId whom, SpellId spell, UnitId by = me) => order(by, UseSpell(spell, whom));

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

private void hurt(World w, UnitId who, int missing)
{
    w.unit(who).health = most(w, who) - missing;
}

unittest // Graft at once: 14,000, and 4% less with a Force of 4. Never beyond full, and what is too much is told. Healing is never critical.
{
    foreach (seed; 1 .. 25)
    {
        auto w = team(seed);
        hurt(w, friend, 100_000);
        auto heals = run(w, 1, on(friend, graft));
        assert(heals.length == 1 && heals[0].source == me && heals[0].target == friend && !heals[0].periodic && !heals[0].tooMuch);
        assert(heals[0].outcome == Outcome.hit && heals[0].amount == 13_440, text(heals[0].amount));
        assert(w.unit(friend).health == most(w, friend) - 100_000 + heals[0].amount);
        assert(!w.unit(friend).inCombat || w.unit(me).inCombat);

        w = team(seed);
        hurt(w, friend, 1000);
        const again = run(w, 1, on(friend, graft));
        assert(again.length == 1 && again[0].amount == 1000 && again[0].tooMuch == heals[0].amount - 1000);
        assert(w.unit(friend).health == most(w, friend));
    }
}

unittest // Whom it may help: oneself and friends, no enemy and nobody dead. Thread and the gift need somebody else.
{
    auto w = team();
    CastFailure why(SpellId spell, UnitId whom) => whyNot(w, w.unit(me), spell, whom, false, false);
    assert(why(graft, me) == CastFailure.none && why(graft, friend) == CastFailure.none);
    assert(why(graft, enemy) == CastFailure.badTarget && why(graft, UnitId.init) == CastFailure.noTarget);
    assert(why(thread, me) == CastFailure.badTarget && why(thread, friend) == CastFailure.none);
    assert(why(gift, friend) == CastFailure.needsShield);
    w.unit(friend).health = 0;
    w.unit(friend).alive = false;
    assert(why(graft, friend) == CastFailure.targetDead);
    // And no harm for a friend.
    assert(why(SpellId(65), third) == CastFailure.badTarget);
}

unittest // Thread: 4,000 less 4% every second, ten times. A second patient ends it for the first.
{
    auto w = team();
    hurt(w, friend, 100_000);
    hurt(w, third, 100_000);
    auto heals = run(w, 605, on(friend, thread)).filter!(h => h.target == friend).array;
    assert(heals.length == 10 && heals.map!(h => h.amount).sum == 38_400 && heals[0].periodic && !has(w, friend, thread));

    run(w, 1, on(friend, thread));
    run(w, 95);
    assert(has(w, friend, thread));
    run(w, 1, on(third, thread));
    assert(!has(w, friend, thread) && has(w, third, thread));
}

unittest // It holds at 29 yards and tears beyond 30.
{
    auto w = team();
    run(w, 1, on(friend, thread));
    w.unit(friend).body_.position.x = w.unit(me).body_.position.x + 29;
    run(w, 2);
    assert(has(w, friend, thread));
    w.unit(friend).body_.position.x = w.unit(me).body_.position.x + 30.5f;
    run(w, 2);
    assert(!has(w, friend, thread));
}

unittest // Cocoon: whole after five seconds it heals for 39,000 less 4%.
{
    auto w = team();
    hurt(w, friend, 100_000);
    assert(!run(w, 299, on(friend, cocoon)).length && has(w, friend, cocoon));
    const heals = run(w, 11);
    assert(heals.length == 1 && heals[0].target == friend && heals[0].spell == shell);
    assert(heals[0].amount == 37_440, text(heals[0]));
}

unittest // Broken it does not: a Slash from two yards.
{
    auto w = team(3);
    hurt(w, friend, 10_000);
    run(w, 1, on(friend, cocoon));
    foreach (ref aura; w.unit(friend).auras)
        if (aura.spell == cocoon)
            aura.effects[0].amount = 1;
    w.unit(enemy).body_.position = w.unit(friend).body_.position + Vec3(2, 0, 0);
    foreach (_; 0 .. 3)         // one of them hits
        assert(!run(w, 95, order(enemy, UseSpell(SpellId(53), friend)), order(enemy, StopAttack())).length);
    assert(!has(w, friend, cocoon) && !run(w, 60).length);
}

unittest // The gift hands over what is left, not what there was, for its own eight seconds.
{
    auto w = team();
    gain(w, w.unit(me), Power.growths, 4);
    run(w, 1, order(me, UseSpell(harden, me)));
    double* left;
    foreach (ref aura; w.unit(me).auras)
        if (aura.spell == harden)
            left = &aura.effects[0].amount;
    assert(*left == 4 * 14_500);
    *left = 2000;
    run(w, 1, on(friend, gift));
    assert(!has(w, me, harden) && has(w, friend, given));
    foreach (ref aura; w.unit(friend).auras)
        if (aura.spell == given)
            assert(aura.effects[0].amount == 2000);
    run(w, 478);
    assert(has(w, friend, given));
    run(w, 4);
    assert(!has(w, friend, given));
}

unittest // Armour that is weakened by a long match, 58,000 less 10 times 4%, is not weakened again when it is given away.
{
    auto w = team();
    gain(w, w.unit(me), Power.growths, 4);
    foreach (_; 0 .. 10)
        foreach (who; [me, friend])
            trigger(w, w.unit(who), SpellId(287), who);
    run(w, 1, order(me, UseSpell(harden, me)));
    run(w, 1, on(friend, gift));
    foreach (ref aura; w.unit(friend).auras)
        assert(aura.spell != given || abs(aura.effects[0].amount - 34_800) < 1, text(aura.effects[0].amount));
    assert(has(w, friend, given));
}

unittest // Overflow: 12,000 for the wounded together. Whoever is whole takes no share, and neither does an enemy.
{
    auto w = team();
    gain(w, w.unit(me), Power.strain, 100);
    hurt(w, friend, 150_000);
    hurt(w, me, 150_000);
    hurt(w, enemy, 150_000);
    const heals = run(w, 125, on(UnitId.init, overflow));
    assert(heals.length == 2, text(heals.length));
    foreach (ref heal; heals)
        assert(heal.amount == 56_640 && (heal.target == me || heal.target == friend));
    assert(w.unit(enemy).health == most(w, enemy) - 150_000);
}

unittest // Healing gives Strain: as much of 100 as it gave back of a whole life. What was too much gives none.
{
    auto w = team();
    const before = w.unit(me).powers[Power.strain].whole;
    hurt(w, friend, 10_000);
    const heals = run(w, 1, on(friend, graft));
    const whole = heals[0].amount * 100 / most(w, friend);
    const gained = w.unit(me).powers[Power.strain].whole - before;
    assert(gained == whole || gained == whole + 1, text(gained, " ", whole));
    w = team();
    run(w, 95, on(friend, graft));
    assert(w.unit(me).powers[Power.strain].whole == before);
}

unittest // Two at the same step for the same wound: the second finds it closed.
{
    auto w = team(1, healer);
    hurt(w, third, 3300);
    const heals = run(w, 1, on(third, graft), on(third, graft, friend));
    assert(heals.length == 2 && heals[0].amount == 3300 && heals[1].amount == 0 && heals[1].tooMuch >= 3300);
}

unittest // Two against two by the computer alone. The healer uses all it has. At most 2 of the 12 fights do not end in ten minutes, see STATUS.
{
    import engine.game.partner : Partner;
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.practice : drill;

    enum caster = ClassId(4), machine = ClassId(5);
    bool[SpellId] used;
    uint endless;
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    foreach (mates; [[melee, melee, caster], [machine, melee, machine], [caster, healer, machine], [melee, healer, melee]])
    foreach (seed; 1 .. 4)
    {
        auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed);
        foreach (i, class_; [healer, mates[0], mates[1], mates[2]])
            w.spawn(class_, 80, i >= 2, Body(Vec3(i >= 2 ? 10 : -10, i % 2 ? 0 : -3, 0), i >= 2 ? PI : 0));
        Partner[] all;
        foreach (i; 0 .. 4)
            all ~= drill(w, seed * 4 + i, UnitId(i + 1));
        bool lives(uint a, uint b) => w.unit(UnitId(a)).alive || w.unit(UnitId(b)).alive;
        int steps;
        // Two healers alone can go on for ever.
        while (lives(1, 2) && lives(3, 4) && w.units.any!(u => u.alive && u.class_ != healer))
        {
            Command[] commands;
            foreach (i, ref partner; all)
                commands ~= partner.think(w, UnitId(cast(uint) i + 1));
            step(w, commands);
            foreach (ref event; w.events)
                event.match!((const CastLaunched go) {
                    if (w.unit(go.caster).class_ == healer)
                        used[go.spell] = true;
                }, (const _) {});
            if (++steps == 60 * 600)
            {
                ++endless;
                break;
            }
        }
    }
    assert(endless <= 2, text(endless));
    // Break Free needs a stun, which these fights may not have. So one is made.
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 1);
    foreach (side, class_; [healer, caster])
        w.spawn(class_, 80, cast(ubyte) side, Body(Vec3(side ? 10 : -10, -3, 0), side ? PI : 0));
    auto partner = drill(w, 1, UnitId(1));
    foreach (i; 0 .. 100)
    {
        if (i == 30)
            trigger(w, w.unit(UnitId(2)), SpellId(61), UnitId(1));      // Pin, 2 s
        step(w, partner.think(w, UnitId(1)));
        foreach (ref event; w.events)
            event.match!((const CastLaunched go) { used[go.spell] = true; }, (const _) {});
    }
    foreach (ref move; content.load!LookTables.practiceMoves)
        assert(move.practice != 4 || move.spell in used, text(move.spell));
}

unittest // The Lunge ends beside the friend. Not nearer than five yards, and never to an enemy.
{
    auto w = team();
    assert(whyNot(w, w.unit(me), lunge, friend, false, false) == CastFailure.outOfRange);
    assert(whyNot(w, w.unit(me), lunge, enemy, false, false) == CastFailure.badTarget);
    w.unit(third).body_.position.x = w.unit(me).body_.position.x + 15;
    run(w, 1, on(third, lunge));
    run(w, 25);         // 15 yards at 45 a second are 20 steps
    const gap = w.unit(third).body_.position.x - w.unit(me).body_.position.x;
    assert(gap >= 0 && gap < 3, text(gap));
}
