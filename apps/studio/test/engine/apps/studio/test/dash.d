/// Direction belongs to a request. Displacement belongs to the unit that launched it.
module engine.apps.studio.test.dash;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps, dashStep, dashSteps;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : applyAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum dash = SpellId(70);
private alias Keys = Flags!Button;
private enum ahead = Keys(Button.forward), back = Keys(Button.back);

private Command press(Keys keys = ahead, float facing = 0, uint request = 1)
{
    return order(first, UseSpell(dash, UnitId.init, request, 0, MoveInput(0, keys, facing)));
}

unittest // eight equal distances. No target, combat, cost, global cooldown or random draw.
{
    foreach (who; [melee, caster])
    {
        auto w = duel(who, 1, caster);
        assert(w.rules.directionalSpell(who, 80) == dash && !w.rules.needsTarget(dash));
        assert(!w.rules.directionalSpell(ClassId(1), 80) && !w.rules.directionalSpell(ClassId(2), 80));
        foreach (x; -1 .. 2)
        foreach (y; -1 .. 2)
        {
            if (!x && !y)
                continue;
            Keys keys;
            if (x)
                keys.add(x > 0 ? Button.forward : Button.back);
            if (y)
                keys.add(y > 0 ? Button.left : Button.right);
            auto a = &w.unit(first);
            const start = 0f;
            a.body_ = Body(Vec3(start, -3, 0));
            a.cooldowns = null;
            const powers = a.powers;
            const random = w.random;
            const unit = x && y ? 0.70710678f : 1f;
            auto events = step(w, [press(keys)]);
            assert(events.length == 1 && events[0].match!((CastLaunched e) =>
                e.spell == dash && !e.target, (const _) => false));
            assert(a.powers == powers && !a.attacking && !a.inCombat && !w.unit(other).inCombat);
            assert(w.random == random && a.globalCooldownEnds == Tick.init);
            assert(cooldownEnds(w, *a, w.rules.spell(dash)) == w.now + Ticks(900));
            assert(abs(a.body_.position.x - start - x * unit * 32 / 60) < 0.0001);
            play(w, 13);
            import std.conv : text;
            assert(a.body_.travel.remaining == 1, text(x, " ", y, " ", a.body_));
            play(w, 1);
            assert(!a.body_.travel.remaining && a.travelled);
            assert(abs(a.body_.position.x - start - 8 * x * unit) < 0.0001);
            assert(abs(a.body_.position.y + 3 - 8 * y * unit) < 0.0001);
            play(w, 1, order(first, Move(Vec3.init, 0, true)));
            assert(a.tookOff && !a.travelled);
        }
    }
}

unittest // blocked start, partial stop and a fresh jump, in both command orders
{
    foreach (reverse; [false, true])
    foreach (blocked; [false, true])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        a.body_.position.x = blocked ? -22 + w.rules.movement.bodyRadius : -21;
        auto jump = order(first, Move(Vec3.init, 0, true));
        step(w, reverse ? [press(back), jump] : [jump, press(back)]);
        assert(a.tookOff == blocked && (a.cooldowns.length == 0) == blocked);
        play(w, 1);
        assert(!a.body_.travel.remaining && abs(a.body_.position.x + 21.666667) < 0.0001);
        if (!blocked)
        {
            assert(a.travelled);
            play(w, 1, jump);
            assert(a.tookOff);
        }
    }
    foreach (medium; [Medium.air, Medium.water])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        a.body_.medium = medium;
        assert(whyNot(w, *a, dash, UnitId.init, false, false, MoveInput(0, ahead)) == (medium == Medium.air ? CastFailure.none : CastFailure.cannotMove));
    }
}

private void restrict(World w, uint id)
{
    const spell = w.rules.spell(SpellId(id));
    const effect = w.rules.effectsOf(spell.id)[$ - 1];
    applyAura(w, other, w.unit(first), spell, [AuraEffect(effect.id, effect.min)], 0);
}

unittest // held before launch or interrupted on the way. A slow does not slow it.
{
    foreach (id; [78, 61, 60])
    foreach (during; [false, true])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        if (during)
            play(w, 1, press());
        restrict(w, id);
        const x = a.body_.position.x;
        play(w, 1, press());
        assert((a.body_.travel.remaining != 0) == (id == 60));
        assert(abs(a.body_.position.x - x - (id == 60 ? dashStep(w) : 0)) < 0.0001);
        assert(a.cooldowns.length == (during || id == 60));
    }
}

unittest // a turn after reservation changes facing only. Revalidate at the actual start.
{
    foreach (mode; ["turn", "root", "wall", "cancel", "replace"])
    {
        auto w = duel(caster);
        auto a = &w.unit(first);
        const length = castSteps(w, first, SpellId(59));    // it ends on the step after these
        play(w, length - 9, use(first, 59));
        play(w, 1, press(back, 0, 7));
        assert(a.queued.request == 7 && a.queued.travelInput.buttons == back);
        play(w, 1, press(Keys(Button.forward, Button.back), 0, 8));
        assert(a.queued.request == 7); // an invalid press cannot reserve a slot
        if (mode == "root")
            restrict(w, 78);
        if (mode == "wall")
            a.body_.position.x = -22 + w.rules.movement.bodyRadius;
        if (mode == "cancel")
            play(w, 1, order(first, StopCasting(7)));
        if (mode == "replace")
            play(w, 1, press(ahead, 0, 8));
        play(w, length + 1 - cast(uint) w.now.number, order(first, Move(Vec3.init, PI)));
        assert(!a.queued.spell && !a.isCasting);
        const moves = mode == "turn" || mode == "replace";
        assert((a.body_.travel.remaining > 0) == moves);
        assert((cooldownEnds(w, *a, w.rules.spell(dash)) > w.now) == moves);
        if (moves)
        {
            assert(a.body_.travel.request == (mode == "replace" ? 8 : 7));
            play(w, dashSteps(w));
            assert(abs(a.body_.position.x - (mode == "replace" ? 5 : -11)) < 0.0001);
            assert(abs(a.body_.facing - PI) < 0.0001);
        }
    }
}

unittest // both share a single travel slot but have separate cooldowns
{
    foreach (firstDash; [false, true])
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        w.unit(other).body_.position.x = 7;
        auto lunge = use(first, 68);
        step(w, firstDash ? [press(back), lunge] : [lunge, press(back)]);
        assert(a.cooldowns.length == firstDash && a.uses.length == !firstDash && a.body_.travel.serial == 1);
        assert(abs(a.body_.position.x + 3 - (firstDash ? -dashStep(w) : 0)) < 0.0001);
    }
}

unittest // cooldown at tick 901, normal 24-tick reservation, independent of global recovery
{
    auto w = duel(melee);
    auto a = &w.unit(first);
    a.globalCooldownEnds = Tick(50);
    play(w, 875, press());
    assert(a.body_.travel.serial == 1);
    play(w, 1, press(back, 0, 2));
    assert(!a.queued.spell);
    play(w, 1, press(back, 0, 3));
    assert(a.queued.request == 3);
    play(w, 23);
    assert(a.body_.travel.serial == 1 && a.queued.request == 3);
    play(w, 1);
    assert(a.body_.travel.serial == 2 && a.body_.travel.request == 3);
    play(w, dashSteps(w));
    assert(abs(a.body_.position.x + 3) < 0.0001);
}

unittest // only one learned directional spell per class, with neither range nor anchor
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : assertThrown;
    auto content = Content.named("../..", "free");
    auto rows = content.load!Tables;
    rows.classSpells ~= ClassSpellDef(cast(uint) rows.classSpells.length + 1, melee, dash);
    assertThrown!RulesException(new Rules(rows));
    rows = content.load!Tables;
    foreach (ref row; rows.spells)
        if (row.id == dash)
            row.range = 1;
    assertThrown!RulesException(new Rules(rows));
}
