/// Cast starts at the movement boundary, using the ordinary arena and baseline spells.
module engine.game.test.admission;

import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : updateCast, whyNot;
import engine.game.defs : Power;
import engine.game.events;
import engine.game.mapdata : buildCollision, MapSolidDef, SolidKind;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;

private Command ask(uint request, string name = "frostbolt") @safe
{
    return order(first, UseSpell(spell(name), second, request));
}

private Command jump() @safe
{
    return order(first, Move(Vec3.init, 0, true));
}

private World falling() @safe
{
    auto w = duel(withoutLuck(), mage, rogue, 4);
    // 2 * 7.9555 / 19.2911 seconds. Still in the air at step 49, grounded on 50.
    step(w, [jump()]);
    foreach (_; 1 .. 49)
        step(w, null);
    assert(w.unit(first).body_.medium == Medium.air);
    return w;
}

@safe unittest
{
    foreach (commands; [[ask(1), jump()], [jump(), ask(1)]])
    {
        auto w = duel(withoutLuck(), mage, rogue, 4);
        const mana = w.unit(first).powers[Power.mana].whole;
        auto events = step(w, commands);
        assert(events.length == 1 && events.only!CastFailed == [CastFailed(first, spell("frostbolt"), CastFailure.moving, 1)]);
        assert(w.unit(first).tookOff && w.unit(first).globalCooldownEnds == Tick.init);
        assert(w.unit(first).powers[Power.mana].whole == mana && !w.unit(first).queued.spell);
        foreach (_; 1 .. 48)
            step(w, null);
        assert(step(w, [ask(2)]).only!CastFailed[0].reason == CastFailure.moving);
        assert(step(w, [ask(3)]).only!CastStarted[0].request == 3 && w.now == Tick(50));
    }
}

@safe unittest // The interrupt reveals even a spurious deferral. No facing or direction may leak through either.
{
    foreach (invalid; [Move(Vec3(float.nan, 0, 0), 2, true), Move(Vec3(0, float.infinity, 0), 2, true),
        Move(Vec3(0, 0, -float.infinity), 2, true), Move(Vec3(1, 0, 0), float.nan, true)])
    {
        auto w = duel(withoutLuck(), mage, rogue, 4);
        step(w, null); // in every even step the first unit goes first
        auto events = step(w, [ask(1), order(first, invalid), use(second, "kick", first)]);
        assert(events.only!CastStarted.length == 1 && events.only!CastStopped[0].by == second);
        assert(!w.unit(first).tookOff && w.unit(first).body_ == Body.init);
    }
}

@safe unittest // Movement wins on completion too. A ready queued cast has the same start check.
{
    foreach (queued; [false, true])
    {
        auto w = duel(withoutLuck(), mage, rogue, 4);
        step(w, [ask(1)]);
        auto caster = &w.unit(first);
        while (w.now + Ticks(2) < caster.cast_.ends)
            step(w, null);
        if (queued)
            step(w, [ask(2)]);
        else
            step(w, null);
        assert(!!caster.queued.spell == queued);
        auto events = step(w, [jump()]);
        assert(events.only!CastStopped.length == 1 && !events.only!CastLaunched.length);
        assert(!caster.isCasting && !caster.queued.spell && caster.globalCooldownEnds == w.now);
        if (queued)
            assert(events.only!CastFailed == [CastFailed(first, spell("frostbolt"), CastFailure.moving, 2)]);
    }
}

@safe unittest // Isolate the takeoff fact. The current upward impulse cannot land in its own step.
{
    auto w = duel(withoutLuck(), mage, rogue, 4);
    step(w, [ask(1)]);
    auto caster = &w.unit(first);
    caster.tookOff = true;
    caster.queued = Cast(spell("fireball"), second);
    w.events = null;
    updateCast(w, *caster);
    assert(w.events.only!CastStopped.length == 1 && !caster.isCasting);
    assert(w.events.only!CastFailed[0].reason == CastFailure.moving && !caster.queued.spell);
    assert(whyNot(w, *caster, spell("frostbolt"), second, false, true) == CastFailure.moving);
    assert(whyNot(w, *caster, spell("ice_lance"), second, false, true) == CastFailure.none);
    assert(step(w, [ask(3)]).only!CastStarted.length == 1); // last tick's takeoff has no say
}

@safe unittest // The same real low ceiling as in moving.d, with a new and a running cast.
{
    auto arena = smallArena();
    auto rules = new Rules(withoutLuck());
    arena.solids ~= MapSolidDef(0, SolidKind.box, Vec3(-30, 0, rules.movement.bodyHeight + 0.05f), Vec3(4,4,1));
    foreach (running; [false, true])
    {
        auto w = new World(rules, buildCollision(arena), elimination, 1);
        w.spawn(mage, 80, 0, Body(Vec3(-30, 0, 0)));
        w.spawn(rogue, 80, 1, Body(Vec3(-26, 0, 0)));
        if (running)
            step(w, [ask(1)]);
        auto events = step(w, running ? [jump()] : [jump(), ask(1)]);
        assert(w.unit(first).tookOff && w.unit(first).body_.medium == Medium.air);
        assert(!w.unit(first).isCasting && !events.only!CastStarted.length);
        if (running)
            assert(events.only!CastStopped.length == 1);
        else
            assert(events.only!CastFailed[0].reason == CastFailure.moving);
    }
}

@safe unittest // A newer qualifying press takes the queue even if cancelled. A failed one does not.
{
    foreach (left; [24, 25])
    foreach (cancel; [false, true])
    {
        auto w = falling();
        w.unit(first).cooldowns ~= Cooldown(spell("fire_blast"), Tick(50 + left));
        auto commands = [ask(1), ask(2, "fire_blast")];
        if (cancel)
            commands ~= order(first, StopCasting(2));
        step(w, commands);
        assert(w.unit(first).isCasting == (left == 25));
        assert(w.unit(first).queued.request == (left == 24 && !cancel ? 2 : 0));
    }
}

@safe unittest // All positions and priorities are checked again after movement.
{
    auto w = falling();
    auto events = step(w, [ask(1), ask(2)]);
    assert(events.only!CastStarted[0].request == 1 && events.only!CastFailed[0].request == 2);
    w = falling();
    events = step(w, [ask(1), ask(2, "ice_lance")]);
    assert(events.only!CastLaunched[0].request == 2 && !events.only!CastStarted.length);
    assert(events.only!CastFailed[0].reason == CastFailure.globalCooldown);
    w = falling();
    events = step(w, [ask(1), order(first, Move(Vec3(1, 0, 0)))]);
    assert(events.only!CastFailed[0].reason == CastFailure.moving);
    w = falling();
    events = step(w, [ask(1), order(first, Move(Vec3.init, 3.14f))]);
    assert(events.only!CastFailed[0].reason == CastFailure.notFacing);
    w = falling();
    w.unit(first).powers[Power.mana].parts = 0;
    assert(step(w, [ask(1)]).only!CastFailed[0].reason == CastFailure.notEnoughPower);
}

@safe unittest // In deep water a jump cannot hide an interruptible cast. At the surface it takes off.
{
    auto rules = new Rules(withoutLuck());
    auto map = buildCollision(smallArena());
    foreach (z; [-3f, -1.9f])
    {
        auto w = new World(rules, map, elimination, 1);
        w.spawn(mage, 80, 0, Body(Vec3(0, -20, z)));
        w.spawn(rogue, 80, 1, Body(Vec3(2, -20, z), 3.141593f));
        step(w, null);
        assert(w.unit(first).body_.medium == Medium.water);
        auto events = step(w, [jump(), ask(1), use(second, "kick", first)]);
        assert(w.unit(first).tookOff == (z > -2));
        if (z > -2)
        {
            assert(!events.only!CastStarted.length && !events.only!CastStopped.length);
            assert(events.only!CastFailed[0].reason == CastFailure.moving);
        }
        else
            assert(events.only!CastStarted.length == 1 && events.only!CastStopped[0].by == second);
    }
}
