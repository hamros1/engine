/// What is known between the owner's reliable end and the full movement report.
module engine.apps.studio.test.travelend;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : ran;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, OwnState;
import engine.game.defs : ClassId;
import engine.game.unit : Medium, Travel, UnitId;
import engine.protocol : Opcode, decode;
import wire = engine.protocol.messages;
import std.math : abs;

private enum jump = Flags!Button(Button.jump);
private enum forward = Flags!Button(Button.forward);
private enum still = Flags!Button.init;
private enum melee = ClassId(3), caster = ClassId(4);
private enum path = Travel(Vec3(42,0,0), 10, 1, 41);

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // Both links, Pin on the seventh step. No additional advance after notice.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, melee, caster, 18, "free", bodies.sides);
        auto link = pair.connections[0];
        auto owner = link.client.world.own;
        const x = owner.state.body_.position.x;
        // 16.5 yards in 23.571 ticks. After k of them 16.5 x (0.5 u + 0.5 u^2), with u = k / 23.571.
        pair.run(5);
        foreach (i; 0 .. 2)
            press(pair, i, Key.tab);
        pair.run(16);
        press(pair, 0, Key.digit7);
        pair.run(9 + 7);     // the tendril, and seven steps on the way
        press(pair, 1, Key.digit5);
        pair.run(1);
        if (!delay)
        {
            const before = owner.state.body_.position;
            assert(abs(before.x - x - 3.750303f) < 0.001f);
            pair.key(0, Key.w);
            foreach (_; 0 .. 2)
            {
                pair.run(1);
                assert(owner.state.body_.position == before && owner.state.body_.velocity == Vec3.init);
                assert(owner.movementUncertain && !owner.state.body_.travel.remaining);
                assert(owner.state.limits.held && !owner.state.mayTurn);
            }
            pair.key(0, Key.w, false);
        }
        else
        {
            pair.run(5);
            assert(abs(owner.state.body_.position.x - x - 7.810303f) < 0.001f);     // 14 ticks
            pair.run(1); // active report 78 through input 65, plus inputs 66..78
            assert(abs(owner.state.body_.position.x - x - 8.590909f) < 0.001f);     // 15
            pair.run(5);
            assert(abs(owner.state.body_.position.x - x - 13.898182f) < 0.001f);    // 21
        }
        pair.run(delay ? 10 : 1);       // under delay the first report is lost and comes again
        const server = pair.matches.stateOf(link.client.welcome.session);
        const stop = server.unit(UnitId(1)).body_.position;
        assert(abs(stop.x - x - (delay ? 3.750303f : 3.177580f)) < 0.001f);     // 8 ticks or 7
        assert(owner.state.body_.position == stop && !owner.movementUncertain);
        assert(!owner.state.body_.travel.remaining && owner.state.limits.held);
        pair.run(20);
        const other = pair.connections[1].view;
        assert(abs(other.world.unit(other.local(1)).body_.position.x - stop.x) < 0.032f);
    }
}

unittest // A late pre-end snapshot replays only the historical part. Later ordinary inputs still run.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    foreach (held; [false, true])
    foreach (leap; [false, true])
    {
        auto owner = Mover(w.map, w.rules.movement, start);
        owner.submit(path);
        owner.step(still, 0);
        owner.groundedStart(Tick(11), 9, 1, 41);
        OwnState active = owner.state;
        active.at = Tick(11);
        active.body_.travel.serial = 9;
        owner.step(still, 0);
        auto before = owner.state.body_.position;
        owner.travelEnded(Tick(10), 9, true, false);
        owner.travelEnded(Tick(12), 8, true, false);
        assert(owner.state.body_.travel.remaining == 8);
        owner.travelEnded(Tick(12), 9, held, !held);
        assert(owner.state.body_.position == before && owner.movementUncertain);
        const keys = leap ? jump : forward;
        owner.step(keys, 0);
        auto later = owner.state.body_;
        assert(abs(later.position.x - before.x - (leap || held ? 0 : ran(w, 1))) < 0.0001f);
        assert((later.medium == Medium.air) == (leap && !held));
        owner.travelEnded(Tick(12), 9, !held, held);
        owner.answer(active, 0, 0, 41);
        assert(owner.state.body_.position == later.position && owner.state.body_.velocity == later.velocity);
        assert(owner.state.limits.held == held && owner.state.mayTurn != held);
        assert(owner.movementUncertain && !owner.state.body_.travel.remaining);
        // Missing the first covering report does not re-arm travel.
        owner.step(still, 0);
        assert(!owner.state.body_.travel.remaining);
        if (leap)
            owner.result(wire.JumpResult(13, 1, 3, 3,
                held ? wire.JumpResultKind.refused : wire.JumpResultKind.started));
        OwnState report = owner.state;
        report.at = Tick(14);
        report.body_.position.x -= 0.012345f;
        owner.answer(report, leap ? 1 : 0, 4, 41);
        assert(owner.state.body_.position == report.body_.position && !owner.movementUncertain);
        assert((owner.currentFlight !is null) == (leap && !held));
    }
}

unittest // The server stopped a path after three steps, and we hear of it after fourteen. The picture glides back those eleven steps.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    foreach (told; [false, true])           // the end alone can come first, or the report
    {
        OwnState start = link.client.world.own.state;
        start.at = Tick(10);
        start.lastInput = 0;
        start.body_.position = Vec3(-10, -3, 0);
        auto owner = Mover(w.map, w.rules.movement, start);
        owner.submit(Travel(Vec3(42, 0, 0), 20, 1, 41));
        foreach (_; 0 .. 14)
            owner.step(still, 0);
        assert(abs(owner.shown.x + 0.2f) < 0.0001f);        // 14 of 0.7 yards
        owner.groundedStart(Tick(11), 1, 1, 41);
        if (told)
            owner.travelEnded(Tick(13), 1, true, false);
        auto report = start;
        report.at = Tick(13);
        report.lastInput = 3;
        report.body_.position.x = -7.9f;
        report.body_.travel = Travel(Vec3.init, 0, 1, 41);
        report.limits.held = true;
        owner.answer(report, 0, 0, 41);
        assert(abs(owner.state.body_.position.x + 7.9f) < 0.0001f && abs(owner.shown.x + 0.2f) < 0.0001f);
        owner.step(still, 0);
        assert(abs(owner.shown.x + 1.355f) < 0.0001f);      // -7.9 + 7.7 x 0.85
        foreach (_; 0 .. 60)
            owner.step(still, 0);
        assert(abs(owner.shown.x + 7.9f) < 0.001f);
        // Anything else that is more than three yards off is still shown at once.
        report.at = Tick(100);
        report.lastInput = owner.state.lastInput;
        report.body_.position.x = -2;
        owner.answer(report, 0, 0, 41);
        assert(abs(owner.shown.x + 2) < 0.0001f);
    }
}

unittest // A complete path between snapshots. Reuse of a speculative serial is not a request match.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    foreach (sampled; [false, true])
    {
        auto owner = Mover(w.map, w.rules.movement, start);
        owner.submit(path);
        if (sampled)
            owner.step(still, 0);
        owner.groundedStart(Tick(11), 1, 1, 41);
        owner.travelEnded(Tick(11), 1, false, true);
        auto stopped = owner.state.body_.position;
        owner.step(still, 0);
        assert(owner.state.body_.position == stopped && owner.movementUncertain);
        OwnState report = owner.state;
        report.at = Tick(13);
        report.body_.position.x = start.body_.position.x + 0.123456f;
        report.body_.travel = Travel.init;
        owner.answer(report, 0, 0, 41);
        assert(!owner.movementUncertain && owner.state.body_.position == report.body_.position);
        auto later = path;
        later.request = 42;
        owner.submit(later);
        owner.step(still, 0);
        owner.travelEnded(Tick(11), 1, true, false);
        owner.groundedStart(Tick(14), 2, report.lastInput + 1, 42);
        owner.travelEnded(Tick(15), 1, true, false);
        assert(owner.state.body_.travel.remaining == 9 && !owner.state.limits.held);
        owner.step(still, 0);
        assert(owner.state.body_.travel.remaining == 8 && !owner.movementUncertain);
    }
}

unittest // On re-entry an inherited path has no request and can end before the first full report.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto client = &pair.connections[0].client;
    auto flags = Flags!(wire.MoverFlag)(wire.MoverFlag.alive, wire.MoverFlag.mayTurn);
    auto point = wire.TravelPoint(104, 7, wire.Mover(1));
    point.mover.flags = flags;
    foreach (when; 0 .. 3)
    {
        client.on(wire.EnterArea(100, 1, 7, 1, 1));
        wire.SpawnUnit spawn = {tick: 100, unit: 1, flags: flags};
        spawn.flags.add(wire.MoverFlag.travelling);
        client.on(spawn);
        if (!when)
            client.on(point);
        wire.Snapshot m;
        m.tick = 102;
        m.self.flags = spawn.flags;
        m.self.forwardSpeed = m.self.backwardSpeed = 1;
        m.self.position = [0.012345f, -3f, 0f];
        m.self.travel = [wire.TravelState(7, 0, [42f, 0f], 8, 0, 10, 1)];
        client.on(m);
        if (when == 1)
            client.on(point);
        auto owner = client.world.own;
        owner.step(still, 0);
        assert(owner.movementUncertain == (when != 2));
        if (when == 2) // Re-entered again. The old connection's stop must be gone.
            assert(owner.state.body_.travel.remaining == 7);
        else
            assert(owner.state.body_.position.x == 0.012345f && !owner.state.body_.travel.remaining);
    }
}

unittest // Both buttons submit at once. Only full evidence permits speculative cooldown and bar.
{
    foreach (class_; [melee, caster])
    foreach (covered; [false, true])
    {
        auto pair = new Pair(false, class_, class_ == melee ? caster : melee, 10, "free");
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        auto owner = picture.own;
        const origin = cast(uint) picture.latest.number;
        const base = owner.state.lastInput;
        press(pair, 0, Key.tab);
        press(pair, 0, Key.digit7);
        const steps = class_ == melee ? 17 : 7;     // the caster has a wall behind it
        foreach (i; 0 .. steps)
            owner.step(still, 0);
        assert(owner.state.body_.travel.request == 1 && owner.state.body_.travel.remaining);
        link.client.on(wire.TravelPoint(origin + 1, 8, wire.Mover(1), [wire.TravelStart(1, base + 1)]));
        auto point = wire.TravelPoint(origin + steps, 8, wire.Mover(1));
        point.mover.flags = Flags!(wire.MoverFlag)(wire.MoverFlag.alive, wire.MoverFlag.mayTurn);
        link.client.on(point);
        assert(owner.movementUncertain && !owner.state.body_.travel.remaining);
        // Melee still sees 5.36 yd from prediction, after 9 ticks of waiting and 8 of flight. A report at 4.9 yd is inside reach.
        if (covered)
        {
            wire.Snapshot m;
            m.tick = origin + steps;
            m.lastInput = base + steps;
            m.self.handledRequest = 1;
            m.self.flags = point.mover.flags;
            m.self.forwardSpeed = m.self.backwardSpeed = 1;
            m.self.position = [class_ == melee ? -4.9f : -14.9f, -3f, 0f];
            link.client.on(m);
            assert(!owner.movementUncertain);
        }
        link.view.update(*picture, picture.latest.number);
        press(pair, 0, class_ == melee ? Key.digit1 : Key.digit3);
        link.flush();
        uint requests;
        foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
            if (event.op == Opcode.castSpell)
            {
                auto cast_ = decode!(wire.CastSpell)(event.body_);
                ++requests;
                assert(cast_.request == requests && cast_.target == 2);
                if (requests == 2)
                    assert(cast_.spell == (class_ == melee ? 53 : 59));
            }
        assert(requests == 2);
        assert((picture.casts.shown.globalLeft(link.client.nowMs) > 0) == covered);
        assert(pair.windows[0].screen.player.cast_.active == (covered && class_ == caster));
    }
}

unittest // A stun known at receipt also covers unacknowledged movement preceding receipt.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    auto owner = Mover(w.map, w.rules.movement, start);
    owner.submit(path);
    owner.groundedStart(Tick(11), 9, 1, 41);
    foreach (_; 0 .. 6)
        owner.step(forward, 1);
    owner.travelEnded(Tick(13), 9, true, false);
    owner.step(forward, 1);
    auto stop = start;
    stop.at = Tick(13);
    stop.lastInput = 3;
    stop.body_.position.x += 1.4f;
    stop.limits.held = true;
    stop.mayTurn = false;
    owner.answer(stop, 0, 0, 41);
    assert(owner.state.lastInput == 7 && !owner.movementUncertain);
    assert(owner.state.body_.position == stop.body_.position && owner.state.body_.facing == 0);
    stop.at = Tick(14);
    stop.lastInput = 6;
    stop.limits.held = false;
    stop.mayTurn = true;
    owner.answer(stop, 0, 0, 41);
    assert(owner.state.body_.facing == 1 && owner.state.body_.position.x > stop.body_.position.x);
}

unittest // The server guesses past the input on which a path of our own began, before it has heard of the press. Not taken back: the path begins on the next input, as it will there.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    start.body_.position = Vec3(-10, -3, 0);
    auto guessed = start;
    guessed.at = Tick(16);
    guessed.lastInput = 6;
    foreach (refused; [false, true])
    {
        auto owner = Mover(w.map, w.rules.movement, start);
        owner.submit(Travel(Vec3(42, 0, 0), 20, 1, 41));
        foreach (_; 0 .. 14)
            owner.step(still, 0);
        assert(abs(owner.state.body_.position.x + 0.2f) < 0.0001f);     // 14 of 0.7 yards
        owner.answer(guessed, 0, 0, 40);
        assert(abs(owner.state.body_.position.x + 4.4f) < 0.0001f && owner.state.body_.travel.remaining == 12);  // the 8 after input 6
        auto begun = guessed;
        begun.at = Tick(20);
        begun.lastInput = 10;
        if (!refused)                   // it began on input 7
        {
            begun.body_.position.x = -7.2f;
            begun.body_.travel = Travel(Vec3(42, 0, 0), 16, 1, 41);
        }
        else
            owner.refused(41);
        assert(abs(owner.state.body_.position.x - (refused ? -10 : -4.4f)) < 0.0001f);
        owner.answer(begun, 0, 0, 41);
        assert(abs(owner.state.body_.position.x - (refused ? -10 : -4.4f)) < 0.0001f);
    }
    // It has guessed further than we have come ourselves
    auto owner = Mover(w.map, w.rules.movement, start);
    owner.submit(Travel(Vec3(42, 0, 0), 20, 1, 41));
    foreach (_; 0 .. 5)
        owner.step(still, 0);
    owner.answer(guessed, 0, 0, 40);
    assert(abs(owner.state.body_.position.x + 10) < 0.0001f);
    owner.step(still, 0);
    assert(owner.state.lastInput == 7 && abs(owner.state.body_.position.x + 9.3f) < 0.0001f);
    // The server has begun it and ended it, and an older report is used only then: it does not begin again
    auto late = Mover(w.map, w.rules.movement, start);
    late.submit(Travel(Vec3(42, 0, 0), 20, 1, 41));
    foreach (_; 0 .. 5)
        late.step(still, 0);
    late.groundedStart(Tick(17), 1, 6, 41);
    late.travelEnded(Tick(19), 1, false, true);
    late.answer(guessed, 0, 0, 40);
    const stands = late.state.body_.position;
    foreach (_; 0 .. 6)
        late.step(still, 0);
    assert(late.state.body_.position == stands && !late.state.body_.travel.remaining);
}
