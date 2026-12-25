/// The long controls on the real rows: Sleep, Swallow, Blackout and Stone Prison. Worked out by hand: 8 s are 480 steps and 5 s are 300, for a Control of 5.
module engine.apps.studio.test.longcontrol;

import engine.apps.studio.test.livingweapon : order, use;
import engine.apps.studio.test.rows : castSteps, even, heldSteps;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput, moveOf;
import engine.game.defs;
import engine.game.events;
import engine.game.hit : isOpen;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.step : Command, StartAttack, step, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

package enum sleep = SpellId(470), swallow = SpellId(471), blackout = SpellId(472), prison = SpellId(473);
package enum SpellId[4] all = [sleep, swallow, blackout, prison];
private enum melee = ClassId(3), crystal = ClassId(4), machine = ClassId(7), curse = ClassId(9), mind = ClassId(10), mender = ClassId(11), support = ClassId(12);
private enum me = UnitId(1), friend = UnitId(2), foe = UnitId(3), other = UnitId(4);
private enum slash = SpellId(53), pin = SpellId(61), rend = SpellId(54), breakFree = SpellId(93), reboot = SpellId(102), cocoon = SpellId(110), mark = SpellId(129),
    chain = SpellId(132), grip = SpellId(151), ghost = SpellId(171), mend = SpellId(158), cleanse = SpellId(161), decoy = SpellId(247), soulThread = SpellId(313), dash = SpellId(70);

/// Two and two. I and my friend look at the enemies, who stand twelve yards away and look back.
package World sides(ClassId mine, ClassId theirs, ClassId second = melee, ClassId theirSecond = melee)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 3);
    w.spawn(mine, 80, 0, Body(Vec3(-6, -3, 0), 0));
    w.spawn(second, 80, 0, Body(Vec3(-6, 0, 0), 0));
    w.spawn(theirs, 80, 1, Body(Vec3(6, -3, 0), PI));
    w.spawn(theirSecond, 80, 1, Body(Vec3(6, 0, 0), PI));
    return w;
}

package bool has(const World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private void put(World w, SpellId spell, UnitId whom, UnitId by = me) { trigger(w, w.unit(by), spell, whom); }
private long left(const World w, UnitId who, SpellId spell) => (w.unit(who).auras.filter!(a => a.spell == spell).front.ends - w.now).count;
private Command press(UnitId who, SpellId spell, UnitId target) => order(who, UseSpell(spell, target, 1));

private struct Seen
{
    Healed[] heals;
    Damaged[] hits;
    AuraRemoved[] ends;
    CastFailed[] failed;
    AuraBlocked[] blocked;
}

private Seen run(World w, long steps, Command[] commands...)
{
    Seen seen;
    foreach (_; 0 .. steps)
    {
        step(w, commands);
        commands = null;
        foreach (ref event; w.events)
            event.match!((const Healed h) { seen.heals ~= h; }, (const Damaged d) { seen.hits ~= d; }, (const AuraRemoved a) { seen.ends ~= a; },
                (const CastFailed f) { seen.failed ~= f; }, (const AuraBlocked b) { seen.blocked ~= b; }, (const _) {});
    }
    return seen;
}

unittest // The rows say what was approved: 1.5 s, 25 yards, 25 s, magic, one at a time, one group. Three last 8 s and end with any damage, the prison lasts 5 s and does not.
{
    auto w = sides(curse, mender);
    foreach (id; all)
    {
        const row = w.rules.spell(id);
        assert(row.castMs == 1500 && row.range == 25 && row.cooldownMs == 25_000 && row.durationMs == (id == prison ? 5000 : 8000));
        assert(row.dispel == DispelType.magic && row.flags.has(SpellFlag.onePatient) && row.flags.has(SpellFlag.silenceable) && !row.cost && !row.gains);
        assert(row.auraBreaks.has(AuraBreak.damage) == (id != prison) && row.diminishing == w.rules.spell(sleep).diminishing);
    }
    foreach (ref row; w.rules.tables.classes)
    {
        const mine = w.rules.tables.classSpells.filter!(known => known.class_ == row.id && all[].canFind(known.spell)).array;
        assert(mine.length == ([4, 6, 7, 9, 10, 11, 12].canFind(row.id.value) ? 1 : 0), text(row.id));
    }
}

unittest // Cast from 25 yards at somebody behind one's back, as WoW's rows allow. It takes hold at the end of the cast, a step ends it, and 25 s later it is ready again.
{
    auto w = sides(curse, mender);
    w.unit(me).body_.facing = PI;
    const takes = castSteps(w, me, sleep);
    assert(!run(w, takes, press(me, sleep, foe)).failed.length && !has(w, foe, sleep));
    run(w, 1);
    assert(has(w, foe, sleep) && w.unit(me).cooldowns[0].ends - w.now == Ticks(1500));

    w = sides(curse, mender);
    MoveInput ahead = {facing: 0};
    ahead.buttons.add(Button.forward);
    run(w, 30, press(me, sleep, foe));
    assert(w.unit(me).isCasting);
    run(w, 2, order(me, moveOf(ahead)));
    assert(!w.unit(me).isCasting && !w.unit(me).cooldowns.length);

    w = sides(curse, mender);
    w.unit(foe).body_.position = Vec3(21, -3, 0);       // 27 yards, with the reach of both bodies still inside
    assert(whyNot(w, w.unit(me), sleep, foe, false) == CastFailure.none);
    w.unit(me).body_.position = Vec3(-9, -3, 0);        // 30 yards
    assert(whyNot(w, w.unit(me), sleep, foe, false) == CastFailure.outOfRange);
}

unittest // Whoever sleeps takes no step, casts nothing, and is told why. It is no opening for a great blow. Untouched it lasts its whole time.
{
    foreach (id; all)
    {
        auto w = sides(curse, mender);
        const full = w.unit(foe).health = 200_000;
        put(w, id, foe);
        assert(left(w, foe, id) == heldSteps(w, foe, id) && !isOpen(w, w.unit(foe)));
        assert(whyNot(w, w.unit(foe), mend, foe, false) == CastFailure.lost);
        MoveInput ahead = {facing: PI};
        ahead.buttons.add(Button.forward);
        const at = w.unit(foe).body_.position;
        const seen = run(w, heldSteps(w, foe, id) - 1, order(foe, moveOf(ahead)));
        assert(has(w, foe, id) && w.unit(foe).body_.position == at && !seen.ends.length);
        assert(run(w, 2).ends[0].reason == AuraEnd.expired && w.unit(foe).health == full);     // no health comes back
    }
}

unittest // Any damage wakes: a blow, a tick, one that a shield takes, and a friend's pain that is shared. In the prison nothing of that arrives.
{
    foreach (id; all)
    {
        auto w = sides(melee, mender, curse);
        put(w, id, foe, friend);
        const health = w.unit(foe).health;
        put(w, slash, foe);
        assert(has(w, foe, id) == (id == prison) && (w.unit(foe).health < health) == (id != prison));

        w = sides(melee, mender, curse);
        put(w, mark, foe, friend);                  // hurts every 3 s
        put(w, id, foe, friend);
        run(w, 179);
        assert(has(w, foe, id));
        run(w, 2);
        assert(has(w, foe, id) == (id == prison) && (w.unit(foe).health < health) == (id != prison));

        w = sides(melee, mender, curse);
        put(w, SpellId(133), foe, foe);             // Guard: 25,000 and more than a Slash
        put(w, id, foe, friend);
        put(w, slash, foe);
        assert(has(w, foe, id) == (id == prison) && w.unit(foe).health == health);

        w = sides(melee, mender, curse);
        put(w, soulThread, other, foe);             // the healer carries 40% of the partner's pain
        put(w, id, foe, friend);
        const partner = w.unit(other).health;
        put(w, slash, other);                       // 9,000 x 1.04 is 9,360
        assert(has(w, foe, id) == (id == prison) && partner - w.unit(other).health == (id == prison ? 9360 : 5616), text(partner - w.unit(other).health));
        assert(health - w.unit(foe).health == (id == prison ? 0 : 3744));
    }
}

unittest // One group for all four: the whole time, half, a quarter, nothing. 15 s after the last one the whole time again. Stuns are counted apart.
{
    auto w = sides(curse, mender);
    const whole = heldSteps(w, foe, sleep), stone = heldSteps(w, foe, prison);
    put(w, sleep, foe);
    run(w, whole + 1);
    put(w, prison, foe);
    assert(abs(left(w, foe, prison) - stone / 2) <= 1);
    run(w, stone / 2 + 1);
    put(w, swallow, foe);
    assert(abs(left(w, foe, swallow) - whole / 4) <= 1);
    run(w, whole / 4 + 1);
    put(w, blackout, foe);
    assert(!has(w, foe, blackout));
    put(w, pin, foe);
    assert(left(w, foe, pin) == heldSteps(w, foe, pin));
    run(w, 890);
    put(w, blackout, foe);
    assert(!has(w, foe, blackout));
    run(w, 15);
    put(w, blackout, foe);
    assert(left(w, foe, blackout) == whole);
}

unittest // One enemy at a time for each caster: the new one ends the old. Two casters have one each.
{
    foreach (id; all)
    {
        auto w = sides(curse, mender, curse);
        put(w, id, foe);
        put(w, id, other);
        assert(!has(w, foe, id) && has(w, other, id));
        put(w, id, foe, friend);
        assert(has(w, foe, id) && has(w, other, id));
    }
}

unittest // Break Free, Reboot, Ghost and Decoy end each of them. What only helps in a stun does not work, as in TrinityCore: a Cocoon.
{
    static struct Way { ClassId who; SpellId spell; }
    foreach (id; all)
    {
        foreach (way; [Way(ClassId(4), breakFree), Way(ClassId(6), breakFree), Way(machine, reboot), Way(curse, decoy), Way(mender, decoy), Way(mind, ghost), Way(support, ghost)])
        {
            auto w = sides(curse, way.who);
            if (way.spell == ghost)
            {
                assert(whyNot(w, w.unit(foe), ghost, foe, false) == CastFailure.none);
                run(w, 90, press(foe, ghost, foe));     // leaves the place to come back to
            }
            gain(w, w.unit(foe), Power.strain, 100);
            put(w, id, foe);
            run(w, 2);
            assert(has(w, foe, id));
            const seen = run(w, 2, press(foe, way.spell, foe));
            assert(!has(w, foe, id) && !seen.failed.length, text(id, way));
        }
        auto w = sides(curse, ClassId(6));
        put(w, pin, foe);
        assert(whyNot(w, w.unit(foe), cocoon, foe, false) == CastFailure.none);
        put(w, id, foe);
        assert(whyNot(w, w.unit(foe), cocoon, foe, false) == CastFailure.lost);
        w = sides(curse, mind);                         // without a place there is none to go back to
        put(w, id, foe);
        assert(whyNot(w, w.unit(foe), ghost, foe, false) == CastFailure.lost);
    }
}

unittest // A friend takes it off, also from the prison, which is the newest there. Nobody heals or shields whoever is inside.
{
    foreach (id; all)
    {
        auto w = sides(curse, mender, melee, mender);
        put(w, mark, foe);
        put(w, id, foe);
        w.unit(foe).health = 200_000;
        const seen = run(w, castSteps(w, other, mend) + 2, press(other, mend, foe));
        const healed = seen.heals.filter!(h => h.spell == mend).array;
        assert(healed.length <= 1 && (w.unit(foe).health == 200_000) == (id == prison), text(w.unit(foe).health));
        put(w, SpellId(159), foe, other);               // Ward
        assert(has(w, foe, SpellId(159)) == (id != prison));
        run(w, 80);
        const reason = whyNot(w, w.unit(other), cleanse, foe, false);
        assert(reason == CastFailure.none, text(reason));
        run(w, 2, press(other, cleanse, foe));
        assert(!has(w, foe, id));
    }
}

unittest // A stun and a sleep lie on somebody together, and each ends by itself. A stun that hurts wakes first. The way out ends both.
{
    auto w = sides(curse, crystal);
    put(w, sleep, foe);
    put(w, pin, foe);                               // no damage
    assert(has(w, foe, sleep) && has(w, foe, pin) && isOpen(w, w.unit(foe)));
    run(w, heldSteps(w, foe, pin) + 1);
    assert(has(w, foe, sleep) && !has(w, foe, pin));
    put(w, SpellId(136), foe);                      // the chains of Sigil: 15,000 and a stun
    assert(!has(w, foe, sleep) && has(w, foe, SpellId(136)));
    w = sides(curse, crystal);
    gain(w, w.unit(foe), Power.strain, 100);
    put(w, pin, foe);
    put(w, sleep, foe);
    run(w, 2, press(foe, breakFree, foe));
    assert(!has(w, foe, sleep) && !has(w, foe, pin));
}

unittest // It ends a cast and a way of one's own. In the air one falls straight down and stays. Nobody pulls whoever sleeps: the Chain only wakes them.
{
    foreach (id; all)
    {
        auto w = sides(curse, mender);
        run(w, 10, press(foe, mend, foe));
        assert(w.unit(foe).isCasting);
        put(w, id, foe);
        assert(!w.unit(foe).isCasting);

        w = sides(curse, mender);
        MoveInput back = {facing: PI};
        back.buttons.add(Button.forward);
        run(w, 4, order(foe, UseSpell(dash, foe, 1, 0, back)));
        assert(w.unit(foe).body_.travel.remaining > 0);
        put(w, id, foe);
        const at = w.unit(foe).body_.position;
        assert(!w.unit(foe).body_.travel.remaining);
        run(w, 60);
        assert(length(w.unit(foe).body_.position - at) < 0.3f, text(at, w.unit(foe).body_.position));

        w = sides(curse, mender);
        MoveInput up = {facing: PI};
        up.buttons.add(Button.jump);
        run(w, 15, order(foe, moveOf(up)));
        const high = w.unit(foe).body_.position;
        assert(high.z > 0.5f);
        put(w, id, foe);
        run(w, 90);
        const down = w.unit(foe).body_.position;
        assert(has(w, foe, id) && abs(down.z) < 0.05f && abs(down.x - high.x) < 0.05f);

        w = sides(curse, mender);
        put(w, id, foe);
        const lies = w.unit(foe).body_.position;
        put(w, chain, foe);
        run(w, 30);
        assert(length(w.unit(foe).body_.position - lies) < 0.01f && has(w, foe, id) == (id == prison));
        // Somebody who is being pulled already stops where it takes hold
        w = sides(curse, mender);
        put(w, chain, foe);
        run(w, 6);
        assert(w.unit(foe).body_.travel.remaining > 0);
        put(w, id, foe);
        const stopped = w.unit(foe).body_.position;
        run(w, 30);
        assert(length(w.unit(foe).body_.position - stopped) < 0.3f);
    }
}

unittest // The ultimates of somebody else: Collapse and Open Core wake a sleeper and move nobody. System Crash has no damage and lets them sleep. None reaches the prison.
{
    foreach (id; all)
    {
        auto w = sides(mind, mender);
        const health = w.unit(foe).health, at = w.unit(foe).body_.position;
        put(w, id, foe);
        gain(w, w.unit(me), Power.pressure, 100);
        run(w, 200, press(me, SpellId(155), foe));
        assert(has(w, foe, id) == (id == prison) && (w.unit(foe).health < health) == (id != prison), text(id));
        assert(id != prison || length(w.unit(foe).body_.position - at) < 0.01f);

        w = sides(machine, mender);
        put(w, id, foe);
        put(w, SpellId(127), foe);
        assert(has(w, foe, id));
    }
}

unittest // Marks and bleeding on whoever is shut in run on and do nothing. Detonate leaves them where they are, and a place on the ground does not touch the ball.
{
    auto w = sides(curse, mender);
    foreach (_; 0 .. 3)
        put(w, mark, foe);
    const health = w.unit(foe).health;
    put(w, prison, foe);
    const before = left(w, foe, mark);
    run(w, castSteps(w, me, SpellId(140)) + 3, press(me, SpellId(140), foe));
    assert(w.unit(foe).auras.filter!(a => a.spell == mark).front.stacks == 3 && w.unit(foe).health == health);
    run(w, 200);
    assert(left(w, foe, mark) < before - 200 && w.unit(foe).health == health);
    run(w, heldSteps(w, foe, prison));
    assert(!has(w, foe, prison) && w.unit(foe).health < health);        // and hurt again afterwards
}

unittest // Lash eats the cast, Silence stops it, and in the prison nobody can be caught by a second one.
{
    auto w = sides(curse, curse);
    run(w, 20, press(me, sleep, foe));
    put(w, SpellId(142), me, foe);
    assert(!w.unit(me).isCasting && whyNot(w, w.unit(me), sleep, foe, false) == CastFailure.lockedOut);
    w = sides(curse, mender, curse);
    put(w, prison, foe);
    put(w, sleep, foe, friend);
    assert(!has(w, foe, sleep));
    put(w, sleep, other, friend);
    put(w, prison, other);                              // the other way round both lie there, and the sleep goes on afterwards
    assert(has(w, other, sleep) && has(w, other, prison));
}

unittest // One's own weapon rests: whoever strikes at an enemy and puts them to sleep would wake them with the next blow. As WoW's Polymorph does.
{
    foreach (id; [sleep, swallow, blackout])
    {
        auto w = sides(id == sleep ? curse : id == swallow ? crystal : machine, mender);
        w.unit(foe).body_.position = Vec3(-3.5f, -3, 0);        // 2.5 yards
        run(w, 1, order(me, StartAttack(foe)));
        assert(w.unit(me).attacking == foe);
        run(w, castSteps(w, me, id) + 1, press(me, id, foe));
        assert(has(w, foe, id) && !w.unit(me).attacking);
        run(w, heldSteps(w, foe, id) - 2);
        assert(has(w, foe, id), text(id));
    }
}

unittest // Healing that friends share is not lost on one in the prison: the others get all of it. Half for each of two, or all for one.
{
    int[2] mine, theirs, lost;
    foreach (i, shut; [false, true])
    {
        auto w = sides(mender, melee, melee);
        w.unit(me).health = w.unit(friend).health = 200_000;
        if (shut)
            put(w, prison, friend, foe);
        put(w, SpellId(140), foe);
        foreach (ref event; w.events)
            event.match!((const Healed h) { (h.target == me ? mine : theirs)[i] += h.amount; assert(h.outcome != Outcome.immune); },
                (const Damaged d) { lost[i] += d.amount; }, (const _) {});
    }
    assert(lost == [9600, 9600] && mine == [4800, 9600] && theirs == [4800, 0], text(lost, mine, theirs));     // 10,000 x 0.96
}

unittest // A cleanse takes the two newest of all magic. One newer effect hides no sleep, two do, and then it takes a second cleanse. WoW draws lots for each (TrinityCore and AzerothCore, EffectDispel).
{
    foreach (id; [sleep, swallow, blackout])
    {
        auto w = sides(curse, mender, melee, mender);
        put(w, id, foe);
        put(w, SpellId(142), foe);
        put(w, pin, foe);
        assert(has(w, foe, id) && has(w, foe, SpellId(142)) && has(w, foe, pin));
        put(w, cleanse, foe, other);
        assert(has(w, foe, id) && !has(w, foe, SpellId(142)) && !has(w, foe, pin));
        put(w, SpellId(142), foe);
        put(w, cleanse, foe, other);
        assert(!has(w, foe, id));
    }
}
