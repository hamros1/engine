/// Shared simulation only, on the rows used by Studio and the gate.
module engine.apps.studio.test.force;

import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.rows : castSteps, cooldownSteps, dashStep, growthsLeft, impaleHit, ran, stepsOf;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, Ticks;
import engine.game.auras : applyAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : MapTables, buildCollision;
import engine.game.rules : Rules, RulesException;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.exception : assertThrown;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum impale = SpellId(55), instant = SpellId(66), dash = SpellId(70);

private World duel(ClassId attacker, ulong seed = 1, ClassId target = caster)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    auto world = new World(rules, buildCollision(content.load!MapTables), rules.tables.matchModes[0].id, seed);
    world.spawn(attacker, 80, 0, Body(Vec3(-3, -3, 0), 0));
    world.spawn(target, 80, 1, Body(Vec3(0, -3, 0), PI));
    return world;
}

private void prepare(World w, UnitId attacker = first)
{
    foreach (_; 0 .. 3)
        trigger(w, w.unit(attacker), instant, attacker);
}

private void aura(World w, uint id)
{
    const spell = w.rules.spell(SpellId(id));
    const effect = w.rules.effectsOf(spell.id)[$ - 1];
    // Harden with four growths: 4 x 1,425.
    applyAura(w, first, w.unit(other), spell, [AuraEffect(effect.id, id == 62 ? 5700 : effect.min)], 0);
}

private T[] events(T)(World w)
{
    T[] found;
    foreach (ref event; w.events)
        event.match!((const T e) { found ~= e; }, (const _) {});
    return found;
}

private bool near(float x, float expected) => abs(x - expected) < 0.0001f;

unittest // Both timings. One critical hit, including on the primary hit of an instant.
{
    foreach (quick; [true, false])
    foreach (gap; [2f, 4.75f])
    {
        auto w = duel(melee, 1, caster);
        auto a = &w.unit(first), b = &w.unit(other);
        const x = 0f;
        a.body_.position.x = x - gap;
        b.body_.position.x = x;
        if (quick)
            prepare(w);
        assert(w.rules.forcesTarget(impale) && !w.rules.displacement(impale));
        assert(w.rules.effectsOf(impale).length == 1);
        const due = 1 + castSteps(w, first, impale);    // with the stacks it is an instant
        const ready = 1 + stepsOf(w.rules.spell(impale).globalCooldownMs);
        play(w, due, use(first, 55));
        assert(events!CastLaunched(w).length == 1 && events!SpellLanded(w).length == 1);
        assert(events!Damaged(w)[0].amount == impaleHit(w, 737, true) && events!Damaged(w)[0].spell == impale);
        assert(a.powers[Power.growths].whole == growthsLeft(w, impale) && a.globalCooldownEnds == Tick(ready));
        assert(cooldownEnds(*a, w.rules.spell(impale)) == w.now + Ticks(cooldownSteps(w, impale)));
        assert(b.body_.position.x == x && b.body_.travel.remaining == 10 && b.body_.travel.forced);
        assert(!b.travelled && !b.pendingForce.distance);
        play(w, 1, order(first, StopAttack()));
        assert(near(b.body_.position.x, x + 0.5f));
        play(w, 9);
        assert(near(b.body_.position.x, x + 5) && !b.body_.travel.remaining && b.forcedStep);
        assert(whyNot(w, *a, SpellId(68), other, false) == CastFailure.none);   // 7 and 9.75 yards, at least 5
        assert(whyNot(w, *b, SpellId(69), first, false) == CastFailure.none); // the caster's has no minimum
        play(w, 1, order(other, Move(Vec3(0, 1, 0), PI)));
        assert(!b.forcedStep && near(b.body_.position.y, -3 + ran(w, 1)));
    }
}

unittest // A hit and a shielded hit use the same dice whether or not the victim can move.
{
    foreach (seed; [1, 2])
    {
        auto control = Random(seed);
        control.below(10_000); // avoidance
        control.below(10_000); // critical
        control.next();        // main hand
        foreach (mode; ["ordinary", "shield", "root", "zero", "lethal", "stun"])
        {
            auto w = duel(melee);
            auto b = &w.unit(other);
            prepare(w);
            if (mode == "shield") aura(w, 62);
            if (mode == "root") aura(w, 56);
            if (mode == "stun") aura(w, 61);
            if (mode == "zero") b.body_.position = w.unit(first).body_.position;
            if (mode == "lethal") b.health = 1;
            w.random = Random(seed);
            auto hits = play(w, 1, use(first, 55), order(first, StopAttack()));
            assert(hits.length == 1 && hits[0].spell == impale);
            // Seed 2 rolls 649 instead of 737, and no critical hit.
            const amount = seed == 1 ? impaleHit(w, 737, true) : impaleHit(w, 649, false);
            assert(hits[0].amount + hits[0].absorbed + hits[0].overkill == amount);
            if (mode == "shield")
                assert(hits[0].absorbed == (amount < 5700 ? amount : 5700));
            assert(b.body_.travel.forced == (mode == "ordinary" || mode == "shield"));
            assert(w.random == control);
        }
    }
}

unittest // Dodge, miss and school immunity all leave the victim in place.
{
    foreach (mode; ["dodge", "miss", "immune"])
    {
        auto w = duel(melee);
        prepare(w);
        if (mode == "immune") aura(w, 10);
        w.random = Random(mode == "dodge" ? 14 : 644);
        play(w, 1, use(first, 55), order(first, StopAttack()));
        const outcome = mode == "dodge" ? Outcome.dodge : mode == "miss" ? Outcome.miss : Outcome.immune;
        assert(events!SpellLanded(w)[0].outcome == outcome);
        assert(!events!Damaged(w).length && !w.unit(other).body_.travel.serial);
        assert(w.unit(first).powers[Power.growths].whole == growthsLeft(w, impale));
    }
}

private Command burst(UnitId who = other)
{
    return order(who, UseSpell(dash, UnitId.init, 7, 0, MoveInput(0, Flags!Button(Button.left), 0)));
}

unittest // The due queue comes first in odd steps, last in even ones. Either the hit wins before payment or the Dash launches on time.
{
    foreach (offset; [0, 1])
    foreach (miss; [false, true])
    {
        auto w = duel(melee);
        auto b = &w.unit(other);
        const length = castSteps(w, first, impale);
        play(w, offset);
        b.cooldowns ~= Cooldown(dash, Tick(1 + length + offset));
        play(w, length - 10, use(first, 55));
        play(w, 10, burst());
        assert(b.queued.request == 7 && !b.body_.travel.remaining);
        w.random = Random(miss ? 644 : 1);
        play(w, 1);
        assert(!b.queued.spell && b.body_.position == Vec3(0, -3, 0));
        assert(b.body_.travel.serial == 1 && b.body_.travel.forced == !miss);
        assert(events!CastLaunched(w).length == (miss ? 2 : 1));
        assert(events!CastFailed(w).length == (miss ? 0 : 1));
        if (!miss)
        {
            const refusal = events!CastFailed(w)[0];
            assert(refusal.request == 7 && refusal.reason == CastFailure.cannotMove);
        }
        assert(cooldownEnds(*b, w.rules.spell(dash)) == w.now + Ticks(miss ? cooldownSteps(w, dash) : 0));
        play(w, 1);
        assert(near(b.body_.position.x, miss ? 0 : 0.5f));
        assert(near(b.body_.position.y, miss ? -3 + dashStep(w) : -3));
    }
}

unittest // Pre-movement launch keeps its one step and payment. The new axis stays fixed at impact.
{
    auto w = duel(melee);
    prepare(w);
    play(w, 1, burst(), use(first, 55));
    auto b = &w.unit(other);
    assert(b.body_.travel.forced && b.body_.travel.serial == 2 && b.body_.travel.velocity == Vec3(30, 0, 0));
    assert(cooldownEnds(*b, w.rules.spell(dash)) == Tick(1 + cooldownSteps(w, dash)));
    play(w, 10);
    assert(near(b.body_.position.x, 5) && near(b.body_.position.y, -3 + dashStep(w)));
}

unittest // A jump on impact and an existing flight must both carry the full horizontal shove.
{
    foreach (when; [0, 1, 45])
    {
        auto w = duel(melee);
        auto b = &w.unit(other);
        auto jump = order(other, Move(Vec3.init, PI, true));
        if (when)
            play(w, when, jump);
        prepare(w);
        play(w, 1, use(first, 55), jump);
        assert(b.tookOff == (when == 0) && b.body_.medium == Medium.air);
        assert(b.body_.travel.forced && b.body_.position.x == 0);
        play(w, 10);
        assert(near(b.body_.position.x, 5) && !b.body_.travel.remaining);
        assert(b.body_.medium == (when == 45 ? Medium.ground : Medium.air));
        if (when == 0)
            assert(near(b.body_.position.z, 7.9555f * 11 / 60 - 19.2911f * 121 / 7200));
    }
}

unittest // Pin and Bind remove only horizontal force even during a fall.
{
    foreach (id; [56, 61])
    {
        auto w = duel(melee);
        auto b = &w.unit(other);
        play(w, 30, order(other, Move(Vec3.init, PI, true)));
        prepare(w);
        play(w, 3, use(first, 55));
        assert(b.body_.travel.forced && b.body_.velocity.z < 0 && near(b.body_.position.x, 1));
        const vz = b.body_.velocity.z;
        aura(w, id);
        assert(!b.body_.travel.remaining && b.body_.velocity.z == vz);
        play(w, 1);
        assert(near(b.body_.velocity.z, vz - 19.2911f / 60));
        play(w, 16);
        assert(b.body_.medium == Medium.ground && near(b.body_.position.x, 1));
    }
}

unittest // First hit wins. Two melee attack from opposite sides, one travel and both damage results.
{
    foreach (reverse; [false, true])
    {
        auto w = duel(melee);
        const third = w.spawn(melee, 80, 0, Body(Vec3(3, -3, 0), PI));
        prepare(w);
        prepare(w, third);
        auto a = use(first, 55);
        auto b = order(third, UseSpell(impale, other));
        // From first to last in the even steps, from last to first in the odd ones.
        play(w, reverse ? 0 : 1);
        w.random = Random(2);
        auto hits = play(w, 1, a, b,
            order(first, StopAttack()), order(third, StopAttack()));
        assert(hits.length == 2 && hits[0].spell == impale && hits[1].spell == impale);
        auto victim = &w.unit(other);
        assert(victim.body_.travel.serial == 1);
        play(w, 10);
        assert(near(victim.body_.position.x, reverse ? -5 : 5));
    }
}

unittest // The first wall wins, and hits once. At a flush wall no motion is installed, but the wall is as hard.
{
    foreach (room; [0f, 1.25f])
    {
        auto w = duel(melee);
        const limit = 22 - w.rules.movement.bodyRadius;
        w.unit(first).body_.position.x = limit - room - 3;
        auto b = &w.unit(other);
        b.body_.position.x = limit - room;
        prepare(w);
        const hp = b.health;
        auto hits = play(w, 11, use(first, 55), order(first, StopAttack()));
        // 1,200 x 0.86752855
        assert(hits.length == 2 && hits[1].spell == SpellId(73) && hits[1].amount == 1041 && b.health == hp - hits[0].amount - 1041);
        assert(near(b.body_.position.x, limit) && !b.body_.travel.remaining);
        assert(b.body_.travel.serial == (room ? 1 : 0));
    }
}

unittest // Throw belongs only to one direct damage effect. Reject invalid combinations of existing rows.
{
    foreach (mode; ["self", "kind", "speed", "distance", "missile", "proc", "voluntary", "direction"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        foreach (ref row; tables.effects)
        {
            if (row.spell == impale)
            {
                if (mode == "self") row.targets.shape = Shape.caster;
                if (mode == "kind") row.kind = EffectKind.energize;
                if (mode == "speed") row.travelSpeed = float.infinity;
                if (mode == "distance") row.travelDistance = 0;
                if (mode == "direction") row.direction = DisplaceDirection.towardTarget;
            }
            if (mode == "voluntary" && row.spell == dash)
                row.direction = DisplaceDirection.awayFromCaster;
        }
        if (mode == "missile")
            foreach (ref spell; tables.spells)
                if (spell.id == impale)
                    spell.projectileSpeed = 1;
        if (mode == "proc")
            tables.procs[0].trigger = impale;
        assertThrown!RulesException(new Rules(tables));
    }
}

unittest // An absorbed hit adds no cast delay. The last legal finish precedes the first moved step.
{
    foreach (due; [0, 1, 2])
    {
        auto w = duel(melee);
        auto b = &w.unit(other);
        play(w, 1, use(other, 59));
        const ending = b.cast_.ends;
        prepare(w);
        aura(w, 62);
        play(w, cast(uint)(ending.number - w.now.number - due - 1));
        w.random = Random(2);
        play(w, 1, use(first, 55), order(first, StopAttack()));
        assert(b.body_.travel.forced && !events!CastDelayed(w).length);
        assert(b.isCasting == (due != 0));
        if (due == 0)
            assert(events!CastLaunched(w).length == 2);
        play(w, 1);
        assert(!b.isCasting && events!CastStopped(w).length == (due ? 1 : 0));
        assert((cooldownEnds(*b, w.rules.spell(SpellId(59))) > w.now) == (due == 0));
    }
}

unittest // A queued instant can arrive after either spec's competing Lunge retry.
{
    foreach (who; [melee, caster])
    foreach (offset; [0, 1])
    foreach (miss; [false, true])
    {
        auto w = duel(melee, 1, who);
        const anchor = w.spawn(melee, 80, 0, Body(Vec3(-10, -3, 0), 0));
        auto b = &w.unit(other);
        const lunge = who == melee ? SpellId(68) : SpellId(69);
        prepare(w);
        const due = Tick(9 + offset); // rotating order of three actors
        w.unit(first).globalCooldownEnds = due;
        b.uses[lunge] = Stored(0, due);
        play(w, 8 + offset, use(first, 55), order(other, UseSpell(lunge, anchor, 8)));
        assert(w.unit(first).queued.spell == impale && b.queued.request == 8);
        w.random = Random(miss ? 644 : 1);
        play(w, 1);
        assert(!b.queued.spell && b.body_.travel.serial == 1 && b.body_.travel.forced == !miss);
        assert(cooldownEnds(*b, w.rules.spell(lunge)) == (miss ? due + Ticks(cooldownSteps(w, lunge)) : Tick.init));
        assert(events!CastFailed(w).length == (miss ? 0 : 1));
        assert(b.body_.position.x == 0);
        play(w, 1);
        assert(near(b.body_.position.x, miss ? (who == melee ? 0 : 0.983539f) : 0.5f));
    }
}

unittest // Existing Lunge continues its current step, then the hit wins. No refund.
{
    auto w = duel(melee);
    const anchor = w.spawn(melee, 80, 0, Body(Vec3(-10, -3, 0), 0));
    auto b = &w.unit(other);
    prepare(w);
    play(w, 1, order(other, UseSpell(SpellId(69), anchor, 12)));
    assert(near(b.body_.position.x, 0.983539f) && b.body_.travel.request == 12);
    play(w, 1, use(first, 55));
    assert(near(b.body_.position.x, 1.934156f) && b.body_.travel.forced && b.body_.travel.serial == 2);
    assert(cooldownEnds(*b, w.rules.spell(SpellId(69))) == Tick(1 + cooldownSteps(w, SpellId(69))));
    play(w, 10);
    assert(near(b.body_.position.x, 6.934156f));
}

unittest // A flush wall blocks the throw and leaves the queued escape legal.
{
    foreach (offset; [0, 1])
    {
        auto w = duel(melee);
        auto b = &w.unit(other);
        b.body_.position.x = 22 - w.rules.movement.bodyRadius;
        w.unit(first).body_.position.x = b.body_.position.x - 3;
        const length = castSteps(w, first, impale);
        play(w, offset);
        b.cooldowns ~= Cooldown(dash, Tick(1 + length + offset));
        play(w, length - 10, use(first, 55));
        play(w, 10, burst());
        assert(b.queued.request == 7);
        play(w, 1);
        assert(events!Damaged(w)[0].amount == impaleHit(w, 737, true) && b.body_.travel.request == 7);
        assert(!b.body_.travel.forced && b.body_.travel.serial == 1);
        play(w, 1);
        assert(near(b.body_.position.y, -3 + dashStep(w)));
    }
}

unittest // Held on the impact step, in either order. Damage still lands.
{
    foreach (before; [true, false])
    {
        auto w = duel(melee);
        const third = w.spawn(melee, 80, 0, Body(Vec3(-2, -3, 0), 0));
        prepare(w);
        auto hit = use(first, 55);
        auto bind = order(third, UseSpell(SpellId(56), other));
        w.random = Random(2);
        play(w, 1, before ? bind : hit, before ? hit : bind);
        assert(events!Damaged(w)[0].spell == impale);
        assert(!w.unit(other).body_.travel.serial && !w.unit(other).pendingForce.distance);
    }
}

unittest // On tick 10, an even one: Dash and a fresh wind-up in either order, then Bind.
{
    import engine.game.space : limitsOf;
    foreach (dashFirst; [true, false])
    {
        auto w = duel(dashFirst ? caster : melee, 1, dashFirst ? melee : caster);
        const runner = dashFirst ? first : other;
        const striker = dashFirst ? other : first;
        const x = 0f;
        const binder = w.spawn(melee, 80, dashFirst ? 1 : 0, Body(Vec3(x - 2, -3, 0), 0));
        auto b = &w.unit(runner), a = &w.unit(striker);
        b.body_ = Body(Vec3(x, -3, 0), PI);
        a.body_ = Body(Vec3(x - 3, -3, 0), 0);
        b.cooldowns ~= Cooldown(dash, Tick(10));
        a.globalCooldownEnds = w.unit(binder).globalCooldownEnds = Tick(10);
        const bind = SpellId(56);
        play(w, 9, burst(runner), use(striker, 55), order(binder, UseSpell(bind, runner, 8)));
        assert(b.queued.request == 7 && a.queued.spell == impale && w.unit(binder).queued.request == 8);
        w.random = Random(2);
        play(w, 1);
        assert(a.cast_.spell == impale && a.cast_.ends == Tick(10 + castSteps(w, striker, impale)));
        assert(limitsOf(w, *b).held && !b.body_.travel.remaining);
        assert(cooldownEnds(*b, w.rules.spell(dash)) == Tick(10 + cooldownSteps(w, dash)));
        assert(b.travelStarts.length == 1 && b.body_.travel.serial == 1);
        assert(!events!CastFailed(w).length && !events!Damaged(w).length);
        const launched = events!CastLaunched(w);
        assert(launched.length == 2 && launched[0].spell == dash && launched[1].spell == bind);
        assert(a.powers[Power.growths].whole == 4 && w.unit(binder).powers[Power.growths].whole == growthsLeft(w, bind));
    }
}

unittest // Both rotations, one attack roll and one payment for an actual due impact.
{
    foreach (quick; [true, false])
    foreach (offset; [0, 1])
    foreach (miss; [false, true])
    {
        auto w = duel(melee, 1, caster);
        auto a = &w.unit(first), b = &w.unit(other);
        const x = 0f;
        a.body_.position.x = x - 3;
        b.body_.position.x = x;
        play(w, offset);
        const length = castSteps(w, first, impale);
        const due = Tick(1 + length + offset);
        b.cooldowns ~= Cooldown(dash, due);
        if (quick)
        {
            play(w, length - 10);
            prepare(w);
            a.globalCooldownEnds = due;
            play(w, 10, use(first, 55), burst());
            assert(a.queued.spell == impale);
        }
        else
        {
            play(w, length - 10, use(first, 55));
            play(w, 10, burst());
            assert(a.isCasting && a.cast_.ends == due);
        }
        assert(b.queued.request == 7 && a.powers[Power.growths].whole == 4);
        foreach (ref hand; a.swings)
            hand.left = 1; // No white swing due on this step.
        auto expected = Random(miss ? 644 : 1);
        w.random = expected;
        expected.below(10_000); // avoidance
        if (!miss)
            expected.below(10_000); // critical
        expected.next(); // aim snapshots main-hand damage even on a miss
        play(w, 1);
        const landed = events!SpellLanded(w);
        assert(w.now == due && !b.queued.request && !a.queued.spell && !a.isCasting);
        assert(landed.length == 1 && landed[0].outcome == (miss ? Outcome.miss : Outcome.critical));
        assert(events!Damaged(w).length == !miss && w.random == expected);
        assert(a.powers[Power.growths].whole == growthsLeft(w, impale));
        assert(cooldownEnds(*a, w.rules.spell(impale)) == due + Ticks(cooldownSteps(w, impale)));
        assert(events!CastLaunched(w).length == (miss ? 2 : 1) && events!CastFailed(w).length == !miss);
        assert(b.body_.travel.serial == 1 && b.body_.travel.forced == !miss);
        assert(cooldownEnds(*b, w.rules.spell(dash)) == due + Ticks(miss ? cooldownSteps(w, dash) : 0));
    }
}
