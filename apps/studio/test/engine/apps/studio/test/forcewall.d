/// Release after the last actual forced step, including full-length contact.
module engine.apps.studio.test.forcewall;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : impaleHit;
import engine.core.math : Vec3;
import engine.game.cast_ : whyNot;
import engine.game.defs : ClassId, SpellId;
import engine.game.events : CastFailure;
import engine.game.launch : trigger;
import engine.game.movement : canTakeOff, MoveLimits;
import engine.game.step : Move, StopAttack;
import engine.game.unit : Medium, UnitId;
import std.algorithm : min;
import std.conv : text;
import std.math : abs, ceil, PI;

private enum attacker = UnitId(1), victim = UnitId(2);
private enum beam = SpellId(59);
private enum slam = 9984;       // 9,600 x 1.04

unittest // On the same contact fixture try the first jump and the first cast independently.
{
    foreach (room; [0.49f, 0.5f, 0.51f, 1f, 1.25f, 0f, 6f])
    foreach (jump; [true, false])
    {
        const context = text(" room ", room, " jump ", jump);
        auto w = duel(ClassId(3), 1, ClassId(4));
        const limit = 22 - w.rules.movement.bodyRadius;
        const start = limit - room;
        w.unit(attacker).body_.position.x = start - 3;
        auto b = &w.unit(victim);
        b.body_.position.x = start;
        foreach (_; 0 .. 3)
            trigger(w, w.unit(attacker), SpellId(228), attacker);
        const hp = b.health, blow = impaleHit(w);
        auto hits = play(w, 1, use(attacker, 55), order(attacker, StopAttack()));
        const at = room ? 0 : slam;     // flush against it the wall answers in the same step
        assert(hits.length == 1 + !room && hits[0].amount == blow && b.health == hp - blow - at, context);
        assert(b.body_.position.x == start && b.body_.travel.serial == (room > 0), context);

        // Room 0.51 needs two steps. The unobstructed five yards need ten.
        const count = cast(int) ceil(min(room, 5f) * 2);
        const slams = room < 5;
        foreach (step; 1 .. count + 1)
        {
            assert(b.body_.travel.forced && b.body_.travel.remaining == 11 - step, context);
            assert(!canTakeOff(w.map, w.rules.movement, b.body_, MoveLimits.init));
            assert(whyNot(w, *b, beam, attacker, false) == CastFailure.moving, context);
            hits = play(w, 1);
            assert(hits.length == (slams && step == count) && b.health == hp - blow - (hits.length ? slam : 0), context);
            assert(abs(b.body_.position.x - (start + min(room, step * 0.5f))) < 0.0001f, context);
        }
        assert(!b.body_.travel.remaining && !b.body_.travel.forced, context);
        if (slams)
        {
            // The stun lasts 58 steps, 3% less than a second, and then the first press counts.
            hits = play(w, 57);
            assert(!hits.length && b.health == hp - blow - slam, context);
            assert(whyNot(w, *b, beam, attacker, false) == CastFailure.stunned, context);
            play(w, 1);
        }
        assert(canTakeOff(w.map, w.rules.movement, b.body_, MoveLimits.init));
        assert(whyNot(w, *b, beam, attacker, false) == CastFailure.none, context);
        if (jump)
        {
            play(w, 1, order(victim, Move(Vec3.init, PI, true)));
            assert(b.tookOff && b.body_.medium == Medium.air && b.body_.velocity.z > 0, context);
        }
        else
        {
            play(w, 1, use(victim, 59));
            assert(b.isCasting && b.cast_.spell == beam && b.cast_.target == attacker, context);
        }
        assert(w.now.number == count + 2 + (slams ? 58 : 0) && b.health == hp - blow - (slams ? slam : 0), context);
    }
}
