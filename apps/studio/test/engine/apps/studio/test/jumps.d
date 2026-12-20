/// Count the real transitions and the footsteps they emit, independently of render rate.
module engine.apps.studio.test.jumps;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies, sets;
import engine.assets.content : Content;
import engine.client.predict.jumps : Flight;
import engine.client.predict.moving : Mover;
import engine.client.sounds : Cue, SoundGroup;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.motions : Motion;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.time : Tick;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : ClassId, Tables;
import engine.game.mapdata : MapTables, buildCollision;
import engine.game.rules : Rules;
import engine.game.unit : Medium, UnitId;
import engine.protocol.messages : JumpResult, JumpResultKind;
import std.algorithm : count;
import std.conv : text;

private struct Transitions
{
    Motion previous;
    float elapsed = 0;
    uint takeoffs, falls, landings, markers, cues;

    void see(ref const Animator animator)
    {
        const motion = animator.baseMotion;
        const lands = motion == Motion.landStanding || motion == Motion.landRunning;
        if (previous != motion || animator.intoBase < elapsed)
        {
            takeoffs += motion == Motion.jumpUp;
            falls += motion == Motion.fall;
            landings += lands;
        }
        if (lands)
            markers += animator.steps;
        previous = motion;
        elapsed = animator.intoBase;
    }
}

unittest // Both windows. The owner gets one takeoff, the observer uses its own interpolated track.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        auto clip = &bodies.sides[0].fighter.motions.entries[Motion.landStanding].variations[0];
        const steps = clip.markers.count!(m => m.name == "step" && m.at > 0);
        foreach (loss; [false, true])
        {
            auto pair = new Pair(loss, ClassId(3), ClassId(4), 3, set, bodies.sides);
            Transitions[2] runs;
            void watch(size_t i)
            {
                pair.windows[i].listen = (const Cue[] cues) {
                    foreach (cue; cues)
                        if (cue.at == UnitId(1) && cue.group == (i == 0 ? SoundGroup.ownStep : SoundGroup.otherStep))
                            ++runs[i].cues;
                };
            }
            watch(0);
            watch(1);
            foreach (jump; 1 .. 3)
            {
                pair.key(0, Key.space);
                pair.key(0, Key.space, false);
                foreach (_; 0 .. 150)
                {
                    pair.run(1);
                    foreach (i, fight; pair.windows)
                        runs[i].see(fight.visuals.animation(UnitId(1)));
                }
                foreach (i, run; runs)
                {
                    assert(run.takeoffs + run.falls == jump && run.landings == jump, text(set, loss, i, run));
                    assert(run.markers == jump * steps && run.cues == run.markers, text(set, loss, i, run, steps));
                }
                assert(runs[0].takeoffs == jump);
            }
        }
    }
}

unittest // The result and covering snapshot arrive after provisional landing. A new press still plays.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        auto fighter = bodies.sides[0].fighter;
        auto content = Content.named("../..", set);
        auto map = buildCollision(content.load!MapTables);
        auto rules = new Rules(content.load!Tables);
        auto clip = &fighter.motions.entries[Motion.landStanding].variations[0];
        const markers = clip.markers.count!(m => m.name == "step" && m.at > 0);
        foreach (late; [false, true])
        {
            auto owner = Mover(map, rules.movement, OwnState.init);
            auto animator = Animator(fighter.bones, &fighter.motions, 0, 1);
            Transitions run;
            Flight last;
            void frame()
            {
                const b = owner.state.body_;
                Showing showing = {velocity: b.velocity, medium: b.medium};
                showing.follow(owner.currentFlight, last);
                animator.advance(showing, 1.0f / 60);
                run.see(animator);
            }
            enum leap = Flags!Button(Button.jump);
            OwnState server;
            // Authority is 40 steps behind the first press. After 51 local steps
            // the predicted landing has begun but the real jump is still rising.
            foreach (uint i; 1 .. 52)
            {
                owner.step(i == 1 ? leap : Flags!Button.init, 0);
                frame();
                predict(map, rules.movement, server, MoveInput(i, i == 41 ? leap : Flags!Button.init));
                if (i == 2)
                    owner.answer(OwnState(Tick(2), 2));
            }
            assert(run.takeoffs == 1 && run.landings == 1 && owner.state.body_.medium == Medium.ground);
            server.at = Tick(51);
            auto result = JumpResult(41, 1, 1, 41, JumpResultKind.started);
            if (late)
            {
                owner.answer(server, 1, 51);
                owner.result(result);
            }
            else
            {
                owner.result(result);
                owner.answer(server, 1, 51);
            }
            assert(owner.state.body_.medium == Medium.air && owner.state.body_.velocity.z > 0);
            assert(owner.currentFlight.takeoffShown && owner.currentFlight.landingShown);
            owner.result(result);
            frame();
            foreach (_; 0 .. 120)
            {
                owner.step(Flags!Button.init, 0);
                frame();
            }
            assert(run.takeoffs == 1 && run.falls == 0 && run.landings == 1 && run.markers == markers, text(set, run));
            owner.step(leap, 0);
            frame();
            assert(run.takeoffs == 2);
            foreach (_; 0 .. 120)
            {
                owner.step(Flags!Button.init, 0);
                frame();
            }
            assert(run.landings == 2 && run.markers == 2 * markers);
        }
    }
}

unittest // Observe the actual owner animator and sound cues while delivering reports by hand.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        auto clip = &bodies.sides[0].fighter.motions.entries[Motion.landStanding].variations[0];
        const steps = clip.markers.count!(m => m.name == "step" && m.at > 0);
        foreach (uint late; [0, 7, 64]) // already landed when first reported, refused, recovered
        {
            auto pair = new Pair(false, ClassId(3), ClassId(4), 3, set, bodies.sides);
            auto fight = pair.windows[0];
            auto link = pair.connections[0];
            auto owner = link.client.world.own;
            auto world = link.view.world;
            OwnState server = owner.state;
            const base = server.lastInput;
            const tick = cast(uint) link.client.world.latest.number;
            Transitions run;
            fight.listen = (const Cue[] cues) {
                foreach (cue; cues)
                    if (cue.at == UnitId(1) && cue.group == SoundGroup.ownStep)
                        ++run.cues;
            };
            Flight first, second;
            foreach (uint i; 1 .. 191)
            {
                if (i == 1 || i == 4)
                {
                    pair.key(0, Key.space);
                    pair.key(0, Key.space, false);
                }
                fight.advance(1.0f / 60, [1600, 900]);
                run.see(fight.visuals.animation(UnitId(1)));
                server.at = Tick(tick + i);
                const keys = i == 4 || i == late ? Flags!Button(Button.jump) : Flags!Button.init;
                const started = predict(world.map, world.rules.movement, server, MoveInput(base + i, keys));
                if (i == 1)
                {
                    first = owner.currentFlight;
                    owner.answer(server, 0, base);
                    assert(first.takeoffShown && owner.movementUncertain);
                }
                if (i == (late ? 4 : 56))
                {
                    auto result = JumpResult(tick + 4, 1, base + 4, base + 4, JumpResultKind.started);
                    owner.answer(server, 1, base);
                    owner.result(result);
                    owner.result(result);
                    second = owner.currentFlight;
                    if (late)
                        assert(second !is first && second.input == base + 4);
                    else
                        assert(!second && first.landingShown && owner.state.body_.medium == Medium.ground);
                    assert(owner.state.at == server.at && owner.state.body_ == server.body_);
                    assert(!owner.movementUncertain);
                }
                if (i == late)
                {
                    assert(started == (late == 64));
                    owner.result(JumpResult(tick + i, 2, base + 1, base + i,
                        started ? JumpResultKind.started : JumpResultKind.refused));
                    owner.answer(server, 2, base + i);
                    assert(owner.currentFlight is (started ? first : second));
                    assert(second.takeoffShown && second.input == base + 4);
                }
            }
            // The late continuation keeps the original takeoff. Only a visible landing emits steps.
            assert(run.takeoffs == (late ? 2 : 1) && !run.falls, text(set, late, run));
            assert(run.landings == (late == 64 ? 2 : 1), text(set, late, run));
            assert(run.markers == steps * run.landings && run.cues == run.markers, text(set, late, run));
        }
    }
}

unittest // A separate refused prediction stays disputed until its own report, including on an attack press.
{
    import engine.protocol : Opcode, decode;
    import engine.protocol.messages : CastSpell;
    import std.math : abs;

    foreach (independent; [false, true])
    {
        auto pair = new Pair(false, ClassId(3), ClassId(4), 3, "free");
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        auto owner = picture.own;
        auto world = link.view.world;
        OwnState server = owner.state;
        const base = server.lastInput;
        const tick = cast(uint) picture.latest.number;
        pair.key(0, Key.tab);
        pair.key(0, Key.tab, false);
        foreach (uint i; 1 .. (independent ? 55 : 38))
        {
            const leap = i == 1 || i == 4 || (independent && i == 54);
            owner.step(leap ? Flags!Button(Button.jump) : Flags!Button.init, 0);
            if (i == 1)
            {
                server.at = Tick(tick + 1);
                server.lastInput = base + 1;
                owner.answer(server, 0, base);
            }
        }
        assert(owner.movementUncertain);
        server.at = Tick(tick + 4);
        predict(world.map, world.rules.movement, server, MoveInput(base + 4, Flags!Button(Button.jump)));
        owner.result(JumpResult(tick + 4, 1, base + 4, base + 4, JumpResultKind.started));
        if (independent)
            owner.result(JumpResult(tick + 54, 2, base + 54, base + 54, JumpResultKind.refused));
        owner.answer(server, 1, base);
        assert(owner.state.at == server.at && owner.movementUncertain == independent);
        assert(owner.currentFlight.input == base + (independent ? 54 : 4));
        link.view.update(*picture, picture.latest.number);
        pair.key(0, Key.digit1);
        pair.key(0, Key.digit1, false);
        link.flush();
        uint requests;
        foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
            if (event.op == Opcode.castSpell)
            {
                auto cast_ = decode!CastSpell(event.body_);
                assert(cast_.request == 1 && cast_.spell == 53 && cast_.target == 2);
                requests++;
            }
        assert(requests == 1);
        const remaining = picture.casts.shown.globalLeft(link.client.nowMs);
        assert(independent ? remaining == 0 : abs(remaining - 1000) < 1e-9);
        if (independent)
        {
            foreach (uint i; 5 .. 55)
                predict(world.map, world.rules.movement, server, MoveInput(base + i));
            server.at = Tick(tick + 54);
            owner.answer(server, 2, base);
            assert(!owner.movementUncertain && !owner.currentFlight);
        }
    }
}

unittest // Flight 54 supersedes 51. The earlier disagreement at 1 still affects Slash.
{
    import engine.protocol : Opcode, decode;
    import wire = engine.protocol.messages;
    import std.math : abs;
    import std.traits : EnumMembers;

    // Each press needs a fresh client so the preceding press cannot start its cooldown.
    enum Case
    {
        first, duplicate, hold, onlyHold, next, onlyNext, sampled, onlySampled, holdThenNext,
        lastOpen, expired, directExpiry, refused, covered
    }
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        foreach (snapshotFirst; [false, true])
        foreach (scenario; [EnumMembers!Case])
        {
            auto pair = new Pair(false, ClassId(3), ClassId(4), 3, set, bodies.sides);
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
            pair.key(0, Key.tab);
            pair.key(0, Key.tab, false);

            void report(uint tick, uint input, uint serial, uint through)
            {
                wire.Snapshot m;
                m.tick = origin + tick;
                m.lastInput = input;
                m.jumpSerial = serial;
                m.jumpThrough = through;
                const b = server.body_;
                m.self.position = [b.position.x, b.position.y, b.position.z];
                m.self.velocity = [b.velocity.x, b.velocity.y, b.velocity.z];
                m.self.forwardSpeed = m.self.backwardSpeed = 1;
                m.self.flags = Flags!(wire.MoverFlag)(wire.MoverFlag.alive, wire.MoverFlag.mayTurn);
                if (b.medium == Medium.air)
                    m.self.flags.add(wire.MoverFlag.inAir);
                link.client.on(m);
            }

            enum leap = Flags!Button(Button.jump);
            foreach (uint i; 1 .. 55)
            {
                const guessed = i == 1 || i == 51;
                owner.step(guessed || i == 54 ? leap : Flags!Button.init, 0);
                if (guessed)
                {
                    report(i, i, 0, 0);
                    assert(owner.currentFlight.input == i && owner.movementUncertain);
                }
            }

            const start = JumpResult(origin + 54, 1, 54, 54, JumpResultKind.started);
            if (!snapshotFirst)
                link.client.on(start);
            assert(predict(world.map, world.rules.movement, server, MoveInput(54, leap)));
            const omit = scenario == Case.onlyHold || scenario == Case.onlyNext || scenario == Case.onlySampled;
            Flight flight;
            if (!omit)
            {
                report(54, 54, 1, 0);
                if (snapshotFirst)
                    link.client.on(start);
                flight = owner.currentFlight;
                assert(flight.input == 54 && owner.movementUncertain && owner.state.body_ == server.body_);
            }
            if (scenario == Case.duplicate)
                report(54, 54, 1, 0);
            if (scenario == Case.hold || scenario == Case.onlyHold || scenario == Case.holdThenNext)
            {
                predict(world.map, world.rules.movement, server, MoveInput(54));
                report(55, 54, 1, 0);
            }
            if (scenario == Case.sampled || scenario == Case.onlySampled)
                owner.step(Flags!Button.init, 0);
            if (scenario != Case.first && scenario != Case.duplicate && scenario != Case.hold
                && scenario != Case.onlyHold && scenario != Case.directExpiry)
            {
                predict(world.map, world.rules.movement, server, MoveInput(55));
                report(scenario == Case.holdThenNext ? 56 : 55, 55, 1, 0);
            }
            if (omit && snapshotFirst)
                link.client.on(start);

            if (scenario == Case.lastOpen || scenario == Case.expired || scenario == Case.directExpiry)
            {
                const end = scenario == Case.lastOpen ? 64u : 65u;
                foreach (uint i; server.lastInput + 1 .. end + 1)
                    predict(world.map, world.rules.movement, server, MoveInput(i));
                report(end, end, 1, end == 65 ? 50 : 0);
            }
            if (scenario == Case.refused || scenario == Case.covered)
            {
                link.client.on(JumpResult(origin + 56, 2, 1, 56, JumpResultKind.refused));
                assert(owner.movementUncertain);
                if (scenario == Case.covered)
                {
                    assert(!predict(world.map, world.rules.movement, server, MoveInput(56, leap)));
                    report(56, 56, 2, 50);
                }
            }

            const resolved = scenario == Case.expired || scenario == Case.directExpiry || scenario == Case.covered;
            const context = text(set, " ", snapshotFirst, " ", scenario);
            assert(owner.state.at == picture.reported.at && owner.state.lastInput == server.lastInput, context);
            assert(owner.state.body_ == server.body_, context);
            assert(owner.currentFlight.input == 54 && (!flight || owner.currentFlight is flight), context);
            assert(owner.movementUncertain == !resolved, context);
            link.view.update(*picture, picture.latest.number);
            pair.key(0, Key.digit1);
            pair.key(0, Key.digit1, false);
            link.flush();
            uint requests;
            foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
                if (event.op == Opcode.castSpell)
                {
                    auto m = decode!(wire.CastSpell)(event.body_);
                    assert(m.request == 1 && m.target == 2 && m.spell == 53, context);
                    ++requests;
                }
            assert(requests == 1, context);
            const left = picture.casts.shown.globalLeft(link.client.nowMs);
            assert(resolved ? abs(left - 1000) < 1e-9 : left == 0, context);
        }
    }
}
