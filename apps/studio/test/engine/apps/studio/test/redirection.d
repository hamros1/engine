/// Ordinary cost. The decision to give up a hold belongs to a paid launch.
module engine.apps.studio.test.redirection;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum bind = SpellId(56), lash = SpellId(57), beam = SpellId(59);

private bool holds(World w, UnitId source, UnitId victim)
{
    return w.unit(victim).auras.any!(a => a.caster == source && a.spell == bind);
}

private Command press(uint request = 2)
{
    return order(first, UseSpell(lash, other, request));
}

unittest // On the real rows the only link is the one between two active spells.
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : assertThrown;
    const content = Content.named("../..", "free");
    foreach (invalid; [lash, SpellId(53), SpellId(63), SpellId(66), SpellId(60)])
    {
        auto rows = content.load!Tables;
        foreach (ref row; rows.spells)
            if (row.id == lash)
            {
                assert(row.releasesAura == bind);
                row.releasesAura = invalid; // self, damage, passive, stacking, area
            }
        assertThrown!RulesException(new Rules(rows));
    }
}

unittest // One broken condition at a time, starting from the real link.
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : collectException;
    import std.algorithm : canFind;
    foreach (set; ["free", "wow"])
    {
        const content = Content.named("../..", set);
        void rejects(string reason, void delegate(ref Tables) edit)
        {
            auto rows = content.load!Tables;
            edit(rows);
            auto failure = collectException!RulesException(new Rules(rows));
            assert(failure && failure.msg.canFind(reason), reason);
        }

        rejects("single target", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == lash)
                    row.releasesAura = SpellId(60);
            foreach (ref effect; rows.effects)
                if (effect.spell == SpellId(60) && effect.kind == EffectKind.applyAura)
                {
                    effect.targets.shape = Shape.target; // damage still covers the area
                    effect.targets.radius = 0;
                }
        });
        rejects("refundOnMiss", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == SpellId(53))
                    row.releasesAura = bind;
        });
        rejects("itself", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == bind)
                    row.releasesAura = bind;
        });
        rejects("passive", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == SpellId(63))
                    row.releasesAura = bind;
        });
        rejects("passive", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == bind)
                    row.flags.add(SpellFlag.passive);
        });
        rejects("stacking", (ref Tables rows) {
            foreach (ref row; rows.spells)
                if (row.id == bind)
                    row.maxStacks = 2;
        });
    }
}

unittest // A real Beam, a fake and a failed hit cost exactly the same.
{
    foreach (set; ["free", "wow"])
    foreach (cancel; [false, true])
    foreach (miss; [false, true])
    {
        auto w = duel(melee, 2, caster, set);
        auto a = &w.unit(first);
        auto b = &w.unit(other);
        a.powers[Power.energy].parts = 50 * powerUnit;
        play(w, 60, use(first, 56), order(other, UseSpell(beam, first, 9)));
        assert(holds(w, first, other) && b.isCasting && a.powers[Power.energy].whole == 45);
        w.random = Random(miss ? 219 : 1); // first roll 44 or 8737 of 10,000
        auto expected = w.random;
        const roll = expected.below(10_000);
        assert(roll == (miss ? 44 : 8737)); // 5% less 147 x 0.0304971%
        Command[] commands;
        if (cancel)
            commands ~= order(other, StopCasting(9));
        commands ~= [press(), order(first, StopAttack())];
        play(w, 1, commands);
        assert(w.random == expected); // release itself rolls nothing
        assert(!holds(w, first, other) && b.isCasting == (miss && !cancel));
        assert(a.powers[Power.energy].whole == 20 && cooldownEnds(*a, w.rules.spell(lash)) == Tick(661));
        assert(b.lockedUntil[School.arcane] == (cancel || miss ? Tick.init : Tick(361)));
        assert(b.diminishing[0].active == 0 && b.diminishing[0].resets == Tick(961));
        string events;
        foreach (ref event; w.events)
            event.match!(
                (const CastLaunched e) { assert(e.request == 2); events ~= "launch "; },
                (const AuraRemoved e) { assert(e.reason == AuraEnd.removed); events ~= "end "; },
                (const SpellLanded e) { assert(e.outcome == (miss ? Outcome.miss : Outcome.hit)); events ~= "roll "; },
                (const _) {});
        assert(events == "launch end roll ");
    }
}

unittest // A second opponent can draw the interrupt. The other root's own expiry still counts.
{
    auto w = duel(melee);
    const ally = w.spawn(melee, 80, 0, Body(Vec3(-2, -3, 0), 0));
    const second = w.spawn(caster, 80, 1, Body(Vec3(0, -2, 0), PI));
    play(w, 1, use(first, 56), order(ally, UseSpell(bind, other)));
    assert(holds(w, first, other) && holds(w, ally, other));
    assert(w.unit(other).diminishing[0].active == 2);
    w.unit(other).body_.position.x = 6; // no longer in reach
    play(w, 1, order(first, UseSpell(lash, second)));
    assert(!holds(w, first, other) && holds(w, ally, other));
    assert(w.unit(first).attacking == second);
    play(w, 118);
    assert(limitsOf(w, w.unit(other)).held && w.unit(other).diminishing[0].active == 1);
    play(w, 1); // tick 121, the second hold lasted half of 240
    assert(!limitsOf(w, w.unit(other)).held && w.unit(other).diminishing[0].resets == Tick(1021));
}

unittest // Target refresh and overlapping victims. No old id or arbitrary first target.
{
    auto w = duel(melee);
    const second = w.spawn(caster, 80, 1, Body(Vec3(0, -2, 0), PI));
    trigger(w, w.unit(first), bind, other);
    const old = w.lastAuraId;
    trigger(w, w.unit(first), bind, other);
    assert(w.lastAuraId > old && w.unit(other).diminishing[0].active == 1);
    trigger(w, w.unit(first), bind, second);
    assert(holds(w, first, other) && holds(w, first, second));
    play(w, 1, press());
    assert(!holds(w, first, other) && !holds(w, first, second));
}

unittest // Eligibility still comes from normal admission. No spend, launch, release or attack on failure.
{
    foreach (reason; [CastFailure.outOfRange, CastFailure.notFacing, CastFailure.notEnoughPower, CastFailure.cooldown])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        play(w, 1, use(first, 56));
        if (reason == CastFailure.outOfRange) w.unit(other).body_.position.x = 3;
        if (reason == CastFailure.notFacing) a.body_.facing = PI;
        if (reason == CastFailure.notEnoughPower) a.powers[Power.energy].parts = 24 * powerUnit;
        if (reason == CastFailure.cooldown) a.cooldowns ~= Cooldown(lash, Tick(27)); // 25 steps away
        const power = a.powers[Power.energy].parts;
        const before = w.random;
        play(w, 1, press());
        assert(w.events.any!(e => e.match!((const CastFailed f) => f.request == 2 && f.reason == reason,
            (const _) => false)));
        assert(holds(w, first, other) && !a.queued.spell && !a.attacking && w.random == before);
        assert(a.powers[Power.energy].parts == power + powerUnit / 3);
    }
}

unittest // Queue with 24 steps left. Movement on the admission step still saw the hold.
{
    foreach (result; ["admit", "cancel", "replace", "range", "power"])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        auto b = &w.unit(other);
        play(w, 1, use(first, 56));
        a.cooldowns ~= Cooldown(lash, Tick(26));
        play(w, 1, press());
        assert(a.queued.request == 2 && holds(w, first, other));
        if (result == "cancel")
            play(w, 1, order(first, StopCasting(2)));
        else if (result == "replace")
        {
            a.cooldowns ~= Cooldown(SpellId(62), Tick(27));
            play(w, 1, order(first, UseSpell(SpellId(62), UnitId.init, 3)));
            assert(a.queued.request == 3);
        }
        else
            play(w, 1, order(first, StopCasting(1))); // wrong identity
        play(w, 22);
        assert(w.now == Tick(25) && holds(w, first, other));
        if (result == "range") b.body_.position.x = 3;
        if (result == "power") a.powers[Power.energy].parts = 24 * powerUnit;
        const x = b.body_.position.x;
        play(w, 1, order(other, Move(Vec3(1, 0, 0), PI)));
        assert(b.body_.position.x == x && holds(w, first, other) == (result != "admit"));
        play(w, 1);
        assert(abs(b.body_.position.x - x - (result == "admit" ? 4.5f / 60 : 0)) < 0.00001);
        assert(!a.queued.spell && a.attacking == (result == "admit" ? other : UnitId.init));
    }
}

unittest // A different root spell from the same source must also survive.
{
    import engine.game.auras : applyAura;
    auto w = duel(melee);
    play(w, 1, use(first, 56));
    const nova = SpellId(5);
    foreach (ref effect; w.rules.effectsOf(nova))
        if (effect.aura == AuraKind.root)
            applyAura(w, first, w.unit(other), w.rules.spell(nova), [AuraEffect(effect.id)], 0);
    play(w, 1, press(), order(first, StopAttack()));
    assert(!holds(w, first, other) && limitsOf(w, w.unit(other)).held);
    assert(w.unit(other).diminishing[0].active == 1);
}

unittest // Ordinary attacks and movement neither retrieve nor redirect a hold.
{
    auto w = duel(melee);
    const far = w.spawn(caster, 80, 1, Body(Vec3(6, -3, 0), PI));
    play(w, 60, use(first, 56));
    play(w, 1, use(first, 53), order(first, StopAttack()));
    assert(holds(w, first, other) && w.unit(first).powers[Power.energy].whole == 60);
    play(w, 1, order(first, UseSpell(SpellId(68), far)));
    assert(w.unit(first).travelled && holds(w, first, other));
}

unittest // Reversing two legal launches changes which control is still active.
{
    foreach (lashFirst; [false, true])
    {
        auto w = duel(melee, 2);
        w.unit(first).powers[Power.energy].parts = 50 * powerUnit;
        play(w, 1, use(other, 59), lashFirst ? press(1) : use(first, 56),
            lashFirst ? use(first, 56) : press(), order(first, StopAttack()));
        assert(w.unit(first).powers[Power.energy].whole == 0);
        assert(w.unit(other).lockedUntil[School.arcane] == Tick(301));
        assert(holds(w, first, other) == lashFirst);
    }
}

unittest // The expiry step still offers a hold to release. One step later Lash pays normally.
{
    foreach (onExpiry; [false, true])
    {
        auto w = duel(melee);
        play(w, onExpiry ? 240 : 241, use(first, 56));
        assert(holds(w, first, other) == onExpiry);
        play(w, 1, press(), order(first, StopAttack()));
        assert(!holds(w, first, other) && w.unit(first).powers[Power.energy].whole == 75);
        assert(w.events.any!(e => e.match!((const AuraRemoved a) => a.reason == AuraEnd.removed,
            (const _) => false)) == onExpiry);
    }
}

unittest // Death removes incoming holds. Outgoing control expires on its own.
{
    import engine.game.damage : apply, Hit;
    foreach (victimDies; [false, true])
    {
        auto w = duel(melee);
        w.spawn(melee, 80, 0, w.unit(first).body_);
        w.spawn(caster, 80, 1, w.unit(other).body_);
        play(w, 1, use(first, 56));
        Hit lethal = {source: victimDies ? first : other, target: victimDies ? other : first,
            schools: Schools(School.physical), outcome: Outcome.hit, amount: 100_000};
        apply(w, lethal);
        assert(!w.unit(lethal.target).alive && holds(w, first, other) == !victimDies);
        play(w, 1, press());
        assert(holds(w, first, other) == !victimDies && !w.unit(first).attacking);
        play(w, 239);
        assert(!holds(w, first, other));
    }
}

unittest // Two actual links. Speculation cannot end the hold, even on a predicted hit.
{
    import engine.apps.studio.test.online : Pair;
    import engine.core.input : Key;
    import engine.protocol.messages : CastResult;
    foreach (set; ["free", "wow"])
    foreach (retreat; [false, true])
    {
        auto pair = new Pair(true, melee, caster, 3, set);
        pair.run(5);
        pair.key(0, Key.tab);
        pair.run(24);
        pair.key(0, Key.digit4); // 70
        pair.run(20);
        if (retreat) pair.key(0, Key.s);
        pair.run(50);
        if (retreat)
        {
            pair.key(0, Key.s, false);
            pair.key(0, Key.w);
        }
        pair.run(16);
        // Returning to 4.958 yards locally, still 5.192 at the server's check.
        const victim = pair.connections[1].client.world.area.you;
        foreach (link; pair.connections)
            assert(hasAura(link.view.world, link.view.world.unit(link.view.local(victim)), AuraKind.root));
        pair.key(0, Key.digit5);
        pair.run(1);
        assert(!pair.windows[0].screen.slots[4].cooldownLeft); // off the global cooldown, no answer yet
        foreach (link; pair.connections)
            assert(hasAura(link.view.world, link.view.world.unit(link.view.local(victim)), AuraKind.root));
        int answers;
        foreach (_; 0 .. 24)
        {
            pair.run(1);
            foreach (answer; pair.connections[0].client.world.answers)
            {
                assert(answer.request == 2 && answer.result == (retreat ? CastResult.outOfRange : CastResult.done));
                ++answers;
            }
        }
        assert(answers == 1);
        foreach (link; pair.connections)
            assert(hasAura(link.view.world, link.view.world.unit(link.view.local(victim)), AuraKind.root) == retreat);
        assert((pair.windows[0].screen.slots[4].cooldownLeft > 0) == !retreat);
    }
}

unittest // Immediate Lash precedes cast completion. A queued one runs in unit rotation.
{
    foreach (fast; [false, true])
    foreach (queued; [false, true])
    foreach (start; [1, 2])
    {
        auto w = duel(melee, 2);
        if (start == 2) play(w, 1);
        if (fast)
            foreach (_; 0 .. 3)
                trigger(w, w.unit(other), SpellId(67), other);
        play(w, 1, use(first, 56), use(other, 59));
        const finish = start + (fast ? 61 : 122);
        assert(w.unit(other).cast_.ends == Tick(finish));
        play(w, finish - start - 2);
        if (queued)
        {
            w.unit(first).cooldowns ~= Cooldown(lash, Tick(finish));
            play(w, 1, press());
            assert(w.unit(first).queued.request == 2 && holds(w, first, other));
            play(w, 1);
        }
        else
        {
            play(w, 1);
            play(w, 1, press(), press(3));
        }
        // On odd ticks the second fighter finishes before the first can leave the queue.
        const finished = queued && finish % 2;
        int lashes, beams, releases;
        foreach (ref event; w.events)
            event.match!(
                (const CastLaunched e) { lashes += e.spell == lash; beams += e.spell == beam; },
                (const AuraRemoved e) { releases += e.spell == bind; },
                (const _) {});
        assert(lashes == 1 && releases == 1 && beams == finished && !holds(w, first, other));
        assert(w.unit(other).lockedUntil[School.arcane] == (finished ? Tick.init : Tick(finish + 300)));
        assert(w.unit(first).powers[Power.energy].whole == (fast ? 70 : 75));
    }
}

unittest // An idle opponent can avoid the blow. Ice Block on a second target also cannot save the grip.
{
    foreach (expected; [Outcome.dodge, Outcome.parry, Outcome.immune])
    {
        auto w = duel(melee, 1, melee);
        auto target = other;
        if (expected == Outcome.immune)
        {
            target = w.spawn(ClassId(1), 80, 1, Body(Vec3(0, -2, 0), PI));
            trigger(w, w.unit(target), SpellId(10), target);
        }
        play(w, 1, use(first, 56));
        assert(holds(w, first, other));
        // Miss ends at 0.52%, dodge near 27.8%, parry near 32.8%. Rolls 1.96% and 29.20%.
        w.random = Random(expected == Outcome.dodge ? 14 : 10);
        play(w, 1, order(first, UseSpell(lash, target, 2)), order(first, StopAttack()));
        assert(w.events.any!(e => e.match!((const SpellLanded hit) =>
            hit.target == target && hit.spell == lash && hit.outcome == expected, (const _) => false)));
        assert(!holds(w, first, other) && w.unit(first).powers[Power.energy].whole == 50);
    }
}

unittest // An unpaid trigger and Impale's immunity to interrupts are independent of release.
{
    auto w = duel(melee, 1, melee);
    play(w, 1, use(first, 56), use(other, 55));
    assert(w.unit(other).isCasting && holds(w, first, other));
    trigger(w, w.unit(first), lash, other);
    assert(w.unit(other).isCasting && holds(w, first, other));
    w.random = Random(1);
    play(w, 1, press(), order(first, StopAttack()));
    assert(w.events.any!(e => e.match!((const SpellLanded hit) =>
        hit.spell == lash && hit.outcome == Outcome.hit, (const _) => false)));
    assert(w.unit(other).isCasting && !holds(w, first, other));
    assert(w.unit(other).lockedUntil[School.physical] == Tick.init);
}

unittest // A blocked fourth root does not give the attacker ownership of an ally's current copy.
{
    auto w = duel(melee);
    const ally = w.spawn(melee, 80, 0, w.unit(first).body_);
    foreach (_; 0 .. 3)
    {
        w.random = Random(1);
        trigger(w, w.unit(ally), bind, other);
    }
    const last = w.lastAuraId;
    w.random = Random(1);
    play(w, 1, use(first, 56));
    assert(w.events.any!(e => e.match!((const AuraBlocked blocked) => blocked.spell == bind, (const _) => false)));
    assert(w.lastAuraId == last && !holds(w, first, other));
    play(w, 1, press(), order(first, StopAttack()));
    assert(holds(w, ally, other) && w.unit(other).diminishing[0].active == 1);
}
