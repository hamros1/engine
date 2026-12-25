/// Jumps that a body remembers, between the owner and the server. With the movement row of our own characters.
module engine.apps.rehearse.test.flow;

import engine.apps.rehearse.files : baseline, smallArena;
import engine.apps.rehearse.line : Quality;
import engine.apps.rehearse.play : play;
import engine.assets.content : Content;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, moveOf, OwnState, predict;
import engine.game.defs : MovementDef, Tables;
import engine.game.mapdata : buildCollision;
import engine.game.unit : Body, Medium;
import engine.protocol.messages : JumpResult, Kind = JumpResultKind;
import engine.server.intent : InputQueue;
import std.conv : text;

private enum leap = Flags!Button(Button.jump), still = Flags!Button.init;

private MovementDef ours() => Content.named("../..", "free").load!Tables.movement[0];

unittest // Somebody who runs and jumps all the time for ten minutes: without loss the owner is never wrong, at any distance.
{
    auto tables = baseline("../..");
    tables.movement = [ours];
    foreach (i, ping; [0, 40, 100, 200, 300])
    {
        const report = play(tables, smallArena("../.."), Quality("", ping), 120, true, i + 1);
        assert(report.answers > 2300 && report.corrections == 0 && report.largest == 0, text(ping, " ", report.largest));
    }
}

/// Server and owner at 0.1 yards over the ground, falling, with no jump left.
private OwnState low(const ref MovementDef rules)
{
    OwnState start = {at: Tick(10), body_: Body(Vec3(0, -3, 0.1f), 0, Vec3.init, false, Vec3(0, 0, -5), Medium.air)};
    start.body_.airJumped = true;
    return start;
}

unittest // One press on input 1, the landing on input 2, the jump on input 3. It has one answer, when it runs, and nothing is in dispute.
{
    const rules = ours;
    const map = buildCollision(smallArena("../.."));
    foreach (reportAt; 1 .. 6)          // whichever step the first report shows
    {
        auto server = low(rules);
        auto owner = Mover(map, rules, server);
        InputQueue queue;
        JumpResult[] results;
        OwnState shown;
        uint serial, through;
        foreach (uint i; 1 .. 7)
        {
            const keys = i == 1 ? leap : still;
            owner.step(keys, 0);
            queue.receive([MoveInput(i, keys)]);
            const input = queue.take();
            const tookOff = predict(map, rules, server, input);
            server.at = Tick(10 + i);
            assert(tookOff == (i == 3));
            const batch = queue.finish(10 + i, tookOff, server.body_.remembers > 0);
            assert(batch == (i == 3 ? [JumpResult(13, 1, 1, 3, Kind.started)] : null), text(batch));
            results ~= batch;
            assert(queue.jumpThrough == (i < 3 ? 0 : i));
            if (i == reportAt)
            {
                shown = server;
                serial = queue.jumpSerial;
                through = queue.jumpThrough;
            }
            assert(owner.state.body_ == server.body_);
        }
        assert(owner.currentFlight.input == 1);
        const before = owner.state.body_;
        assert(owner.answer(shown, serial, through) == 0 && owner.state.body_ == before && !owner.movementUncertain, text(reportAt));
        foreach (result; results)
            assert(owner.result(result) == 0);
        assert(owner.state.body_ == before && !owner.movementUncertain && owner.currentFlight.input == 1, text(reportAt));
    }
}

unittest // A second press takes the place of the first, and a press that no ground came for is refused, both once.
{
    const rules = ours;
    const map = buildCollision(smallArena("../.."));
    auto server = low(rules);
    server.body_.position.z = 3;
    server.body_.velocity.z = 0;
    InputQueue queue;
    JumpResult[] results;
    foreach (uint i; 1 .. 12)
    {
        queue.receive([MoveInput(i, i == 1 || i == 4 ? leap : still)]);
        const tookOff = predict(map, rules, server, queue.take());
        results ~= queue.finish(i, tookOff, server.body_.remembers > 0);
        assert(queue.jumpThrough == (i < 4 ? 0 : i < 10 ? 3 : i));
    }
    assert(results == [JumpResult(4, 1, 1, 0, Kind.coalesced), JumpResult(10, 2, 4, 10, Kind.refused)], text(results));
}

unittest // The press on input 4 is lost in all four packets that repeat it, 4 to 11. The next ones still bring it, once, until there is an answer.
{
    const rules = ours;
    const map = buildCollision(smallArena("../.."));
    foreach (presses; [0, 4])
    {
        OwnState server = {at: Tick(0), body_: Body(Vec3(0, -3, 0), 0)};
        auto owner = Mover(map, rules, server);
        InputQueue queue;
        JumpResult[] results;
        int jumps;
        foreach (uint i; 1 .. 41)
        {
            owner.step(i == 4 ? leap : still, 0);
            const packet = owner.recent(8, presses);
            assert(packet.length <= 12 && packet[$ - 1].number == i);
            const extra = i > 11 && i < 20 && presses;  // unanswered until step 20, when the result has come back
            assert((packet[0].number == 4) == (i == 11 || extra), text(presses, " ", i));
            if (i % 2 == 0 && (i < 4 || i > 11))
                queue.receive(packet);
            const tookOff = predict(map, rules, server, queue.take());
            jumps += tookOff;
            server.at = Tick(i);
            results ~= queue.finish(i, tookOff, server.body_.remembers > 0);
            if (i == 19)
                foreach (result; results)
                    owner.result(result);
        }
        assert(jumps == (presses ? 1 : 0) && results.length == jumps, text(presses, results));
        assert(!presses || results[0].input == 4 && results[0].result == Kind.started);
    }
}

unittest // Without any answer the press goes with every packet until a report says that the server has closed its number.
{
    const rules = ours;
    const map = buildCollision(smallArena("../.."));
    OwnState server = {at: Tick(0), body_: Body(Vec3(0, -3, 0), 0)};
    auto owner = Mover(map, rules, server);
    InputQueue queue;
    foreach (uint i; 1 .. 90)
    {
        owner.step(i == 4 ? leap : still, 0);
        const packet = owner.recent(8, 4);
        if (i > 11)
            assert((packet[0].number == 4) == (i <= 68), text(i));      // 68 - 64 = 4
        queue.receive([MoveInput(i, i == 4 ? still : packet[$ - 1].buttons)][i == 4 .. $]);
        assert(!predict(map, rules, server, queue.take()));
        assert(!queue.finish(i, false).length);
        server.at = Tick(i);
        server.lastInput = queue.lastInput;
        owner.answer(server, queue.jumpSerial, queue.jumpThrough);
    }
}
