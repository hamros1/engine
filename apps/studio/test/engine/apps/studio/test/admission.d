/// Cast admission and interrupt priority with both living weapon builds.
module engine.apps.studio.test.admission;

import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.defs : ClassId, School, SpellId;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit : Medium, UnitId;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3);
private enum first = UnitId(1), other = UnitId(2);
private enum bind = SpellId(56), fast = SpellId(67), instant = SpellId(66);
private enum leap = Move(Vec3.init, 0, true);

unittest // A rooted caster cannot hide from Lash by asking for an impossible jump.
{
    foreach (set; ["free", "wow"])
    foreach (casterFirst; [false, true])
    foreach (jump; [false, true])
    {
        auto w = duel(caster, 1, melee, set);
        trigger(w, w.unit(other), bind, first);
        assert(limitsOf(w, w.unit(first)).held);
        auto commands = [use(first, 59)];
        if (jump)
            commands = order(first, leap) ~ commands;
        auto lash = use(other, 57);
        auto events = step(w, casterFirst ? commands ~ lash : lash ~ commands);
        int starts, stops;
        foreach (ref event; events)
            event.match!(
                (const CastStarted e) { assert(e.caster == first); ++starts; },
                (const CastStopped e) { assert(e.by == other); ++stops; },
                (const _) {});
        const unit = w.unit(first);
        assert(!unit.tookOff && unit.body_.medium == Medium.ground);
        assert(starts == 1 && stops == casterFirst && unit.isCasting == !casterFirst);
        // Lash locks the school for 5000 ms, starting on tick 1.
        assert(unit.lockedUntil[School.arcane] == Tick(casterFirst ? 301 : 0));
    }
}

unittest // Removing the root later in the command list permits actual takeoff to stop the bar.
{
    // Two Fire Blasts together exceed Frost Nova's 10% break threshold.
    auto w = duel(caster, 1, ClassId(1));
    auto third = w.spawn(ClassId(1), 80, 1, w.unit(other).body_);
    trigger(w, w.unit(other), SpellId(5), first);
    assert(limitsOf(w, w.unit(first)).held);
    auto events = step(w, [order(first, leap), use(first, 59), use(other, 4), use(third, 4)]);
    bool started, stopped;
    foreach (ref event; events)
        event.match!(
            (const CastStarted e) { started = true; },
            (const CastStopped e) { assert(started && e.by == first); stopped = true; },
            (const _) {});
    assert(stopped && w.unit(first).tookOff && !w.unit(first).isCasting);
}

unittest // Both command orders use the actual modified cast time.
{
    foreach (set; ["free", "wow"])
    foreach (jumpFirst; [false, true])
    foreach (isInstant; [false, true])
    {
        auto w = duel(isInstant ? melee : caster, 1, caster, set);
        auto bonus = isInstant ? instant : fast;
        foreach (_; 0 .. 3)
            trigger(w, w.unit(first), bonus, first);
        auto jump = order(first, leap);
        auto castSpell = use(first, isInstant ? 55 : 59);
        auto events = step(w, jumpFirst ? [jump, castSpell] : [castSpell, jump]);
        int launches, refused;
        foreach (ref event; events)
            event.match!(
                (const CastStarted e) { assert(false); },
                (const CastLaunched e) { ++launches; },
                (const CastFailed e) { assert(e.reason == CastFailure.moving); ++refused; },
                (const _) {});
        assert(w.unit(first).tookOff && launches == isInstant && refused == !isInstant);
        bool hasBonus;
        foreach (ref aura; w.unit(first).auras)
            hasBonus |= aura.spell == bonus;
        assert(hasBonus == !isInstant);
    }
}

unittest // A bonus present at the request can be removed before the landing decision.
{
    foreach (remove; [false, true])
    {
        auto w = duel(caster, 1, melee);
        step(w, [order(first, leap)]);
        foreach (_; 1 .. 49)
            step(w, null);
        foreach (_; 0 .. 3)
            trigger(w, w.unit(first), fast, first);
        auto commands = [use(first, 59)];
        if (remove)
            commands ~= order(first, CancelAura(fast));
        step(w, commands);
        auto running = w.unit(first).cast_;
        assert(w.unit(first).body_.medium == Medium.ground && running.spell == SpellId(59));
        // Haste 1.2391 gives 2017 or 1008 ms. Round up at 60 ticks per second.
        assert(running.bonuses.length == !remove && running.length.count == (remove ? 122 : 61));
    }
}
