/// Dash in the air and the jump out of it, on the real rows. 8 yards in 15 steps, then 12 yards a second, so 0.2 a step.
module engine.apps.studio.test.airdash;

import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.step : Move, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.math : abs, PI;

private enum me = UnitId(1), other = UnitId(2);
private enum melee = ClassId(3), dash = SpellId(70);
private enum east = MoveInput(0, Flags!Button(Button.forward), 0), north = MoveInput(0, Flags!Button(Button.left), 0);

private bool near(float a, float b, float by = 0.001f) => abs(a - b) <= by;

private auto dashes(MoveInput way = east) => order(me, UseSpell(dash, me, 1, 0, way));
private auto moves(Vec3 way = Vec3.init, bool jump = false) => order(me, Move(way, 0, jump));

/// Nobody in the way, and Dash is ready again whenever it is asked for.
private World alone()
{
    auto w = duel(melee);
    w.unit(me).body_.position = Vec3(-12, -3, 0);
    w.unit(other).body_.position = Vec3(14, 12, 0);
    return w;
}

private bool mayDash(World w)
{
    w.unit(me).cooldowns = null;
    w.unit(me).globalCooldownEnds = w.now;
    return whyNot(w, w.unit(me), dash, me, false, false, east) == CastFailure.none;
}

unittest // From the ground: five steps of the path, 2.667 yards, and then a whole jump along it, whatever the keys say. 44 steps in the air.
{
    auto w = alone();
    auto b = &w.unit(me).body_;
    play(w, 1, dashes);
    play(w, 4);
    assert(near(b.position.x, -12 + 5 * 8 / 15f) && b.travel.leap == 12);
    play(w, 1, moves(Vec3(0, 1, 0), true));
    assert(w.unit(me).tookOff && !b.travel.remaining && b.medium == Medium.air && !b.airJumped);
    assert(near(b.velocity.x, 12) && b.velocity.y == 0 && near(b.velocity.z, 9.1133f - 25.3147f / 60));
    int steps = 1;
    for (; b.medium == Medium.air; ++steps)
        play(w, 1);
    assert(steps == 44 && near(b.position.x, -12 + 5 * 8 / 15f + 44 * 0.2f, 0.01f), text(steps, " ", b.position.x));
    play(w, 1, moves(Vec3(1, 0, 0)));
    assert(b.velocity.x >= 8.5f && b.velocity.x < 9.5f);        // it runs again
}

unittest // Both keys in one step: the path begins, and the jump follows a step later. The second jump turns, at the speed of a run.
{
    auto w = alone();
    auto b = &w.unit(me).body_;
    play(w, 1, moves(Vec3.init, true), dashes);
    assert(b.travel.remaining && b.medium == Medium.ground && b.remembers);
    play(w, 1);
    assert(!b.travel.remaining && near(b.velocity.x, 12) && near(b.position.x, -12 + 8 / 15f + 0.2f));
    play(w, 1, moves(Vec3(0, 1, 0), true));
    assert(b.airJumped && b.velocity.x == 0 && b.velocity.y < 9.5f && b.velocity.y >= 8.5f);
}

unittest // In the air: 8 yards along the ground while the fall goes on, once, and the jump's own way comes back. The feet on the ground give it back.
{
    auto w = alone();
    auto b = &w.unit(me).body_;
    play(w, 1, moves(Vec3(0, 1, 0), true));
    play(w, 9);
    const at = b.position;
    const up = b.velocity.z, side = b.velocity.y;
    assert(mayDash(w));
    play(w, 1, dashes);
    assert(b.travel.remaining && b.airTravelled);
    play(w, 14);
    assert(near(b.position.x - at.x, 8) && near(b.position.y, at.y) && !b.travel.remaining);
    assert(near(b.velocity.z, up - 15 * 25.3147f / 60) && near(b.velocity.y, side) && b.velocity.x == 0);
    assert(b.medium == Medium.air && !mayDash(w) && !b.airJumped);
    play(w, 1, moves(Vec3(-1, 0, 0), true));            // the second jump is still there, and gives no other Dash
    assert(b.airJumped && b.velocity.x < 0 && !mayDash(w));
    while (b.medium == Medium.air)
        play(w, 1);
    assert(!b.airTravelled && mayDash(w));
}

unittest // Out of a Dash in the air one jumps with the second jump. With none left the press waits for the ground, also while the path goes on there.
{
    foreach (spent; [false, true])
    {
        auto w = alone();
        auto b = &w.unit(me).body_;
        play(w, 1, moves(Vec3.init, true));
        play(w, 1);
        if (spent)
            play(w, 1, moves(Vec3.init, true));
        while (b.position.z > 1.2f || b.velocity.z > 0)
            play(w, 1);
        assert(mayDash(w));
        play(w, 1, dashes);
        play(w, 1);
        if (!spent)
        {
            play(w, 1, moves(Vec3.init, true));
            assert(b.airJumped && near(b.velocity.x, 12) && near(b.velocity.z, 7.2906f - 25.3147f / 60));
            continue;
        }
        float before;
        while (b.medium == Medium.air)
        {
            assert(b.travel.remaining);
            before = b.position.z;
            play(w, 1, moves(Vec3.init, true));
        }
        assert(b.travel.remaining && b.remembers);      // on the ground, with some of the way left
        play(w, 1);
        assert(b.medium == Medium.air && near(b.velocity.x, 12) && near(b.velocity.z, 9.1133f - 25.3147f / 60) && !b.airJumped);
    }
}

unittest // A slow counts: 40% leaves 7.2 yards a second. What comes after the start changes nothing. Nobody jumps out while held, thrown or forbidden to leap.
{
    auto w = alone();
    auto b = &w.unit(me).body_;
    import engine.game.movement : MoveLimits, stepBody;
    const path = Travel(Vec3(32, 0, 0), 14, 1, 1, false, 0, 15, 1, false, 12);
    const start = *b;
    bool leaps(MoveLimits limits, Travel along = path)
    {
        *b = start;
        b.travel = along;
        b.jump = true;
        return stepBody(w.map, w.rules.movement, *b, limits);
    }
    assert(leaps(MoveLimits(false, 0.6f, 0.6f)) && near(b.velocity.x, 7.2f));
    stepBody(w.map, w.rules.movement, *b, MoveLimits(false, 0.1f, 0.1f));
    assert(near(b.velocity.x, 7.2f));
    assert(leaps(MoveLimits(false, 2, 1)) && near(b.velocity.x, 17));       // whoever runs faster keeps that
    assert(!leaps(MoveLimits(true)) && !b.travel.remaining && !b.remembers);
    assert(!leaps(MoveLimits(false, 1, 1, true)) && b.travel.remaining && !b.remembers);
    Travel forced = path;
    forced.forced = true;
    assert(!leaps(MoveLimits.init, forced) && b.travel.remaining && !b.remembers);
    Travel plain = path;
    plain.leap = 0;                                      // a Lunge
    assert(!leaps(MoveLimits.init, plain) && b.travel.remaining && !b.remembers);
}

unittest // Into the court's wall, on the ground, in the air and out of a Dash: nobody gets in or through.
{
    foreach (inAir; [false, true])
    foreach (leapAfter; [0, 2, 5])
    foreach (i; 0 .. 16)
    {
        auto w = alone();
        auto b = &w.unit(me).body_;
        import std.math : cos, sin;
        const way = MoveInput(0, Flags!Button(Button.forward), i * cast(float) PI / 8);
        foreach (round; 0 .. 12)
        {
            mayDash(w);
            if (inAir)
                play(w, 6, moves(Vec3(cos(way.facing), sin(way.facing), 0), true));
            play(w, 1, dashes(way));
            foreach (s; 1 .. 70)
                play(w, 1, moves(Vec3.init, s == leapAfter));
            assert(b.medium == Medium.ground && b.position.z < 0.01f, text(b.position));
            assert(length(b.position) < 60);
        }
    }
}

unittest // Ten minutes of random jumps and Dashes on every map of ours: nobody falls out of the world or gets out of it.
{
    import engine.assets.content : Content;
    import engine.core.random : Random;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.game.movement : MoveLimits, stepBody;
    import engine.game.travel : airborneOf, beginTravel;
    import std.algorithm : max, min;
    import std.math : cos, sin;

    const content = Content.named("../..", "free");
    const rules = content.load!Tables.movement[0];
    foreach (ref row; content.load!Tables.effects)
        if (row.spell == dash)
        foreach (name; ["court", "tomoshibi", "old_road", "empty_shrine"])
        {
            const places = content.at(name).load!MapTables;
            auto map = buildCollision(places);
            Vec3 low = Vec3(1000, 1000, 1000), high = Vec3(-1000, -1000, -1000);
            foreach (ref solid; places.solids)
            {
                const wide = max(solid.size.x, solid.size.y) / 2;
                low = Vec3(min(low.x, solid.centre.x - wide), min(low.y, solid.centre.y - wide), min(low.z, solid.centre.z));
                high = Vec3(max(high.x, solid.centre.x + wide), max(high.y, solid.centre.y + wide), max(high.z, solid.centre.z + solid.size.z));
            }
            auto random = Random(3);
            Body b;
            Vec3 way;
            foreach (i; 0 .. 60 * 600)
            {
                if (i % (60 * 20) == 0)
                    b = Body(places.markers[random.below(cast(uint) places.markers.length)].position);
                if (random.below(40) == 0)
                {
                    const angle = random.below(360) * cast(float) PI / 180;
                    way = Vec3(cos(angle), sin(angle), 0);
                }
                if (random.below(30) == 0)
                    beginTravel(map, rules, b, way * row.travelSpeed, row.travelDistance, 1, row.travelSpeed, false, 0, row.travelStart,
                        airborneOf(row), row.leapSpeed);
                b.direction = way;
                b.jump = random.below(12) == 0;
                stepBody(map, rules, b, MoveLimits.init);
                const at = b.position;
                assert(at.x > low.x && at.y > low.y && at.z > low.z && at.x < high.x && at.y < high.y && at.z < high.z, text(name, " ", at));
            }
        }
}

unittest // From the top of the pine beside the training ground, 10.8 yards up, nobody gets into the ring: jump, Dash and second jump at every moment.
{
    import engine.assets.content : Content;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.game.movement : MoveLimits, stepBody;
    import engine.game.travel : beginTravel;

    const content = Content.named("../..", "free");
    const rules = content.load!Tables.movement[0];
    auto map = buildCollision(content.at("tomoshibi").load!MapTables);
    float farthest = 0;
    foreach (way; [Vec3(0.6f, 0.8f, 0), Vec3(0.8f, 0.6f, 0), Vec3(0.28f, 0.96f, 0)])
        foreach (dashAt; 0 .. 9)
            foreach (again; 0 .. 12)
            {
                auto b = Body(Vec3(-4, 29, 10.8f));
                foreach (i; 0 .. 150)
                {
                    b.direction = way;
                    b.jump = i == 1 || i == 6 + again * 6;
                    if (i == 2 + dashAt * 6)
                        beginTravel(map, rules, b, way * 32, 8, 1, 32, false, 0, 1, Airborne.once, 12);
                    stepBody(map, rules, b, MoveLimits.init);
                    farthest = farthest > b.position.y ? farthest : b.position.y;
                    assert(b.position.x < 0 || b.position.y < 44, text(b.position));
                }
            }
    assert(farthest > 43);          // some do reach the fence
}

unittest // Over the network, at once and with 100 ms each way and loss: owner and server end in one place, and nothing stays in dispute.
{
    auto bodies = Bodies.load();
    foreach (delayed; [false, true])
    foreach (first; [Key.f, Key.space])          // Dash and a jump out of it, or a jump and Dash in the air
    {
        auto pair = new Pair(delayed, melee, ClassId(4), 18, "free", bodies.sides);
        void tap(Key key)
        {
            pair.key(0, key);
            pair.key(0, key, false);
        }
        pair.run(10);
        auto own = pair.connections[0].client.world.own;
        pair.key(0, Key.w);
        pair.run(1);
        const from = own.state.body_.position.x;
        tap(first);
        pair.run(6);
        tap(first == Key.f ? Key.space : Key.f);
        pair.run(1);
        const body_ = &own.state.body_;
        assert(first == Key.f ? near(body_.velocity.x, 12) : body_.travel.remaining && body_.airTravelled);       // at once, before any answer
        pair.key(0, Key.w, false);
        pair.run(120);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session).unit(UnitId(pair.connections[0].client.world.area.you)).body_;
        assert(own.state.body_.position == server.position && !own.movementUncertain && server.medium == Medium.ground, text(delayed, first));
        // 6 steps of Dash and 44 of 0.2, or 44 steps of which 15 are Dash and the others a run
        const way = first == Key.f ? 6 * 8 / 15f + 44 * 0.2f : 8 + 29 * 8.5f / 60;
        assert(abs(server.position.x - from - way) < 1.5f, text(delayed, first, " ", server.position.x - from, " ", way));
    }
}
