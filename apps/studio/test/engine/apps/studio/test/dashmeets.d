/// Dash in the air against what the other pages brought: the leaps of the main attacks, natures and long controls. PLANS.md, sections 49, 55, 62 and 66.
module engine.apps.studio.test.dashmeets;

import engine.apps.studio.test.fillers : Case, cases, drain;
import engine.apps.studio.test.given : given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.game.auras : removeAuras;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.step : Command, Move, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.math : abs, PI;

private enum me = UnitId(1), foe = UnitId(2);
private enum melee = ClassId(3), curse = ClassId(9);
private enum slash = SpellId(53), dash = SpellId(70), far = SpellId(566), halfFar = SpellId(572);
private enum SpellId[4] controls = [SpellId(470), SpellId(471), SpellId(472), SpellId(473)];
private enum east = MoveInput(0, Flags!Button(Button.forward), 0);

private Command jump(Vec3 way = Vec3.init) => order(me, Move(way, 0, true));
private Command dashes() => order(me, UseSpell(dash, me, 1, 0, east));

/// So far apart along x, the attacker at -14.
private World apart(ClassId attacker, float gap, const SpellId[] his = null)
{
    auto w = given(attacker, his, curse);
    w.unit(me).body_.position = Vec3(-14, -3, 0);
    w.unit(foe).body_.position = Vec3(-14 + gap, -3, 0);
    return w;
}

private void fall(World w)
{
    foreach (_; 0 .. 120)
        if (w.unit(me).body_.medium == Medium.air)
            play(w, 1);
    assert(w.unit(me).body_.medium == Medium.ground);
}

unittest // The main attacks of both melee and their quick forms leap from the air to three yards. That is no Dash: it stays to be used, once
{
    foreach (ref c; cases[0 .. 2])
        foreach (light; [false, true])
        {
            const context = text(c.class_, " ", light);
            auto w = apart(ClassId(c.class_), 7.5f);
            const b = &w.unit(me).body_;
            if (light)
                drain(w, c);
            play(w, 10, jump());
            assert(b.medium == Medium.air && b.position.z > 1);
            const hits = play(w, 1, use(me, c.heavy.value), order(me, StopAttack()));
            assert(hits.length == 1 && hits[0].spell == (light ? c.light : c.heavy), context);
            play(w, 10);                                 // 4.5 yards at 40 a second are 6.75 steps
            assert(abs(w.unit(foe).body_.position.x - b.position.x - 3) < 0.05f, text(context, " ", b.position.x));
            assert(b.medium == Medium.air && !b.airTravelled && !b.travel.remaining, context);
            if (ClassId(c.class_) != melee)              // the machine's own path is its Rush
                continue;
            play(w, 1, dashes);
            assert(b.airTravelled, context);
            fall(w);
            assert(!b.airTravelled, context);
        }
}

unittest // On the way of a Dash the blow lands where one is, and the Dash goes on. The jump out of it still comes
{
    auto w = apart(melee, 11);
    const b = &w.unit(me).body_;
    play(w, 8, jump());
    play(w, 1, dashes);
    play(w, 6);                                          // 7 of 15 steps: 3.73 yards
    const hits = play(w, 1, use(me, slash.value), order(me, StopAttack()));
    assert(hits.length == 1 && hits[0].spell == slash && b.travel.remaining && !b.travel.forced);
    assert(abs(b.position.x - (-14 + 8 * 8 / 15f)) < 0.01f, text(b.position.x));
    play(w, 1, jump());
    assert(b.airJumped && !b.travel.remaining && abs(b.velocity.x - 12) < 0.001f);
    fall(w);
}

unittest // Far reaches 4 yards further with the blow that wants to be near, its half 2: 12 and 10 instead of 8. After a Dash in the air as on the ground
{
    static struct Reach { SpellId nature; float yards; }
    foreach (r; [Reach(SpellId.init, 8), Reach(halfFar, 10), Reach(far, 12)])
        foreach (over; [-0.3f, 0.3f])
        {
            auto w = apart(melee, 8 + r.yards + over, r.nature == SpellId.init ? null : [r.nature]);
            const b = &w.unit(me).body_;
            play(w, 6, jump());
            play(w, 1, dashes);
            play(w, 14);
            assert(!b.travel.remaining && b.medium == Medium.air && b.airTravelled && abs(b.position.x + 6) < 0.01f);
            const why = whyNot(w, w.unit(me), slash, foe, false);
            assert(why == (over < 0 ? CastFailure.none : CastFailure.outOfRange), text(r, " ", over, " ", why));
            if (over > 0)
                continue;
            play(w, 1, use(me, slash.value), order(me, StopAttack()));
            play(w, 16);                                 // 8.7 yards at most, at 40 a second: 13 steps
            assert(abs(w.unit(foe).body_.position.x - b.position.x - 3) < 0.05f, text(r, " ", b.position.x));
        }
}

unittest // A long control in the middle of a Dash in the air: the way ends, one falls straight down, and neither the press before it nor one under it jumps. Awake again, all is as on any ground
{
    foreach (spell; controls)
    {
        auto w = apart(melee, 20);
        const b = &w.unit(me).body_;
        play(w, 2, jump());
        play(w, 1, jump());                              // the second jump is gone, so that a press waits for the ground
        while (b.velocity.z > 0 || b.position.z > 1.2f)
            play(w, 1);
        play(w, 1, dashes);
        play(w, 2, jump());
        assert(b.travel.remaining && b.remembers, text(spell));
        trigger(w, w.unit(foe), spell, me);
        const at = b.position;
        assert(has(w, me, spell) && !b.travel.remaining && at.z > 0.2f, text(spell));
        foreach (_; 0 .. 60)
        {
            play(w, 1, jump(Vec3(1, 0, 0)));
            assert(b.velocity.z <= 0 && abs(b.position.x - at.x) < 0.05f && abs(b.position.y - at.y) < 0.05f, text(spell));
        }
        assert(b.medium == Medium.ground && !b.remembers && !b.airTravelled && !b.airJumped, text(spell));
        assert(whyNot(w, w.unit(me), dash, me, false, false, east) != CastFailure.none);
        removeAuras(w, w.unit(me), AuraEnd.removed, (const ref aura) => aura.spell == spell);
        play(w, 1, jump());
        assert(b.medium == Medium.air && !b.airJumped, text(spell));
    }
}

unittest // Out of a Dash one jumps out of reach of a long control: 25 yards and the two bodies, asked again when the 90 steps are over
{
    foreach (jumps; [false, true])
    {
        auto w = apart(melee, 24);
        w.unit(foe).body_.position = Vec3(-14, -3, 0);
        w.unit(me).body_.position = Vec3(4, -3, 0);
        w.unit(foe).body_.facing = 0;
        play(w, 30, order(foe, UseSpell(controls[0], me, 1)));
        assert(w.unit(foe).isCasting);
        play(w, 1, dashes);
        play(w, 7);
        if (jumps)
            play(w, 1, jump());
        play(w, 60);
        // From 18 yards the 8 end at 26, and 4.3 of the path with 8.8 of the jump at 31. The reach is 25 + 2 x 1.5
        assert(has(w, me, controls[0]) == !jumps, text(jumps, " ", w.unit(me).body_.position.x));
    }
}
