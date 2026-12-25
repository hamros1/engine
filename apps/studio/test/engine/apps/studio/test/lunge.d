/// The selected enemy supplies a direction, never a hit.
module engine.apps.studio.test.lunge;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps, dashStep, dashSteps, ran;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : applyAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.combat : enterCombat;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.rules : Rules, RulesException;
import engine.game.space : inMeleeReach, limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.exception : assertThrown;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);

private World arena(float gap, ClassId who = melee)
{
    auto w = duel(who, 1, caster);
    w.unit(first).body_.position.x = -gap / 2;
    w.unit(other).body_.position.x = gap / 2;
    return w;
}

/// Yards after this many of so many ticks. The speed changes evenly from the first share to 2 minus it.
private float along(float way, float ticks, float length, float start)
{
    const u = ticks / length;
    return way * (start * u + (1 - start) * u * u);
}

unittest // The caster's touches nobody: immunity, costs, combat and random draws
{
    auto w = arena(10, caster);
    auto a = &w.unit(first), b = &w.unit(other);
    trigger(w, *b, SpellId(10), other); // Ice Block
    const random = w.random;
    const powers = a.powers;
    const count = a.auras.length;
    const spell = SpellId(69);
    assert(w.rules.needsTarget(spell) && !w.rules.isHarmful(spell));
    auto events = step(w, [use(first, 69)]);
    assert(events.length == 1 && events[0].match!((CastLaunched e) =>
        e.target == other && e.spell == spell, (const _) => false));
    assert(a.powers == powers && !a.attacking && a.globalCooldownEnds == Tick.init);
    assert(!a.inCombat && !b.inCombat && a.auras.length == count && w.random == random);
    assert(cooldownEnds(w, *a, w.rules.spell(spell)) == w.now + Ticks(900));
    // 15 yards in 27 ticks. The first at 1.8 - 0.8 / 27 of the average 5/9 yard.
    assert(abs(a.body_.position.x + 5.983539f) < 0.0001f);
    assert(b.body_.position.x == 5);
    b.body_.position.y = 5; // no tracking
    play(w, 12);
    assert(abs(a.body_.position.x + 5 + along(15, 13, 27, 1.8f)) < 0.001f);
    play(w, 13);
    assert(a.body_.travel.remaining);
    play(w, 1);
    assert(abs(a.body_.position.x + 20) < 0.001f);
    assert(a.body_.position.y == -3 && !a.body_.travel.remaining);
}

unittest // The melee's: 9 ticks for the tendril, then 8.5 yards at 0.7 a tick = 12.14 ticks
{
    auto w = arena(10);
    auto a = &w.unit(first), b = &w.unit(other);
    const powers = a.powers;
    assert(w.rules.needsTarget(SpellId(68)) && w.rules.isHarmful(SpellId(68)));
    auto run = order(other, Move(Vec3(0, 1, 0), PI));
    play(w, 1, use(first, 68), run);
    assert(a.powers == powers && !a.attacking && a.globalCooldownEnds == Tick.init);
    assert(cooldownEnds(w, *a, w.rules.spell(SpellId(68))) == w.now + Ticks(900));
    play(w, 7);
    assert(!limitsOf(w, *b).held && a.body_.position.x == -5 && a.body_.travel.wait == 1);
    play(w, 1);
    // Nine steps of running before it holds. No root, so nothing diminishes.
    assert(limitsOf(w, *b).held && a.body_.position.x == -5 && !b.diminishing.length);
    assert(abs(b.body_.position.y + 3 - ran(w, 9, other)) < 0.0001f);
    assert(a.inCombat && b.inCombat);
    const held = b.body_.position;
    play(w, 1);
    assert(abs(a.body_.position.x + 4.621176f) < 0.0001f);     // 8.5 x (0.5 / 12.142857 + 0.5 / 12.142857^2)
    play(w, 11);
    assert(a.body_.travel.remaining && limitsOf(w, *b).held && b.body_.position == held);
    play(w, 1);
    // It aims where the enemy stood at the press.
    assert(!a.body_.travel.remaining && abs(a.body_.position.x - 3.5f) < 0.001f && a.body_.position.y == -3);
    assert(!limitsOf(w, *b).held);
    play(w, 1);
    assert(b.body_.position.y > held.y);
}

unittest // A stun during the wait holds nobody. One in flight lets go at once.
{
    foreach (steps; [5, 12])
    {
        auto w = arena(20);
        auto a = &w.unit(first), b = &w.unit(other);
        play(w, steps, use(first, 68));
        assert(limitsOf(w, *b).held == (steps == 12));
        trigger(w, *b, SpellId(61), first);
        assert(!a.body_.travel.remaining);
        const at = a.body_.position;
        play(w, 1);
        assert(!limitsOf(w, *b).held && a.body_.position == at);
        play(w, 20);
        assert(!limitsOf(w, *b).held);
    }
}

unittest // It does not stop a Dash that is under way, but holds from its end
{
    import engine.game.control : Button, MoveInput;
    import engine.core.flags : Flags;

    auto w = arena(20);
    auto b = &w.unit(other);
    play(w, 1, use(first, 68), order(other, Move(Vec3(0, 1, 0), PI)));
    play(w, 2, order(other, UseSpell(SpellId(70), UnitId.init, 7, 0, MoveInput(0, Flags!Button(Button.left), PI / 2))));
    const x = b.body_.position.x;
    play(w, dashSteps(w) - 2);
    assert(b.body_.travel.remaining == 0 && abs(b.body_.position.x - (x - (8 - 2 * dashStep(w)))) < 0.001f);
    const stop = b.body_.position;
    assert(limitsOf(w, *b).held);
    play(w, 3);
    assert(b.body_.position == stop);
}

unittest // inclusive centre distances, ordinary range unchanged, and sight
{
    auto w = arena(8);
    auto a = &w.unit(first), b = &w.unit(other);
    CastFailure check() { return whyNot(w, *a, SpellId(68), other, false); }
    foreach (gap; [4.999f, 5f, 25f, 25.001f])
    {
        a.body_.position.x = -gap / 2;
        b.body_.position.x = gap / 2;
        assert(check() == (gap < 5 || gap > 25 ? CastFailure.outOfRange : CastFailure.none));
        assert(whyNot(w, *b, SpellId(69), first, false) == (gap > 25 ? CastFailure.outOfRange : CastFailure.none));
    }
    // The caster's is an escape: it also works with the enemy in melee range.
    a.body_.position.x = 0;
    b.body_.position.x = 1;
    assert(whyNot(w, *b, SpellId(69), first, false) == CastFailure.none);
    play(w, 27, use(other, 69));
    assert(abs(b.body_.position.x - 16) < 0.001f);
    a.body_.position = Vec3(-12, 6, 0);
    b.body_.position = Vec3(0, 6, 0);
    assert(check() == CastFailure.notInSight);
    a.body_.facing = PI;
    assert(check() == CastFailure.notFacing);
    b.alive = false;
    assert(check() == CastFailure.targetDead);
    b.side = a.side;
    assert(check() == CastFailure.badTarget);
}

unittest // no positive distance, no payment. A later obstruction consumes the launch.
{
    auto w = arena(10, caster);
    auto a = &w.unit(first);
    a.body_.position.x = -22 + w.rules.movement.bodyRadius;
    w.unit(other).body_.position.x = -10;
    assert(whyNot(w, *a, SpellId(69), other, false) == CastFailure.cannotMove);
    play(w, 1, use(first, 69));
    assert(!a.uses.length);
    a.body_.position.x = -21;
    play(w, 1, use(first, 69));
    assert(a.uses.length == 1 && !a.body_.travel.remaining);
    assert(abs(a.body_.position.x + 21.666667) < 0.0001);
}

unittest // a launch moves before takeoff in either command order. Rejection leaves the jump.
{
    foreach (reverse; [false, true])
    foreach (gap; [4, 5])
    {
        auto w = arena(gap);
        auto jump = order(first, Move(Vec3.init, 0, true)), cast_ = use(first, 68);
        step(w, reverse ? [cast_, jump] : [jump, cast_]);
        assert(w.unit(first).tookOff == (gap == 4));
        assert((w.unit(first).body_.travel.remaining > 0) == (gap == 5));
        assert(!w.unit(first).body_.jump);
    }
}

unittest // exact and partial final steps. The first free input can take off.
{
    foreach (ticks; [10, 20])
    foreach (extra; [-0.001f, 0f, 0.001f])
    {
        const gap = ticks * 0.7f + 1.5f + extra;
        auto w = arena(gap);
        auto a = &w.unit(first);
        const steps = 9 + ticks + (extra > 0);     // 9 for the tendril
        play(w, steps - 1, use(first, 68));
        assert(a.body_.travel.remaining);
        auto jump = order(first, Move(Vec3.init, 0, true));
        step(w, [jump]);
        assert(a.travelled && !a.tookOff && !a.body_.travel.remaining);
        assert(abs(a.body_.position.x - (gap / 2 - 1.5f)) < 0.0001f);
        step(w, [jump]);
        assert(!a.travelled && a.tookOff);
    }
}

unittest // at 25 yards the fleeing victim runs for 9 steps before it is held, and is 1.5 yards further away at the end
{
    auto w = arena(25);
    play(w, 43, use(first, 68), order(other, Move(Vec3(1, 0, 0), 0)));
    assert(abs(w.unit(first).body_.position.x - 11) < 0.001);
    assert(abs(w.unit(other).body_.position.x - 12.5f - ran(w, 9, other)) < 0.001 && inMeleeReach(w, w.unit(first), w.unit(other)));
    w = arena(12);
    play(w, 27, use(first, 68), use(other, 69));
    assert(abs(w.unit(first).body_.position.x - 4.5f) < 0.001);
    assert(abs(w.unit(other).body_.position.x - 21) < 0.001);
}

unittest // a cast in progress keeps priority, including the ordinary queue window
{
    auto w = arena(10, caster);
    auto a = &w.unit(first);
    play(w, 1, use(first, 59));
    assert(a.isCasting && whyNot(w, *a, SpellId(69), other, false) == CastFailure.casting);
    const length = castSteps(w, first, SpellId(59));    // it ends on the step after these
    play(w, length - 10, use(first, 69));
    assert(a.isCasting && !a.queued.spell && !a.body_.travel.remaining);
    play(w, 1, use(first, 69));
    assert(a.queued.spell == SpellId(69));
    play(w, 9);
    assert(!a.isCasting && !a.queued.spell && a.body_.travel.remaining && a.body_.position.x == -5);
    play(w, 1);
    assert(abs(a.body_.position.x + 5.983539f) < 0.0001f);
}

unittest // root, stun, slow and death during a move
{
    foreach (id; [78, 61, 60])
    {
        auto w = arena(10);
        auto a = &w.unit(first);
        play(w, 10, use(first, 68));
        const spell = w.rules.spell(SpellId(id));
        const effect = w.rules.effectsOf(spell.id)[$ - 1];
        applyAura(w, other, *a, spell, [AuraEffect(effect.id, effect.min)], 0);
        assert((a.body_.travel.remaining > 0) == (id == 60));
        play(w, 1);
        assert(abs(a.body_.position.x - (id == 60 ? -4.184706f : -4.621176f)) < 0.0001);
    }
    auto w = arena(10);
    play(w, 1, use(first, 68));
    Hit hit = {source: other, target: first, schools: Schools(School.arcane), amount: 1_000_000};
    apply(w, hit);
    assert(!w.unit(first).alive && !w.unit(first).body_.travel.remaining);
}

unittest // a caster displacement cannot accidentally become a hostile shot
{
    import engine.assets.content : Content;
    foreach (id; [68, 69, 70])
    {
        auto rows = Content.named("../..", "free").load!Tables;
        foreach (ref effect; rows.effects)
            if (effect.spell == SpellId(id))
                effect.targets.shape = Shape.target;
        assertThrown!RulesException(new Rules(rows));
    }
}

unittest // a stationary wind-up can start on the first step after travel
{
    auto w = arena(10, caster);
    play(w, 26, use(first, 69));
    play(w, 1, use(first, 59));
    assert(!w.unit(first).isCasting && w.unit(first).travelled);
    play(w, 1, use(first, 59));
    assert(w.unit(first).isCasting && !w.unit(first).travelled);
}
