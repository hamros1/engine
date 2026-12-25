/// No press is lost: a jump just before the landing, and one just after an edge. On the real rows, 100 ms and so 6 steps each.
module engine.apps.studio.test.flow;

import engine.apps.studio.test.airjump : Jumper;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.game.defs;
import engine.game.events;
import engine.game.movement : MoveLimits;
import engine.game.places : swapPlaces;
import engine.game.step : Move, step;
import engine.game.unit;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum north = Vec3(0, 1, 0), east = Vec3(1, 0, 0), west = Vec3(-1, 0, 0), still = Vec3.init;

private bool near(float a, float b, float by = 0.001f) => abs(a - b) <= by;

/// Both jumps are used in the first two steps. Returns how many steps after that the feet touch the ground.
private int spend(ref Jumper w, Vec3 way = east)
{
    assert(w.step(true, way) && w.step(true, way) && w.body_.airJumped);
    auto trial = w;
    int steps;
    do
    {
        trial.step(false, way);
        ++steps;
    }
    while (trial.body_.medium == Medium.air);
    return steps;
}

private bool rises(const ref Jumper w) => near(w.body_.velocity.z, w.rules.jumpSpeed - w.rules.gravity / 60);

unittest // Pressed 0 to 5 steps before the landing it runs in the first step on the ground, at most 6 steps after the press. Earlier it is lost.
{
    assert(Jumper("free").rules.jumpMemoryMs == 100);
    foreach (early; 0 .. 9)
    foreach (way; [east, still])
    {
        auto w = Jumper("free");
        const lands = spend(w, way);
        foreach (i; 1 .. lands + 1)
            assert(!w.step(i == lands - early, way));
        assert(w.body_.medium == Medium.ground);
        // The keys of the landing give the way. The press only asks for the jump.
        assert(w.step(false, north) == (early <= 5), text(early));
        if (early > 5)
            continue;
        assert(rises(w) && w.body_.velocity.x == 0 && near(w.body_.velocity.y, 8.5f) && !w.body_.airJumped);
        assert(w.step(true, east) && w.body_.airJumped);      // and the second jump is there again
    }
}

unittest // A second jump that is left runs at once, as ever. WoW's own rows remember nothing.
{
    auto w = Jumper("free");
    w.step(true);
    foreach (_; 0 .. 41)
        assert(!w.step());
    assert(w.body_.medium == Medium.air && w.step(true) && w.body_.airJumped && !w.body_.remembers);
    auto wow = Jumper("wow");
    wow.step(true);
    while (wow.body_.medium == Medium.air)
        assert(!wow.step(true) && !wow.body_.remembers);
    foreach (_; 0 .. 10)
        assert(!wow.step());
}

unittest // Two presses within the 0.1 s are one jump, and a press in the step of the landing's jump is that jump.
{
    foreach (again; [0, 1, 3])
    {
        auto w = Jumper("free");
        const lands = spend(w);
        foreach (i; 1 .. lands + 1)
            assert(!w.step(i == lands - 4 || again && i == lands - 4 + again, east));
        assert(w.step(!again, east) && rises(w));
        foreach (_; 0 .. 10)
            assert(!w.step(false, east) && w.body_.medium == Medium.air);
    }
}

unittest // A root or a stun forgets it, even if it is over before the landing. Pressed while held it is not kept. A throw forgets it too.
{
    foreach (how; 0 .. 4)
    {
        auto w = Jumper("free");
        const lands = spend(w, still);
        foreach (i; 1 .. lands + 1)
        {
            w.limits.held = how == 0 && i == lands - 2 || how == 1 && i == lands - 4 || how == 2 && i >= lands - 1;
            if (how == 3 && i == lands - 2)         // one yard at 30 a second, two steps
                w.body_.travel = Travel(Vec3(30, 0, 0), 2, 1, 0, true);
            assert(!w.step(i == lands - 4));
        }
        w.limits.held = false;
        assert(w.body_.medium == Medium.ground && !w.step(), text(how));
    }
}

unittest // On the ramp and over the low step of the small arena, against a wall, and not out of the pool.
{
    void lands(Vec3 from, Vec3 way, bool wet = false)
    {
        auto w = Jumper("free", "wow");
        w.body_.position = from;
        const after = spend(w, way);
        foreach (i; 1 .. after + 1)
            assert(!w.step(i == after - 3, way));
        assert(w.body_.medium == (wet ? Medium.water : Medium.ground), text(from, " ", w.body_.position));
        assert(w.step(false, way) == !wet, text(from));
        assert(wet || rises(w) && !w.body_.airJumped);
        foreach (_; 0 .. 7)
            assert(!w.step(false, way));
    }
    lands(Vec3(-12, -20, 0), west);         // up the ramp
    lands(Vec3(-26, -20, 3), east);         // off the ledge and down it
    foreach (i; 0 .. 40)
        lands(Vec3(-12 + 0.25f * i, 20, i >= 28 ? 0.8f : 0), east);     // the low step begins at -5
    lands(Vec3(-17, 10, 0), east);          // the wall is 2.17 yards away
    lands(Vec3(-10, -20, 0), east, true);         // the pool begins at -8 and is deep enough from -4.4
}

unittest // Six steps after the edge the jump is still the first: its full height, and the second is kept. From the seventh on it is the second.
{
    foreach (set; ["free", "wow"])
    foreach (late; 1 .. 9)
    {
        auto w = Jumper(set, "wow");
        w.body_.position = Vec3(-28, -17, 3);
        while (w.body_.medium == Medium.ground)
            assert(!w.step(false, north));
        foreach (_; 1 .. late)
            w.step(false, north);
        const first = set == "free" && late <= 6;
        assert(w.step(true, east) == (set == "free"), text(set, late));
        if (set == "wow")
            continue;
        assert(near(w.body_.velocity.z, (first ? w.rules.jumpSpeed : w.rules.airJumpSpeed) - w.rules.gravity / 60));
        assert(near(w.body_.velocity.x, 8.5f) && w.body_.velocity.y == 0 && w.body_.airJumped == !first);
        assert(w.step(true, north) == first);
    }
}

unittest // Not after a jump, a throw or a stun over the edge.
{
    foreach (how; 0 .. 3)
    {
        auto w = Jumper("free", "wow");
        w.body_.position = Vec3(-28, -15.4f, 3);
        if (how == 0)
            assert(w.step(true, north));
        while (w.body_.medium == Medium.ground)
            w.step(false, north);
        if (how == 1)
        {
            w.body_.travel = Travel(Vec3(0, 30, 0), 1, 1, 0, true);
            w.step();
        }
        if (how == 2)
        {
            w.limits.held = true;
            w.step();
            w.limits.held = false;
        }
        assert(w.step(true, north) && w.body_.airJumped, text(how));
    }
}

unittest // Whoever still has a jump to come cannot begin a cast on the step of the landing. It would only be broken.
{
    foreach (press; [false, true])
    {
        auto w = duel(ClassId(4));
        enum me = UnitId(1);
        play(w, 1, order(me, Move(still, 0, true)));
        play(w, 1, order(me, Move(still, 0, true)));
        assert(w.unit(me).body_.airJumped);
        while (w.unit(me).body_.position.z > 0.35f || w.unit(me).body_.velocity.z > 0)
            play(w, 1);
        if (press)
            play(w, 1, order(me, Move(still, 0, true)));
        while (w.unit(me).body_.medium == Medium.air)
            play(w, 1);
        CastFailure why;
        step(w, [use(me, 59)]);
        foreach (ref event; w.events)
            event.match!((const CastFailed no) { why = no.reason; }, (const _) {});
        assert(press ? why == CastFailure.moving && !w.unit(me).isCasting && w.unit(me).body_.medium == Medium.air
            : w.unit(me).isCasting, text(press, why));
    }
}

unittest // A press just over the ground, and then somebody else's swap puts it on its feet elsewhere. It was meant for the old place, so nobody jumps there.
{
    foreach (swapped; [false, true])
    {
        auto w = duel(ClassId(4));
        enum me = UnitId(1), other = UnitId(2);
        play(w, 1, order(me, Move(still, 0, true)));
        play(w, 1, order(me, Move(still, 0, true)));
        while (w.unit(me).body_.position.z > 0.35f || w.unit(me).body_.velocity.z > 0)
            play(w, 1);
        play(w, 1, order(me, Move(still, 0, true)));
        assert(w.unit(me).body_.medium == Medium.air && w.unit(me).body_.remembers);
        if (swapped)
            swapPlaces(w, w.unit(other), w.unit(me));
        bool jumped;
        foreach (_; 0 .. 10)
        {
            play(w, 1);
            jumped |= w.unit(me).body_.velocity.z > 0;
        }
        assert(jumped == !swapped, text(swapped));
    }
}
