/// Superseding a provisional takeoff does not settle the original press.
module engine.apps.rehearse.test.takeoff;

import engine.apps.rehearse.files : baseline, smallArena;
import engine.client.predict.jumps : Flight;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.time : Tick;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.mapdata : buildCollision;
import engine.game.rules : Rules;
import engine.game.unit : Medium;
import engine.protocol.messages : JumpResult, Kind = JumpResultKind;
import engine.server.intent : InputQueue;
import std.math : abs;

private enum leap = Flags!Button(Button.jump), still = Flags!Button.init;

unittest // Two actual server executions. Input 2 was guessed, 6 arrived, then 2 arrives late.
{
    auto map = buildCollision(smallArena("../.."));
    auto rules = new Rules(baseline("../.."));
    foreach (uint late; [8, 57, 0]) // during flight, after landing, never
    foreach (snapshotFirst; [false, true])
    foreach (missing; [false, true])
    {
        auto owner = Mover(map, rules.movement, OwnState.init);
        InputQueue queue;
        OwnState server;
        JumpResult start;
        Flight original, newer;
        foreach (uint i; 1 .. 67)
        {
            auto buttons = i == 2 || i == 6 ? leap : still;
            owner.step(buttons, 0);
            if (i == late)
                assert(!queue.receive([MoveInput(2, leap)]).length);
            if (i != 2)
                queue.receive([MoveInput(i, buttons)]);
            server.at = Tick(i);
            auto batch = queue.finish(i, predict(map, rules.movement, server, queue.take()));
            if (i == 2)
            {
                original = owner.currentFlight;
                owner.answer(server, 0, queue.jumpThrough);
                assert(original && owner.currentFlight is original && owner.movementUncertain);
            }
            if (i == 6)
            {
                assert(batch == [JumpResult(6, 1, 6, 6, Kind.started)]);
                start = batch[0];
            }
            if (i == (missing ? 7 : 6))
            {
                if (snapshotFirst)
                    owner.answer(server, 1, queue.jumpThrough);
                else
                    owner.result(start);
                assert(owner.currentFlight is original && owner.movementUncertain);
                if (snapshotFirst)
                    owner.result(start);
                else
                    owner.answer(server, 1, queue.jumpThrough);
                newer = owner.currentFlight;
                assert(newer !is original && newer.input == 6 && !owner.movementUncertain);
                assert(owner.state.body_ == server.body_ && queue.jumpThrough == 1);
                // h = 7.9555t - 19.2911t²/2 after one or two steps.
                assert(abs(owner.state.body_.position.z - (missing ? 0.254466 : 0.129912)) < 0.000001);
            }
            if (i == late)
            {
                const recovered = late == 57;
                assert(batch == [JumpResult(i, 2, 2, i, recovered ? Kind.started : Kind.refused)]);
                if (snapshotFirst)
                    owner.answer(server, 2, queue.jumpThrough);
                else
                    owner.result(batch[0]);
                assert(owner.currentFlight is (recovered ? null : newer));
                if (snapshotFirst)
                    owner.result(batch[0]);
                else
                    owner.answer(server, 2, queue.jumpThrough);
                assert(owner.currentFlight is (recovered ? original : newer));
                assert(owner.state.body_ == server.body_ && !owner.movementUncertain);
                assert(newer.input == 6 && original.input == 2);
            }
            if (i == 66 && !late)
            {
                assert(queue.jumpThrough == 66 && queue.jumpSerial == 1);
                owner.answer(server, 1, queue.jumpThrough);
                assert(!owner.currentFlight && !owner.movementUncertain);
                assert(!queue.receive([MoveInput(2, leap)]).length && queue.jumpSerial == 1);
            }
        }
    }
}

unittest // The old press can be the latest execution even when both confirmations arrive together.
{
    auto map = buildCollision(smallArena("../.."));
    auto rules = new Rules(baseline("../.."));
    auto owner = Mover(map, rules.movement, OwnState.init);
    owner.step(leap, 0);
    auto first = owner.currentFlight;
    owner.step(leap, 0);
    foreach (i; 3 .. 54)
        owner.step(still, 0);
    OwnState later;
    later.at = Tick(53);
    assert(predict(map, rules.movement, later, MoveInput(53, leap)));
    owner.result(JumpResult(2, 1, 2, 2, Kind.started));
    owner.result(JumpResult(53, 2, 1, 53, Kind.started));
    owner.answer(later, 2, 53);
    assert(owner.currentFlight is first && owner.state.body_ == later.body_);
    assert(!owner.movementUncertain);
}

unittest // The blocked takeoff at 17325, followed by a hold through the same input.
{
    auto map = buildCollision(smallArena("../.."));
    auto rules = new Rules(baseline("../.."));
    foreach (snapshotFirst; [false, true])
    {
        auto owner = Mover(map, rules.movement, OwnState(Tick(17262), 17245));
        foreach (uint i; 17246 .. 17326)
        {
            owner.step(i == 17246 || i == 17292 || i == 17293 ? leap : still, 0);
            if (i == 17282)
                owner.answer(OwnState(Tick(17265), 17246), 0, 17244);
            if (i == 17292)
                assert(owner.currentFlight.input == 17246 && owner.state.body_.velocity.z < 0);
        }
        assert(!owner.currentFlight && owner.movementUncertain);
        OwnState server;
        server.at = Tick(17310);
        assert(predict(map, rules.movement, server, MoveInput(17292, leap)));
        auto start = JumpResult(17310, 1, 17292, 17292, Kind.started);
        if (snapshotFirst)
            owner.answer(server, 1, 17244);
        else
            owner.result(start);
        assert(!owner.currentFlight && owner.movementUncertain);
        if (snapshotFirst)
            owner.result(start);
        else
            owner.answer(server, 1, 17244);
        auto flight = owner.currentFlight;
        assert(flight.input == 17292 && !owner.movementUncertain);
        assert(owner.state.at == Tick(17310) && owner.state.lastInput == 17325);
        // 34 steps at 60 Hz. h = 7.9555t - 19.2911t²/2 and v = 7.9555 - 19.2911t.
        assert(abs(owner.state.body_.position.z - 1.410823) < 0.00001);
        assert(abs(owner.state.body_.velocity.z + 2.976123) < 0.00001);
        // An extra server step on the same number now gives 35 steps in the air.
        server.at = Tick(17311);
        predict(map, rules.movement, server, MoveInput(17292));
        owner.answer(server, 1, 17244);
        assert(owner.state.at == Tick(17311) && owner.state.lastInput == 17325);
        assert(owner.currentFlight is flight && !owner.movementUncertain);
        assert(abs(owner.state.body_.position.z - 1.358542) < 0.00001);
    }
}

unittest // A different press executed earlier or outside coverage cannot establish a later flight.
{
    auto map = buildCollision(smallArena("../.."));
    auto rules = new Rules(baseline("../.."));
    foreach (result; [
        JumpResult(1, 1, 1, 1, Kind.started), // before the local takeoff
        JumpResult(3, 1, 3, 3, Kind.refused),
        JumpResult(4, 1, 3, 3, Kind.started), // later tick
        JumpResult(3, 1, 3, 4, Kind.started), // later execution input
        JumpResult(3, 1, 9, 9, Kind.started)]) // no matching press
    {
        OwnState start;
        start.limits.held = true;
        auto owner = Mover(map, rules.movement, start);
        owner.step(leap, 0);
        owner.answer(OwnState(Tick(1), 1));
        owner.step(leap, 0);
        auto original = owner.currentFlight;
        owner.step(leap, 0);
        OwnState report;
        report.at = Tick(2);
        predict(map, rules.movement, report, MoveInput(3, leap));
        owner.answer(report); // airborne alone
        owner.result(result);
        assert(owner.currentFlight is original && owner.state.at == Tick(1));
        report.at = Tick(3);
        owner.answer(report, 1);
        assert(owner.currentFlight is original && owner.state.at == Tick(1));
    }
}

unittest // Two provisional flights have separate medium disputes, neither with a result yet.
{
    auto map = buildCollision(smallArena("../.."));
    auto rules = new Rules(baseline("../.."));
    foreach (continuations; [false, true])
    {
        auto owner = Mover(map, rules.movement, OwnState.init);
        foreach (uint i; 1 .. 55)
        {
            const guessed = i == 1 || i == 51;
            owner.step(guessed || i == 54 ? leap : still, 0);
            if (guessed)
            {
                owner.answer(OwnState(Tick(i), i));
                assert(owner.currentFlight.input == i && owner.movementUncertain);
            }
        }
        OwnState server;
        server.at = Tick(54);
        predict(map, rules.movement, server, MoveInput(54, leap));
        owner.result(JumpResult(54, 1, 54, 54, Kind.started));
        owner.answer(server, 1);
        // 54 supersedes the provisional flight at 51. The dispute at 1 is independent.
        auto newer = owner.currentFlight;
        assert(newer.input == 54 && owner.movementUncertain);
        foreach (uint i; 55 .. 66)
        {
            predict(map, rules.movement, server, MoveInput(i));
            if (continuations && i < 65)
            {
                server.at = Tick(i);
                owner.answer(server, 1);
                assert(owner.currentFlight is newer && owner.state.body_ == server.body_);
                assert(owner.movementUncertain);
            }
        }
        server.at = Tick(65);
        owner.answer(server, 1, 50); // Input 1 just expired, 51 is still recoverable.
        assert(owner.currentFlight is newer && !owner.movementUncertain);
    }
}
