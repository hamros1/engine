/// What moves is drawn anew in every picture, whatever the rate of the screen. The server goes on 60 times a second.
module engine.apps.studio.test.pictures;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.errands : everyBody;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : InputEvent, Key;
import engine.core.math : dot, length, Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.launch : trigger;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.worlds : VisitWorld;
import engine.scene.frame : Frame;
import std.conv : text;
import std.math : abs, PI, remainder;

private enum caster = ClassId(4), melee = ClassId(3);

/// Pictures at a rate of their own beside the 60 steps of the server.
private struct Screen
{
    Pair pair;
    double rate;
    bool uneven;            /// every picture is half as long or half as long again as it should be
    private uint count;

    float picture()
    {
        const length = uneven ? (count % 2 ? 1.5 : 0.5) / rate : 1 / rate, until = pair.seconds + length;
        count++;
        while ((pair.steps + 1) / 60.0 <= until)
        {
            pair.seconds = ++pair.steps / 60.0;
            pair.matches.step(pair.gate, pair.gate.poll(pair.seconds, &pair.matches.tickOf), pair.seconds);
            pair.gate.flush();
        }
        pair.seconds = until;
        foreach (window; pair.windows)
            window.advance(length, [3440, 1440]);
        return length;
    }
}

private void key(Pair pair, size_t who, Key which, bool down)
{
    InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: which};
    pair.windows[who].handle(event);
}

/// Of its last step, in yards a second.
private float speedOf(Pair pair, size_t who)
{
    const speed = length(pair.connections[who].client.world.own.state.body_.velocity);
    assert(speed >= 7);
    return speed;
}

private Screen screen(double rate, bool uneven, bool late, float apart = 12, ClassId first = melee, ClassId second = melee)
{
    auto pair = new Pair(late, first, second, apart, "free");
    auto result = Screen(pair, rate, uneven);
    foreach (_; 0 .. cast(int)(rate / 2))
        result.picture();
    return result;
}

private float yawOf(Fight fight)
{
    Frame frame;
    fight.show(frame, null, 16 / 9.0f);
    return frame.camera.yaw;
}

unittest // A run goes as far in each picture as its time allows, 0.0389 yards at 7 a second and 180 pictures. Letting go moves nobody.
{
    foreach (rate; [60.0, 144.0, 180.0])
        foreach (uneven; [false, true])
        {
            auto s = screen(rate, uneven, false, 12, caster);
            auto fight = s.pair.windows[0];
            Vec3 at() { return fight.feet(fight.self); }
            auto was = at;
            key(s.pair, 0, Key.w, true);
            foreach (_; 0 .. 4)
                s.picture;
            const run = speedOf(s.pair, 0);
            foreach (_; 0 .. cast(int) rate)
            {
                was = at;
                const took = s.picture, way = at - was;
                assert(way.x > run * took * 0.99f && way.x < run * took * 1.16f, text(rate, " ", uneven, " ", way.x / took));     // the first pictures catch up
            }
            key(s.pair, 0, Key.w, false);
            s.picture;
            was = at;
            foreach (_; 0 .. cast(int) rate)
            {
                s.picture;
                assert(length(at - was) < 0.002f, text(rate, length(at - was)));
            }
        }
}

unittest // Seven pictures in each step, 0.139 yards at 8.33 a second. Whenever a key goes up nobody slides back, a tap of one picture is a whole step, and death in a run is no leap.
{
    foreach (late; [0, 2, 4, 6])
    {
        auto s = screen(420, false, false, 12, caster);
        auto fight = s.pair.windows[0];
        auto server = cast(World) s.pair.matches.stateOf(s.pair.connections[0].client.welcome.session);
        auto unit = &server.unit(UnitId(s.pair.connections[0].client.world.area.you));
        Vec3 at() { return fight.feet(fight.self); }
        void stands()
        {
            foreach (_; 0 .. 140)
            {
                const was = at;
                s.picture;
                assert(at.x > was.x - 0.0005f, text(late, " ", at.x - was.x));
            }
        }
        foreach (_; 0 .. late)
            s.picture;
        key(s.pair, 0, Key.w, true);
        foreach (_; 0 .. 140)
            s.picture;
        const step = speedOf(s.pair, 0) / 60;
        key(s.pair, 0, Key.w, false);
        stands();
        const place = unit.body_.position, shown = at.x;
        key(s.pair, 0, Key.w, true);
        s.picture;
        key(s.pair, 0, Key.w, false);
        stands();
        assert(abs(length(unit.body_.position - place) - step) < 0.001f, text(late, " ", unit.body_.position - place));
        assert(at.x >= shown);
        key(s.pair, 0, Key.w, true);
        foreach (_; 0 .. 140)
            s.picture;
        unit.health = 0;
        unit.alive = false;
        foreach (_; 0 .. 105)
        {
            const was = at;
            s.picture;
            assert(length(at - was) < 1.02f * step, text(late, " ", length(at - was)));
        }
    }
}

/// W goes down for every second picture, first in this one, until that has come about. Then it is up, and 0.139 yards of the last tap could be left.
private void tapUntil(ref Screen s, bool delegate() come)
{
    foreach (i; 0 .. 400)
    {
        key(s.pair, 0, Key.w, i % 2 == 0);
        s.picture;
        if (!come())
            continue;
        key(s.pair, 0, Key.w, false);
        return;
    }
    assert(false);
}

unittest // Four pictures in each step. Whoever tapped in the last one before the pause between two rounds stands at the start when the next one begins.
{
    foreach (late; 0 .. 4)
    {
        auto s = Screen(new Pair(false, caster, melee, 12, "free", countdown: true, rounds: true), 240);
        auto mine = s.pair.connections[0];
        while (!mine.playing)
            s.picture;
        foreach (_; 0 .. 40 + late)
            s.picture;
        auto server = cast(World) s.pair.matches.stateOf(mine.client.welcome.session);
        const me = UnitId(mine.client.world.area.you), he = UnitId(s.pair.connections[1].client.world.area.you);
        server.unit(he).health = 0;
        server.unit(he).alive = false;
        tapUntil(s, () => mine.isStarting);
        while (!mine.playing)
            s.picture;
        assert(server.rounds.number == 2);
        foreach (_; 0 .. 80)
            s.picture;
        const way = length(server.unit(me).body_.position - server.unit(me).start.position);
        assert(way < 0.001f, text(late, " ", way));
    }
}

unittest // And whoever tapped in the last one before another place is there stands where they came in.
{
    auto bodies = everyBody;
    foreach (late; 0 .. 4)
    {
        auto s = Screen(new Pair(false, caster, melee, 10, "free", bodies, yard: Yard.gated), 240);
        auto mine = s.pair.connections[0];
        foreach (_; 0 .. 240 + late)
            s.picture;
        mine.send(VisitWorld());
        tapUntil(s, () => mine.worlds.isThere && mine.ready);
        foreach (_; 0 .. 80)
            s.picture;
        const way = length(mine.client.world.own.state.body_.position - Vec3(0, -20, 0));
        assert(way < 0.001f, text(late, " ", way));
    }
}

unittest // The keys turn the view by 180 degrees a second, one of them in each picture at 180, and the body with it. The other one runs just as evenly.
{
    auto s = screen(180, false, false);
    auto fight = s.pair.windows[0];
    key(s.pair, 0, Key.a, true);
    foreach (_; 0 .. 60)
        s.picture;
    foreach (_; 0 .. 60)
    {
        const yaw = yawOf(fight), body_ = s.pair.connections[0].client.world.own.shownFacing;
        s.picture;
        assert(abs(remainder(yawOf(fight) - yaw, 2 * PI) - PI / 180) < 1e-3);
        assert(abs(remainder(s.pair.connections[0].client.world.own.shownFacing - body_, 2 * PI) - PI / 180) < 1e-3);
    }
    auto t = screen(180, true, false, 12, melee, caster);
    const other = UnitId(t.pair.windows[0].self.value == 1 ? 2 : 1);
    key(t.pair, 1, Key.w, true);
    foreach (_; 0 .. 60)
        t.picture;
    const run = speedOf(t.pair, 1);
    foreach (_; 0 .. 60)
    {
        const was = t.pair.windows[0].feet(other), took = t.picture, way = length(t.pair.windows[0].feet(other) - was);
        assert(way > run * took * 0.9f && way < run * took * 1.1f, text(way / took));
    }
}

unittest // A line of 100 ms each way that loses 2%: a run, a Dash in it and a throw by the other one. No picture stands still on the way, and nothing shakes.
{
    foreach (uneven; [false, true])
    {
        auto s = screen(180, uneven, true, 20);
        auto fight = s.pair.windows[0];
        Vec3 at() { return fight.feet(fight.self); }
        key(s.pair, 0, Key.w, true);
        Vec3 before;
        foreach (i; 0 .. 200)
        {
            if (i == 60)
            {
                key(s.pair, 0, Key.f, true);
                key(s.pair, 0, Key.f, false);
            }
            const was = at;
            s.picture;
            const way = at - was;
            assert(!i || length(way) > 0.004f, text(i, " ", way));
            assert(i < 2 || dot(way, before) > 0, text(i, " ", way, " ", before));
            before = way;
        }
        key(s.pair, 0, Key.w, false);
        foreach (_; 0 .. 180)
            s.picture;
        auto server = cast(World) s.pair.matches.stateOf(s.pair.connections[0].client.welcome.session);
        const me = UnitId(s.pair.connections[0].client.world.area.you), he = UnitId(s.pair.connections[1].client.world.area.you);
        server.unit(he).body_.position = server.unit(me).body_.position + Vec3(-3, 0, 0);
        trigger(server, server.unit(he), SpellId(93), me);              // Break Free, eight yards
        const stood = at;
        before = Vec3.init;
        foreach (_; 0 .. 180)
        {
            const was = at;
            s.picture;
            const way = at - was;
            assert(length(way) < 0.002f || length(before) < 0.002f || dot(way, before) > 0);
            before = way;
        }
        // It is shown where the server has it, but for the step at most, 8.67 / 60 yards, that was already drawn when a key went up
        assert(length(at - stood) > 7.7 && length(at - server.unit(me).body_.position) < 0.146f, text(at - stood, at - server.unit(me).body_.position));
    }
}

unittest // What flies goes on in every picture too.
{
    auto s = screen(180, false, false, 20, caster);
    auto fight = s.pair.windows[0];
    foreach (which; [Key.tab, Key.digit1])
    {
        key(s.pair, 0, which, true);
        key(s.pair, 0, which, false);
        foreach (_; 0 .. 12)
            s.picture;
    }
    uint seen;
    for (uint i; i < 540 && seen < 40; i++)     // these bodies have no hand that lets go, so it leaves after two seconds
    {
        const flies = fight.visuals.missiles.length == 1 && fight.visuals.missiles[0].speed > 0, was = flies ? fight.visuals.missiles[0].at : Vec3.init;
        s.picture;
        yawOf(fight);                   // where hands and chests are is known from what was drawn
        if (!flies || fight.visuals.missiles.length != 1)
            continue;
        seen++;
        assert(length(fight.visuals.missiles[0].at - was) > 0.01f, text(seen));
    }
    assert(seen == 40, text(seen));
}
