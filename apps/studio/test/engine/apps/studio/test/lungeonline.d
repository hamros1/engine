/// The two views of a launch, including a guessed-away jump.
module engine.apps.studio.test.lungeonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : Medium, Travel, UnitId;
import engine.protocol : Opcode, decode;
import wire = engine.protocol.messages;
import std.math : abs;
import std.conv : text;

private enum jump = Flags!Button(Button.jump);
private enum still = Flags!Button.init;
private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // launch on the next step from both ends of a duel, then settle and stop
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, melee, caster, 10, "free", bodies.sides);
        auto left = pair.connections[0], right = pair.connections[1];
        const x = left.client.world.own.state.body_.position.x;
        foreach (i; 0 .. 2)
        {
            press(pair, i, Key.tab);
            press(pair, i, Key.digit7);
        }
        pair.run(1);
        foreach (i, link; pair.connections)
        {
            auto p = &link.client.world;
            assert(abs(p.own.state.body_.position.x - x - (i ? 10.983539f : 0)) < 0.001f);     // the melee waits for its tendril
            assert(i || p.own.state.body_.travel.wait == 8);
            assert(p.own.state.body_.travel.request == 1);
        }
        pair.run(64);
        const server = pair.matches.stateOf(left.client.welcome.session);
        foreach (i, link; pair.connections)
        {
            auto p = &link.client.world;
            const end = x + (i ? 25 : 8.5f);
            const self = server.unit(UnitId(p.area.you));
            assert(abs(self.body_.position.x - end) < 0.001f);
            assert(p.own.state.body_.position == self.body_.position && !p.own.movementUncertain);
            assert(!p.own.state.body_.travel.remaining && self.inCombat && !self.attacking);
            auto observer = pair.connections[1 - i];
            const visible = observer.view.world.unit(observer.view.local(p.area.you));
            assert(abs(visible.body_.position.x - end) <= 0.032f);
        }
    }
}

unittest // replay the last tick, including the fractional cases on either side of it
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    foreach (ticks; [10, 20])
    foreach (extra; [-0.001f, 0f, 0.001f])
    {
        OwnState start = link.client.world.own.state;
        start.lastInput = 0;
        start.at = Tick(1);
        auto owner = Mover(w.map, w.rules.movement, start);
        const length = ticks * 0.7f + extra;
        start.body_.travel = Travel(Vec3(42,0,0), cast(float)(length * 60.0 / 42), 1, 41);
        owner.submit(start.body_.travel);
        foreach (uint i; 1 .. ticks)
        {
            owner.step(still, 0);
            predict(w.map, w.rules.movement, start, MoveInput(i));
        }
        owner.step(jump, 0);
        const before = owner.state.body_.position;
        start.at = Tick(2);
        owner.answer(start, 0, 0, 42);
        assert(owner.state.body_.position == before && !owner.currentFlight);
        assert((owner.state.body_.travel.remaining > 0) == (extra > 0));
        if (extra > 0)
            owner.step(still, 0);
        owner.step(jump, 0);
        assert(owner.currentFlight);
    }
}

unittest // request 42 inspected, 41 may still be queued. No replay on a later answer.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    foreach (handled; [0u, 42u])
    {
        auto owner = Mover(w.map, w.rules.movement, start);
        const path = Travel(Vec3(42,0,0), 10, 1, 41);
        owner.submit(path);
        owner.step(still, 0);
        auto report = start;
        report.at = Tick(11);
        owner.answer(report, 0, 0, handled);
        assert(owner.state.body_.travel.remaining == (handled ? 0 : 9));
        if (!handled)
        {
            owner.refused(41);
            assert(owner.state.body_.position == start.body_.position);
        }
        else
        {
            report.at = Tick(12);
            report.body_.travel = path;
            owner.answer(report, 0, 0, 42);
            owner.refused(42);
            assert(owner.state.body_.travel.remaining == 9 && owner.state.body_.travel.request == 41);
        }
    }
}

unittest // A reliable grounded start displaces one flight. Its lost press is still recoverable.
{
    import engine.game.travel : displace;
    import engine.protocol.messages : JumpResult, JumpResultKind;

    {
        auto bodies = Bodies.load();
        foreach (snapshotFirst; [false, true])
        foreach (afterEnd; [false, true])
        foreach (withEnd; [false, true])
        foreach (independent; [false, true])
        {
            auto pair = new Pair(false, melee, caster, 8.5f, "free", bodies.sides);
            auto link = pair.connections[0];
            auto picture = &link.client.world;
            auto owner = picture.own;
            auto world = link.view.world;
            const origin = cast(uint) picture.latest.number;
            OwnState server = owner.state;
            server.at = Tick(origin);
            server.lastInput = 0;
            server.body_.facing = 0;
            owner.reset(server);
            press(pair, 0, Key.tab);
            const lost = independent ? 51u : 1u;
            const start = lost + 1;
            const context = text(snapshotFirst, " ", afterEnd, " ", independent);

            void report(uint input, uint serial = 0)
            {
                wire.Snapshot m;
                m.tick = origin + input;
                m.lastInput = input;
                m.jumpSerial = serial;
                m.jumpsOpen = cast(ushort) input;
                const b = server.body_;
                m.self.position = [b.position.x, b.position.y, b.position.z];
                m.self.velocity = [b.velocity.x, b.velocity.y, b.velocity.z];
                m.self.forwardSpeed = m.self.backwardSpeed = 1;
                m.self.flags = Flags!(wire.MoverFlag)(wire.MoverFlag.alive, wire.MoverFlag.mayTurn);
                if (b.medium == Medium.air)
                    m.self.flags.add(wire.MoverFlag.inAir);
                if (input >= start)
                    m.self.handledRequest = 1;
                if (b.travel.remaining)
                    m.self.travel = [wire.TravelState(1, 1, [42f, 0f], b.travel.remaining, b.travel.wait, b.travel.length, b.travel.start)];
                link.client.on(m);
            }

            foreach (uint i; 1 .. start)
            {
                const guessed = i == 1 || i == lost;
                owner.step(guessed ? jump : still, 0);
                if (guessed)
                {
                    report(i);
                    assert(owner.currentFlight.input == i && owner.movementUncertain, context);
                }
            }

            void submit(Key key, uint request, uint spell)
            {
                link.view.update(*picture, picture.latest.number);
                press(pair, 0, key);
                link.flush();
                uint requests;
                foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
                    if (event.op == Opcode.castSpell)
                    {
                        auto m = decode!(wire.CastSpell)(event.body_);
                        assert(m.request == request && m.target == 2 && m.spell == spell, context);
                        ++requests;
                    }
                assert(requests == 1, context);
            }

            submit(Key.digit7, 1, 68);
            assert(displace(world, server.body_, *world.rules.displacement(SpellId(68)), other, 1));
            const point = wire.TravelPoint(origin + start, 1, wire.Mover(1), [wire.TravelStart(1, start)]);
            const covered = start + (afterEnd ? 19 : 15);
            foreach (i; start .. covered + 1)
            {
                owner.step(still, 0);
                predict(world.map, world.rules.movement, server, MoveInput(i));
            }
            void boundaries()
            {
                link.client.on(point);
                if (withEnd && afterEnd)
                    link.client.on(wire.TravelPoint(origin + start + 18, 1, wire.Mover(1)));
            }
            if (snapshotFirst)
                report(covered);
            else
                boundaries();
            assert(owner.currentFlight.input == lost && owner.movementUncertain, context);
            if (snapshotFirst)
                boundaries();
            else
                report(covered);
            assert(!owner.currentFlight && owner.movementUncertain == independent, context);
            assert(owner.state.body_.position == server.body_.position, context);
            assert(owner.state.body_.travel.remaining == (afterEnd ? 0 : 3), context);
            submit(Key.digit1, 2, 53);
            const left = picture.casts.shown.globalLeft(link.client.nowMs);
            assert(independent ? left == 0 : abs(left - 970) < 1e-9, context);

            const late = covered + 1;
            const recovered = predict(world.map, world.rules.movement, server, MoveInput(late, jump));
            assert(recovered == afterEnd, context);
            auto result = JumpResult(origin + late, 1, lost, late,
                recovered ? JumpResultKind.started : JumpResultKind.refused);
            if (snapshotFirst)
                report(late, 1);
            link.client.on(result);
            if (!snapshotFirst)
                report(late, 1);
            assert(owner.state.body_.position == server.body_.position, context);
            assert((owner.currentFlight ? owner.currentFlight.input : 0) == (recovered ? lost : 0), context);
            if (withEnd && !afterEnd)
            {
                const end = origin + start + 18;
                link.client.on(wire.TravelPoint(end, 1, wire.Mover(1)));
                assert(owner.movementUncertain && !owner.state.body_.travel.remaining);
                foreach (i; late + 1 .. start + 19)
                    predict(world.map, world.rules.movement, server, MoveInput(i));
                report(start + 18, 1);
            }
            assert(owner.movementUncertain == independent, context);
        }
    }
}

unittest // visibility, same-step stop, request ownership on reconnect, and skipped requests
{
    import engine.game.unit : Body;
    import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
    import std.math : PI;

    auto pair = new Pair(false, melee, caster, 10, "free");
    const world = pair.connections[0].view.world;
    foreach (wall; [false, true])
    {
        const x = wall ? 21f : 5f;
        const seats = [Seat("A", melee, 80, 0, Body(Vec3(x - 10, -3, 0))),
            Seat("B", caster, 80, 1, Body(Vec3(x, -3, 0), PI))];
        auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), world.rules, world.map,
            world.rules.tables.matchModes[0].id, 1, 1, seats, 1);
        area.enter(first);
        area.enter(other);
        area.advance();
        area.take(first);
        area.take(other);
        area.receive(other, wire.CastSpell(41, 69, 1));
        area.receive(other, wire.CastSpell(41, 69, 1));
        area.receive(other, wire.CastSpell(43, 69, 1));
        area.advance();
        foreach (id; [first, other])
        {
            uint points, answers;
            foreach (event; area.take(id))
            {
                assert(event.op != Opcode.combatHit);
                if (event.op == Opcode.castAnswer)
                {
                    auto m = decode!(wire.CastAnswer)(event.body_);
                    assert(id == other && m.request == (answers ? 43 : 41));
                    assert((m.result == wire.CastResult.done) == !answers);
                    ++answers;
                }
                if (event.op != Opcode.travelPoint)
                    continue;
                auto m = decode!(wire.TravelPoint)(event.body_);
                assert(m.mover.unit == 2 && m.travelSerial == 1);
                assert(m.mover.flags.has(wire.MoverFlag.travelling) == !points);
                assert(m.tick == (id == first && !points ? 1 : 2));
                if (!points && id == other)
                    assert(m.owner == [wire.TravelStart(41, 0)]);
                else
                    assert(!m.owner.length);
                ++points;
            }
            assert(points == (wall ? 2 : 1) && answers == (id == first ? 0 : 2));
        }
        area.advance();
        bool reported;
        foreach (event; area.take(other))
            if (event.op == Opcode.snapshot)
            {
                const self = decode!(wire.Snapshot)(event.body_).self;
                assert(self.handledRequest == 43 && self.travel.length == !wall);
                if (!wall)
                    assert(self.travel[0].request == 41);
                reported = true;
            }
        assert(reported);
        area.leave(other);
        area.leave(first);
        area.enter(other);
        area.enter(first);
        area.advance();
        bool resumed, seen;
        foreach (event; area.take(first))
            if (event.op == Opcode.spawnUnit)
            {
                const spawn = decode!(wire.SpawnUnit)(event.body_);
                if (spawn.unit == 2)
                {
                    assert(spawn.flags.has(wire.MoverFlag.travelling) == !wall);
                    seen = true;
                }
            }
        foreach (event; area.take(other))
        {
            assert(event.op != Opcode.travelPoint);
            if (event.op == Opcode.snapshot)
            {
                const self = decode!(wire.Snapshot)(event.body_).self;
                assert(!self.handledRequest && self.travel.length == !wall);
                if (!wall)
                    assert(!self.travel[0].request && self.travel[0].travelSerial == 1);
                resumed = true;
            }
        }
        assert(resumed && seen);
    }
}

unittest // launch during a hold, or on an input guessed beyond the newest local sample
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    OwnState start = link.client.world.own.state;
    start.at = Tick(10);
    start.lastInput = 0;
    foreach (through; [1u, 3u])
    foreach (pointFirst; [false, true])
    {
        auto owner = Mover(w.map, w.rules.movement, start);
        owner.step(jump, 0);
        auto state = start;
        state.at = Tick(11);
        state.lastInput = 1;
        owner.answer(state);
        assert(owner.currentFlight.input == 1 && owner.movementUncertain);
        if (pointFirst)
            owner.groundedStart(Tick(13), 1, through, 21);
        state.at = Tick(12);
        state.lastInput = through;
        owner.answer(state);
        assert(owner.currentFlight && owner.movementUncertain);
        state.at = Tick(13);
        state.body_.travel = Travel(Vec3(42,0,0), 9, 1, 21);
        owner.answer(state, 0, 0, 21);
        if (!pointFirst)
        {
            assert(owner.currentFlight && owner.movementUncertain);
            owner.groundedStart(Tick(13), 1, through, 21);
        }
        assert(!owner.currentFlight && !owner.movementUncertain && owner.state.body_ == state.body_);
        owner.step(still, 0);
        assert(owner.state.lastInput == through + 1 && owner.state.body_.travel.remaining == 8);
    }
}

unittest // a refused predicted launch does not erase the jump on the same input
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto w = link.view.world;
    auto owner = Mover(w.map, w.rules.movement, link.client.world.own.state);
    owner.submit(Travel(Vec3(42,0,0), 10, 1, 31));
    owner.step(jump, 0);
    assert(!owner.currentFlight && owner.state.body_.travel.remaining == 9);
    owner.refused(30);
    assert(!owner.currentFlight && owner.state.body_.travel.remaining == 9);
    owner.refused(31);
    assert(owner.currentFlight.input == owner.state.lastInput && !owner.state.body_.travel.remaining);
}
