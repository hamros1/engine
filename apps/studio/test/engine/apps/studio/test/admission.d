/// Cast admission and interrupt priority with both living weapon builds.
module engine.apps.studio.test.admission;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : castMs, lastingSteps, stepsOf;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.defs : ClassId, School, SpellId;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit : Medium, UnitId;
import engine.protocol.messages : CastResult;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3);
private enum first = UnitId(1), other = UnitId(2);
private enum bind = SpellId(56), fast = SpellId(67), instant = SpellId(66);
private enum leap = Move(Vec3.init, 0, true);

unittest // A rooted caster cannot hide from Lash by asking for an impossible jump.
{
    foreach (casterFirst; [false, true])
    foreach (jump; [false, true])
    {
        auto w = duel(caster, 1, melee);
        trigger(w, w.unit(other), bind, first);
        assert(limitsOf(w, w.unit(first)).held);
        auto commands = [use(first, 59)];
        if (jump)
            commands = order(first, leap) ~ commands;
        auto lash = use(other, 57);
        // Whoever goes first changes with every step: the first unit in the even ones.
        if (casterFirst)
            step(w, null);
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
        // Lash locks the school from tick 2.
        assert(unit.lockedUntil[School.arcane] == Tick(casterFirst ? 2 + lastingSteps(w, SpellId(57)) : 0));
    }
}

unittest // Removing the root later in the command list permits actual takeoff to stop the bar.
{
    // Two Bursts together, 54,080, exceed Frost Nova's threshold of 10% of 300,000. One does not.
    auto w = duel(caster, 1, caster);
    auto third = w.spawn(caster, 80, 1, w.unit(other).body_);
    trigger(w, w.unit(other), SpellId(5), first);
    assert(limitsOf(w, w.unit(first)).held);
    // The first unit goes first in the even steps.
    play(w, 1);
    auto events = step(w, [order(first, leap), use(first, 59), use(other, 60), use(third, 60)]);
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
    foreach (jumpFirst; [false, true])
    foreach (isInstant; [false, true])
    {
        auto w = duel(isInstant ? melee : caster, 1, caster);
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
        const slow = castMs(w, first, SpellId(59));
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
        assert(running.bonuses.length == !remove && running.length.count == stepsOf(remove ? slow : slow / 2));
    }
}

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

unittest // An unsampled jump changes only wind-up prediction. Both requests leave in the key frame.
{
    foreach (attack; [false, true])
    {
        auto pair = new Pair(false, caster, melee, 12, "free");
        press(pair, Key.tab);
        auto client = &pair.connections[0].client;
        press(pair, Key.space);
        press(pair, attack ? Key.digit1 : Key.digit3);
        assert(!client.world.own.movementUncertain && !client.world.casts.shown.spell);
        assert((client.world.casts.shown.globalLeft(client.nowMs) > 0) == attack);
        assert(client.world.casts.canStop == !attack);
        if (!attack)
        {
            press(pair, Key.escape);
            press(pair, Key.escape);
            assert(pair.windows[0].screen.hasTarget);
        }
        pair.run(1);
        assert(client.world.own.state.body_.medium == Medium.air);
        pair.run(4);
        assert(!client.world.casts.shown.spell && !client.world.casts.canStop);
    }
}

unittest // Time the key relative to actual takeoff. Read the authority and both views separately.
{
    foreach (delay; [false, true])
    foreach (frame; [48, 49, 56])
    {
        auto pair = new Pair(delay, caster, melee, 12, "free");
        auto client = &pair.connections[0].client;
        auto w = pair.matches.stateOf(client.welcome.session);
        auto own = UnitId(client.world.area.you);
        press(pair, Key.tab);
        press(pair, Key.space);
        long tookOff, landed, pressed, answered, firstBar, secondBar;
        int answers;
        CastResult result;
        foreach (i; 1 .. 110)
        {
            pair.run(1);
            if (w.unit(own).tookOff)
                tookOff = w.now.number;
            if (tookOff && !landed && w.unit(own).body_.medium == Medium.ground)
                landed = w.now.number;
            if (i == frame)
            {
                pressed = w.now.number;
                const airborne = client.world.own.state.body_.medium == Medium.air;
                // With delay the owner has one more simulated step on frame 49.
                assert(airborne == (frame == 48 || (frame == 49 && !delay)));
                press(pair, Key.digit3);
                if (airborne)
                    assert(client.world.casts.canStop && !client.world.casts.shown.spell &&
                        !client.world.casts.shown.globalLeft(client.nowMs));
            }
            if (!firstBar && client.world.casts.shown.spell)
                firstBar = w.now.number;
            if (!secondBar && pair.connections[1].client.world.units[client.world.area.you].casting.spell)
                secondBar = w.now.number;
            foreach (answer; client.world.answers)
            {
                assert(answer.request == 1);
                ++answers;
                answered = answer.tick;
                result = answer.result;
            }
        }
        // The direct press on frame 49 is processed two steps later. With
        // seeds 31/32 the delayed press takes eight. Both land on tick 91.
        // The simulated send on frame 48 arrives one step earlier in its delay cycle.
        const gap = delay ? (frame == 48 ? 7 : 8) : 2;
        assert(answered == pressed + gap);
        assert(tookOff && landed == tookOff + 49 && answers == 1);
        assert(answered == landed + frame - 49 - (delay && frame == 48 ? 1 : 0));
        if (frame == 48)
            assert(!firstBar && !secondBar);
        else
        {
            // A grounded prediction keeps the immediate bar. A descending
            // owner waits for CastStarted, as does the observer.
            assert(firstBar == (frame == 49 && !delay ? answered : pressed));
            assert(secondBar == answered + (delay ? 7 : 0));
        }
        const accepted = frame >= 49;
        assert(result == (accepted ? CastResult.done : CastResult.moving));
        assert(w.unit(own).isCasting == accepted && !!client.world.casts.shown.spell == accepted);
        assert(!!pair.connections[1].client.world.units[client.world.area.you].casting.spell == accepted);
    }
}

unittest // An ordinary ascent still fails locally. A disputed one is covered in uncertain.d.
{
    auto pair = new Pair(false, caster, melee, 12, "free");
    press(pair, Key.tab);
    press(pair, Key.space);
    pair.run(3);
    auto client = &pair.connections[0].client;
    assert(client.world.own.state.body_.velocity.z > 0 && !client.world.own.movementUncertain);
    press(pair, Key.digit3);
    assert(!client.world.casts.canStop);
    foreach (_; 0 .. 10)
    {
        pair.run(1);
        assert(!client.world.answers.length && !client.world.casts.shown.spell);
    }
}
