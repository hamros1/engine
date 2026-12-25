/// Replay the original delivery schedule independently of the link's next random draw.
module engine.apps.rehearse.test.jumps;

import engine.assets.content : Content;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : Tables;
import engine.game.mapdata : MapTables, buildCollision;
import engine.game.rules : Rules;
import engine.game.unit : Medium;
import engine.protocol.messages : JumpResult, JumpResultKind;
import engine.server.intent : InputQueue;
import std.math : abs, PI;

private enum leap = Flags!Button(Button.jump), still = Flags!Button.init;
private alias Kind = JumpResultKind;

private struct Arena
{
    const CollisionMap map;
    const Rules rules;

    this(string set)
    {
        const content = Content.named("../..", set);
        map = buildCollision(content.at.load!MapTables);
        rules = new Rules(content.load!Tables);
    }

    Mover owner(OwnState start = OwnState.init)
    {
        return Mover(map, rules.movement, start);
    }

    bool step(ref OwnState state, MoveInput input)
    {
        return predict(map, rules.movement, state, input);
    }
}

private MoveInput recorded(uint number)
{
    auto keys = Flags!Button(number < 241 ? Button.right : Button.left);
    if (number == 235)
        keys.add(Button.jump);
    return MoveInput(number, keys, PI);
}

unittest // Second owner, steps 234–253. Tick 330 holds 238. Only tick 331 consumes 235.
{
    foreach (set; ["free", "wow"])
    foreach (resultFirst; [false, true])
    {
        auto arena = Arena(set);
        const speed = arena.rules.movement.runSpeed;    // 8.5 for ours and 7 for WoW's
        InputQueue queue;
        // Put the next buffer review on the 60th step, after five guesses.
        foreach (uint step; 1 .. 235)
        {
            // One earlier hold gives 233 consumed samples in 234 steps.
            const number = step > 60 ? step - 1 : step;
            if (step != 2 && step != 3 && step != 60)
                queue.receive([recorded(number)]);
            if (step == 4)
                queue.receive([recorded(2), recorded(3)]);
            const used = queue.take();
            assert(used.number == (step == 60 ? 59 : number));
            queue.finish(step + 90, false);
        }
        OwnState server;
        server.lastInput = 233;
        server.at = Tick(324);
        server.body_.position = Vec3(10, -1.8666665554f, -1.86264515e-8f);
        auto owner = arena.owner(server);
        OwnState[3] reports;
        uint[3] through;
        JumpResult outcome;
        foreach (uint step; 233 .. 254)
        {
            const input = recorded(step + 1);
            owner.step(input.buttons, input.facing);
            if (step >= 239 && step <= 247)
            {
                const tick = step + 86;
                if (step == 245)
                    foreach (uint number; 234 .. 240)
                        assert(!queue.receive([recorded(number)], tick).length);
                const used = queue.take();
                assert(used.buttons.has(Button.jump) == (tick == 331));
                server.at = Tick(tick);
                const tookOff = arena.step(server, used);
                auto batch = queue.finish(tick, tookOff);
                if (tick == 331)
                {
                    assert(batch == [JumpResult(331, 1, 235, 239, Kind.started)]);
                    outcome = batch[0];
                }
                else
                    assert(!batch.length);
                if (!(tick % 3))
                {
                    const index = (tick - 327) / 3;
                    reports[index] = server;
                    through[index] = queue.jumpThrough;
                }
            }
            if (step == 247 || step == 250)
            {
                const i = step == 247 ? 0 : 1;
                assert(reports[i].lastInput == (i ? 238 : 236) && through[i] < 235);
                assert(owner.answer(reports[i], 0, through[i]) == 0);
            }
            if (step >= 234)
            {
                assert(owner.state.body_.medium == Medium.air && owner.state.body_.velocity.y == speed);
                assert(owner.movementUncertain == (step >= 247));
            }
        }
        const before = owner.state.body_.position;
        // v·t - g·t²/2 after 20 and after 16 steps, with 9.1133 and 25.3147 of ours, or 7.9555 and 19.2911
        const high = set == "free" ? 1.631394 : 1.580106, low = set == "free" ? 1.530135 : 1.435561;
        assert(abs(before.z - high) < 0.00001 && abs(before.y - (speed * 21 / 60 - 1.866666)) < 0.000001);
        assert(reports[2].lastInput == 241 && through[2] == 239);
        if (resultFirst)
            assert(owner.result(outcome) == 0);
        else
            assert(owner.answer(reports[2], 1, through[2]) == 0);
        assert(owner.movementUncertain);
        const off = resultFirst ? owner.answer(reports[2], 1, through[2]) : owner.result(outcome);
        const after = owner.state.body_.position;
        // One extra horizontal step and 16 instead of 20 vertical steps.
        assert(abs(after.z - low) < 0.00001);
        assert(abs(after.y - (speed * 22 / 60 - 1.866666)) < 0.000001 && off == length(after - before));
        assert(owner.shown == before && owner.state.body_.velocity.y == speed && !owner.movementUncertain);
        assert(owner.result(outcome) == 0 && owner.answer(reports[0]) == 0);
        owner.step(still, PI);
        assert(abs(owner.shown.z - owner.state.body_.position.z - (high - low) * 0.85) < 0.00001);
    }
}

unittest // A sliding latest requirement alone could starve this player indefinitely.
{
    auto arena = Arena("free");
    foreach (uint delay; [6, 12])
    {
        InputQueue queue;
        OwnState server;
        auto owner = arena.owner;
        JumpResult[] sent;
        long last;
        foreach (uint i; 1 .. 901)
        {
            owner.step(leap, 0);
            queue.receive(owner.recent(1));
            const input = queue.take();
            server.at = Tick(i);
            sent ~= queue.finish(i, arena.step(server, input));
            assert(sent.length == i);
            if (i % 3 == 0)
                owner.answer(server, queue.jumpSerial, queue.jumpThrough);
            if (i > delay)
                owner.result(sent[i - delay - 1]);
            assert(owner.state.at.number >= last && i - owner.state.at.number <= 2 * delay + 3);
            last = owner.state.at.number;
            assert(!owner.movementUncertain && server.body_ == owner.state.body_);
        }
        foreach (result; sent[$ - delay .. $])
            owner.result(result);
        assert(owner.state.at.number == 900 && !owner.movementUncertain);
    }
}

unittest // While awaiting an outcome the server guesses past the client. Never fabricate inputs 2–6.
{
    auto arena = Arena("free");
    auto owner = arena.owner;
    owner.step(leap, 0);
    OwnState server;
    foreach (uint i; 1 .. 7)
        arena.step(server, MoveInput(i, i == 1 ? leap : still));
    server.at = Tick(6);
    owner.answer(server, 1, 1);
    assert(owner.recent(8).length == 0 && !owner.movementUncertain);
    owner.step(still, 0);
    assert(owner.recent(8) == [MoveInput(7)]);
    owner.result(JumpResult(1, 1, 1, 1, Kind.started));
    arena.step(server, MoveInput(7));
    assert(owner.state.body_ == server.body_ && owner.state.lastInput == 7);
    assert(!owner.movementUncertain);
}

unittest // No snapshot for eleven seconds. Input 661 retires 1, not the current physical movement.
{
    auto arena = Arena("free");
    foreach (uint anchor; [1, 300, 661, 666])
    {
        auto owner = arena.owner;
        OwnState server, report;
        foreach (uint i; 1 .. 667)
        {
            const buttons = i == 1 ? leap : still;
            arena.step(server, MoveInput(i, buttons));
            if (i == anchor)
                report = server;
            if (i <= 661)
            {
                owner.step(buttons, 0);
                assert(owner.state.body_ == server.body_ && owner.shown == server.body_.position);
                assert(owner.movementUncertain == (i == 661));
            }
        }
        assert(owner.recent(700).length == 660 && owner.recent(700)[0].number == 2);
        owner.answer(OwnState(Tick(1)));
        assert(owner.movementUncertain && owner.state.lastInput == 661);
        owner.result(JumpResult(1, 1, 1, 1, Kind.started));
        assert(owner.movementUncertain);
        report.at = Tick(anchor + 1);
        owner.answer(report, 1, anchor);
        assert(!owner.movementUncertain && owner.state.body_ == server.body_);
        owner.step(still, 0);
        assert(owner.state.lastInput == (anchor == 666 ? 667 : 662));
    }
}

unittest // Ordinary confirmation, with the exact takeoff snapshot missing, never delays attacks.
{
    auto arena = Arena("free");
    foreach (first; [false, true])
    {
        auto owner = arena.owner;
        OwnState server;
        foreach (uint i; 1 .. 7)
        {
            owner.step(i == 1 ? leap : still, 0);
            arena.step(server, MoveInput(i, i == 1 ? leap : still));
        }
        auto result = JumpResult(1, 1, 1, 1, Kind.started);
        server.at = Tick(6);
        if (first)
            owner.result(result);
        else
            owner.answer(server, 1, 1);
        assert(!owner.movementUncertain && owner.state.at == Tick(0));
        if (first)
            owner.answer(server, 1, 1);
        else
            owner.result(result);
        assert(!owner.movementUncertain && owner.state.at == Tick(6));
        assert(owner.answer(OwnState(Tick(3))) == 0 && owner.state.body_ == server.body_);
    }
}

unittest // Earlier corrections replay through the original press. Newer limits survive an older anchor.
{
    auto arena = Arena("free");
    auto owner = arena.owner;
    owner.step(Flags!Button(Button.forward, Button.jump), 0);
    OwnState start;
    start.at = Tick(1);
    start.body_.position.y = 1;
    start.limits.forward = 0.5;
    owner.answer(start);
    assert(!owner.movementUncertain && owner.state.body_.velocity.x == arena.rules.movement.runSpeed / 2 && owner.state.body_.position.y == 1);
    OwnState inAir = owner.state;
    inAir.at = Tick(2);
    owner.answer(inAir, 1, 1);
    inAir.at = Tick(3);
    inAir.limits.held = true;
    inAir.mayTurn = false;
    owner.answer(inAir, 2, 1);
    owner.result(JumpResult(2, 1, 1, 1, Kind.started));
    assert(owner.state.at == Tick(2) && owner.state.limits.held && !owner.state.mayTurn);
    owner.step(Flags!Button(Button.forward), 1);
    assert(owner.state.body_.velocity.x == 0 && owner.state.body_.facing == 0);
    assert(owner.state.body_.position.z > inAir.body_.position.z);
    owner.died();
    owner.result(JumpResult(3, 2, 2, 2, Kind.started));
    assert(!owner.state.alive && !owner.movementUncertain);
    assert(owner.answer(inAir, 2, 1) == 0 && !owner.state.alive);
}

unittest // Separate disagreements clear independently. A later ordinary press cannot keep the first one open.
{
    auto arena = Arena("free");
    foreach (kind; [Kind.refused, Kind.expired, Kind.coalesced])
    {
        auto owner = arena.owner;
        owner.step(leap, 0);
        owner.result(JumpResult(1, 1, 1, kind == Kind.refused ? 1 : 0, kind));
        assert(owner.movementUncertain);
        owner.step(leap, 0);
        owner.answer(OwnState(Tick(1), 1), 1, 1);
        assert(!owner.movementUncertain && owner.state.body_.medium == Medium.air);
        owner.result(JumpResult(2, 2, 2, 2, Kind.refused));
        assert(owner.movementUncertain);
        owner.answer(OwnState(Tick(2), 2), 2, 2);
        assert(!owner.movementUncertain && owner.state.body_.medium == Medium.ground);
    }
}

unittest // Before takeoff a root or stun denies the jump. A missed restriction can work the other way too.
{
    auto arena = Arena("free");
    foreach (stun; [false, true])
    {
        OwnState start;
        start.limits.held = true;
        start.mayTurn = !stun;
        auto owner = arena.owner(start);
        owner.step(leap, 1);
        assert(owner.state.body_.medium == Medium.ground && owner.state.body_.facing == (stun ? 0 : 1));
        owner.result(JumpResult(1, 1, 1, 1, Kind.started));
        assert(owner.movementUncertain);
        OwnState server;
        assert(arena.step(server, MoveInput(1, leap, 1)));
        server.at = Tick(1);
        owner.answer(server, 1, 1);
        assert(!owner.movementUncertain && owner.state.body_ == server.body_);
    }
    auto pool = Arena("wow");
    foreach (shallow; [false, true])
    {
        OwnState swimmer;
        swimmer.body_.position = Vec3(0, -20, shallow ? -1.9f : -2.2f);
        assert(pool.step(swimmer, MoveInput(1, leap)) == shallow);
        assert(swimmer.body_.medium == (shallow ? Medium.air : Medium.water));
    }
}

unittest // A press guessed early in flight can arrive after landing. Recovery is still one real attempt.
{
    auto arena = Arena("free");
    OwnState server;
    InputQueue queue;
    foreach (uint i; 1 .. 53)
    {
        if (i != 2)
            queue.receive([MoveInput(i, i == 1 ? leap : still)]);
        auto batch = queue.finish(i, arena.step(server, queue.take()));
        assert(batch.length == (i == 1));
    }
    assert(server.body_.medium == Medium.ground && queue.jumpThrough == 1);
    queue.receive([MoveInput(2, leap), MoveInput(53)]);
    assert(queue.finish(53, arena.step(server, queue.take())) == [JumpResult(53, 2, 2, 53, Kind.started)]);
    assert(server.body_.medium == Medium.air && queue.jumpThrough == 53);
}

unittest // Missing completely. A later boundary ends the dispute even without any result.
{
    auto arena = Arena("free");
    auto owner = arena.owner;
    owner.step(leap, 0);
    owner.answer(OwnState(Tick(1), 1));
    assert(owner.movementUncertain && owner.state.body_.medium == Medium.air);
    foreach (i; 2 .. 66)
        owner.step(still, 0);
    assert(owner.state.body_.medium == Medium.ground);
    owner.answer(OwnState(Tick(65), 65), 0, 65);
    assert(!owner.movementUncertain && owner.state.at == Tick(65));
}

unittest // One ordered read can end A and enter B. Both own input 1 and serial 1.
{
    import engine.client.state : ClientState;
    import engine.core.bytes : ByteWriter;
    import wire = engine.protocol;

    auto arena = Arena("free");
    foreach (oldFirst; [false, true])
    {
        auto client = ClientState(arena.map, arena.rules.movement);
        void receive(T)(T message)
        {
            ByteWriter writer;
            wire.encode(writer, message);
            client.read(wire.messageInfoFor!T.op, writer.bytes);
        }
        receive(wire.Welcome.init);
        wire.SpawnUnit spawn;
        spawn.unit = 1;
        spawn.flags.add(wire.MoverFlag.alive);
        wire.Snapshot snapshot;
        snapshot.tick = snapshot.jumpSerial = snapshot.lastInput = 1;       // nothing before it is open
        snapshot.self.flags = spawn.flags;
        receive(wire.EnterArea(0, 1, 1, 1, 1));
        receive(spawn);
        assert(client.move(leap, 0).newest == 1);
        auto result = JumpResult(1, 1, 1, 1, Kind.refused);
        if (!oldFirst)
            receive(snapshot);
        receive(result);
        assert(client.world.own.movementUncertain == oldFirst);
        receive(wire.EnterArea(0, 1, 2, 1, 1));
        receive(spawn);
        assert(client.move(leap, 0).newest == 1);
        receive(snapshot);
        assert(client.world.own.state.body_.medium == Medium.air && client.world.own.movementUncertain);
        receive(result);
        assert(client.world.own.state.body_.medium == Medium.ground && !client.world.own.movementUncertain);
    }
}

unittest // A reset during a wait, including after provisional landing, releases the old press.
{
    auto arena = Arena("free");
    foreach (duration; [1, 60])
    {
        auto owner = arena.owner;
        owner.step(leap, 0);
        owner.answer(OwnState(Tick(1), 1), 1, 1);
        foreach (step; 1 .. duration)
            owner.step(still, 0);
        assert(owner.movementUncertain);
        owner.reset(OwnState.init);
        assert(!owner.movementUncertain && !owner.recent(8).length);
        owner.step(leap, 0);
        owner.result(JumpResult(1, 1, 1, 1, Kind.started));
        assert(!owner.movementUncertain);
        OwnState server = owner.state;
        server.at = Tick(1);
        owner.answer(server, 1, 1);
        assert(owner.state.at == Tick(1));
    }
}

unittest // A matched success can precede an unexpected takeoff. One dispute cannot settle another. With WoW's rows, where the second press is refused here.
{
    auto arena = Arena("wow");
    auto owner = arena.owner;
    owner.step(leap, 0);
    OwnState first = owner.state;
    first.at = Tick(1);
    owner.result(JumpResult(1, 1, 1, 1, Kind.started));
    assert(!owner.movementUncertain);
    owner.step(leap, 0);
    owner.result(JumpResult(2, 2, 2, 2, Kind.started));
    assert(owner.movementUncertain);
    owner.answer(first, 1, 1);
    assert(owner.movementUncertain);
    first.at = Tick(2);
    first.lastInput = 2;
    owner.answer(first, 2, 2);
    assert(!owner.movementUncertain);
}

unittest // One replay crosses a hold, a stun, a slow and release, also across the end of the ring.
{
    import engine.game.movement : MoveLimits;

    auto arena = Arena("free");
    foreach (uint base; [1, 658])
    {
        auto owner = arena.owner;
        foreach (_; 0 .. base)
            owner.step(still, 0);
        OwnState server = owner.state;
        server.at = Tick(1);
        owner.answer(server, 1, base);
        // All eight inputs are sampled before the newer reports arrive.
        foreach (_; 0 .. 8)
            owner.step(Flags!Button(Button.forward), 0);
        void report(uint tick, uint through, MoveLimits limits)
        {
            server.at = Tick(tick);
            server.lastInput = base + through;
            server.limits = limits;
            server.mayTurn = !limits.held;
            owner.answer(server, 2, server.lastInput);
        }
        report(2, 2, MoveLimits(false, 0.5f, 0.5f));
        report(4, 2, MoveLimits(true));
        report(3, 2, MoveLimits.init); // stale even though it covers the same input
        report(5, 4, MoveLimits(false, 0.5f, 0.5f));
        report(6, 6, MoveLimits.init);
        owner.result(JumpResult(1, 1, base, base, Kind.refused));
        // Two running, two at rest, two at half speed and two running make five steps.
        const speed = arena.rules.movement.runSpeed;
        assert(abs(owner.state.body_.position.x - 5 * speed / 60) < 0.00001);
        assert(owner.state.body_.velocity.x == speed && owner.state.at == Tick(1));
        assert(owner.state.mayTurn && !owner.movementUncertain);

        owner.reset(OwnState.init);
        owner.answer(OwnState(Tick(1), 1), 1, 1);
        foreach (_; 0 .. 8)
            owner.step(Flags!Button(Button.forward), 0);
        owner.result(JumpResult(1, 1, 1, 1, Kind.refused));
        assert(abs(owner.state.body_.position.x - 8 * speed / 60) < 0.00001);
        assert(!owner.movementUncertain);
    }
}
