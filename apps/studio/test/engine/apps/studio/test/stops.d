/// Actor order and reservation ownership with real wind-ups, interrupts and stored uses.
module engine.apps.studio.test.stops;

import engine.apps.studio.test.livingweapon : duel, order;
import engine.apps.studio.test.rows : castMs, stepsOf;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3);
private enum one = UnitId(1), two = UnitId(2);
private enum beam = SpellId(59), shard = SpellId(65), pin = SpellId(61), lash = SpellId(57), core = SpellId(72);
private enum run = Move(Vec3(1, 0, 0)), still = Move.init;

private World waiting(SpellId spell = beam)
{
    auto w = duel(caster, 1, melee);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    step(w, [order(one, run), order(one, UseSpell(spell, two, 1, 42))]);
    assert(w.unit(one).waitingStop.request == 1 && !w.unit(one).isCasting);
    assert(w.unit(one).globalCooldownEnds == Tick.init && !w.unit(one).cooldowns.length);
    return w;
}

private uint count(T)(World w, uint request)
{
    uint n;
    foreach (ref event; w.events)
        event.match!((const T e) { n += e.request == request; }, (const _) {});
    return n;
}

unittest // Both at the press and on the stop tick, the newer legal instant wins.
{
    foreach (atStop; [false, true])
    foreach (valid; [false, true])
    {
        auto w = waiting();
        const newer = order(one, UseSpell(shard, valid ? two : one, 2));
        if (!atStop)
            step(w, [order(one, run), newer]);
        else
            step(w, [order(one, still), newer, order(one, ResolveStop(1, true))]);
        assert(count!CastLaunched(w, 2) == valid && count!CastFailed(w, 2) == !valid);
        if (!atStop)
            step(w, [order(one, still), order(one, ResolveStop(1, true))]);
        assert(count!CastStarted(w, 1) == !valid && !w.unit(one).waitingStop.request);
        assert(w.unit(one).isCasting == !valid);
    }
}

unittest // At 34 yards Pin can reserve before the range check. At 33 it can also launch.
{
    foreach (gap; [33, 34])
    foreach (cancel; [false, true])
    foreach (queueFirst; [false, true])
    {
        auto w = duel(caster, 1, melee);
        auto a = &w.unit(one);
        w.now = Tick(1499);
        a.cooldowns ~= Cooldown(pin, Tick(1503));
        void place()
        {
            a.body_.position = Vec3(-17, -3, 0);
            w.unit(two).body_.position = Vec3(gap - 17, -3, 0);
        }
        place();
        const aim = order(one, UseSpell(beam, two, queueFirst ? 2 : 1, 42));
        const reserve = order(one, UseSpell(pin, two, queueFirst ? 1 : 2));
        step(w, [order(one, run), queueFirst ? reserve : aim]);
        assert(!!a.waitingStop.request == !queueFirst);
        place();
        step(w, [order(one, run), queueFirst ? aim : reserve]);
        assert(!a.waitingStop.request && a.queued.spell == pin);
        assert(count!CastFailed(w, 2) == queueFirst);
        place();
        auto commands = [order(one, still)];
        if (cancel)
            commands ~= order(one, StopCasting(a.queued.request));
        step(w, commands);
        assert(w.now == Tick(1502) && !a.isCasting && !!a.queued.spell == !cancel);
        place();
        step(w, null);
        assert(w.now == Tick(1503));
        const id = queueFirst ? 1 : 2;
        assert(count!CastLaunched(w, id) == (!cancel && gap == 33));
        assert(count!CastFailed(w, id) == (!cancel && gap == 34));
        foreach (ref event; w.events)
            event.match!((const CastFailed e) { assert(e.reason == CastFailure.outOfRange); }, (const _) {});
        assert(!a.isCasting && !a.waitingStop.request && !a.queued.spell);
    }
}

unittest // Lash before the caster sees no cast. Lash after the start interrupts normally.
{
    foreach (first; [true, false])
    {
        auto w = waiting();
        if (first)
            step(w, [order(one, run)]);     // the second unit goes first in the odd steps
        const interrupt = order(two, UseSpell(lash, one, 2));
        const stop = [order(one, still), order(one, ResolveStop(1, true))];
        step(w, first ? [interrupt] ~ stop : stop ~ [interrupt]);
        assert(count!CastStarted(w, 1) == 1 && count!CastLaunched(w, 2) == 1);
        assert(w.unit(one).isCasting == first);
        if (first)
        {
            step(w, [order(one, UseSpell(shard, two, 3))]);
            assert(w.unit(one).cast_.request == 1 && count!CastFailed(w, 3) == 1);
        }
    }
}

unittest // Current power, target, cooldown and cast-time bonus decide once, with no second queue.
{
    foreach (change; ["power", "range", "cooldown", "fast"])
    {
        auto w = waiting(change == "power" ? core : beam);
        auto a = &w.unit(one);
        const slow = castMs(w, one, beam);
        if (change == "power")
            a.powers[Power.strain].parts = 0;
        if (change == "range")
            w.unit(two).body_.position.x += 40;
        if (change == "cooldown")
            a.cooldowns ~= Cooldown(beam, Tick(4));
        if (change == "fast")
            foreach (_; 0 .. 3)
                trigger(w, *a, SpellId(67), one);
        step(w, [order(one, still), order(one, ResolveStop(1, true))]);
        assert(!a.waitingStop.request && !a.queued.spell);
        if (change == "fast")
            assert(a.cast_.request == 1 && a.cast_.ends == Tick(2 + stepsOf(slow / 2)));
        else
        {
            assert(!a.isCasting && count!CastFailed(w, 1) == 1);
            step(w, null);
            step(w, null);
            assert(!a.isCasting);
        }
    }
}

unittest // A new wind-up on the actual stop starts now. Escape cannot revive the old one.
{
    foreach (cancel; [false, true])
    {
        auto w = waiting();
        auto commands = [order(one, still), order(one, UseSpell(beam, two, 2))];
        if (cancel)
            commands ~= order(one, StopCasting(2));
        step(w, commands ~ order(one, ResolveStop(1, true)));
        assert(count!CastStarted(w, 2) == 1 && count!CastStarted(w, 1) == 0);
        assert(!w.unit(one).waitingStop.request && w.unit(one).isCasting == !cancel);
    }
}

unittest // A movement failure preceding an insufficient-power failure cannot reserve or replace.
{
    auto w = waiting();
    auto a = &w.unit(one);
    const saved = a.powers[Power.strain];
    a.powers[Power.strain].parts = 0;
    step(w, [order(one, run), order(one, UseSpell(core, two, 2, 43))]);
    assert(count!CastFailed(w, 2) == 1 && a.waitingStop.request == 1);
    a.powers[Power.strain] = saved;
    step(w, [order(one, still), order(one, ResolveStop(1, true))]);
    assert(count!CastStarted(w, 1) == 1);
}
