/// The movement key is a cast. Its direction is independent of targeting and steering.
module engine.apps.studio.test.dashonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : dashStep, dashSteps;
import engine.core.flags : Flags;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, OwnState;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : Body, UnitId;
import engine.protocol : Opcode, decode;
import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
import wire = engine.protocol.messages;
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);

private void tap(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // Both press and release between samples, without a target. Both see both moves.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, melee, caster, 10, "free", bodies.sides);
        float[2] x;
        foreach (i, link; pair.connections)
        {
            x[i] = link.client.world.own.state.body_.position.x;
            const key = i ? Key.s : Key.w;
            pair.key(i, key);
            tap(pair, i, Key.f);
            pair.key(i, key, false);
        }
        pair.run(1);
        foreach (i, link; pair.connections)
        {
            const b = link.client.world.own.state.body_, w = link.view.world;
            assert(abs(b.position.x - x[i] - dashStep(w)) < 0.0001);
            assert(b.travel.request == 1 && abs(b.travel.remaining - (8 / dashStep(w) - 1)) < 0.0001);
        }
        pair.run(64);
        foreach (i, link; pair.connections)
        {
            auto p = &link.client.world;
            const server = pair.matches.stateOf(link.client.welcome.session);
            const self = server.unit(UnitId(p.area.you));
            assert(abs(self.body_.position.x - x[i] - 8) < 0.0001);
            assert(self.body_.travel.serial == 1 && !self.body_.travel.remaining);
            assert(!self.attacking && !self.inCombat && !p.own.movementUncertain);
            assert(p.own.state.body_.position == self.body_.position);
            auto observer = pair.connections[1 - i];
            const visible = observer.view.world.unit(observer.view.local(p.area.you));
            assert(abs(visible.body_.position.x - x[i] - 8) <= 0.032);
        }
    }
}

private wire.CastSpell[] messages(Pair pair)
{
    wire.CastSpell[] sent;
    pair.connections[0].flush();
    foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
        if (event.op == Opcode.castSpell)
            sent ~= decode!(wire.CastSpell)(event.body_);
    return sent;
}

unittest // Disputed airborne ownership cannot suppress a possible grounded start.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto link = pair.connections[0];
    auto picture = &link.client.world;
    auto owner = picture.own;
    OwnState server = owner.state;
    const origin = cast(uint) picture.latest.number;
    server.at = Tick(origin);
    server.lastInput = 0;
    owner.reset(server);
    owner.step(Flags!Button(Button.jump), 0);
    wire.Snapshot m;
    m.tick = origin + 1;
    m.lastInput = m.jumpsOpen = 1;
    const b = server.body_;
    m.self.position = [b.position.x, b.position.y, b.position.z];
    m.self.velocity = [b.velocity.x, b.velocity.y, b.velocity.z];
    m.self.forwardSpeed = m.self.backwardSpeed = 1;
    m.self.flags = Flags!(wire.MoverFlag)(wire.MoverFlag.alive, wire.MoverFlag.mayTurn);
    link.client.on(m);
    link.view.update(*picture, picture.latest.number);
    assert(owner.movementUncertain && owner.currentFlight.input == 1);
    tap(pair, 0, Key.f); // a missing direction is definite, even here
    assert(!messages(pair).length);
    pair.key(0, Key.w);
    tap(pair, 0, Key.f);
    auto sent = messages(pair);
    assert(sent.length == 1 && sent[0].request == 1 && sent[0].spell == 70);
    assert(!sent[0].target && !sent[0].stopInput && sent[0].travelInput.length == 1);
    assert(sent[0].travelInput[0].flags == Flags!(wire.MoveButton)(wire.MoveButton.forward));
    owner.step(Flags!Button.init, 0);
    assert(!owner.state.body_.travel.serial && !link.view.world.unit(link.view.own).cooldowns.length);
}

unittest // focus loss, opposing keys, turning only, mouse running, selected enemy and held F
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    tap(pair, 0, Key.tab);
    tap(pair, 0, Key.f);
    pair.key(0, Key.w);
    pair.key(0, Key.s);
    tap(pair, 0, Key.f);
    pair.key(0, Key.s, false);
    InputEvent event = {kind: InputEvent.Kind.focusLost};
    pair.windows[0].handle(event);
    tap(pair, 0, Key.f);
    pair.key(0, Key.a);
    tap(pair, 0, Key.f);
    assert(!messages(pair).length);
    event.kind = InputEvent.Kind.buttonDown;
    event.button = MouseButton.left;
    pair.windows[0].handle(event);
    event.button = MouseButton.right;
    pair.windows[0].handle(event);
    pair.key(0, Key.f);
    auto sent = messages(pair);
    assert(sent.length == 1 && !sent[0].target && sent[0].request == 1);
    assert(sent[0].travelInput[0].flags == Flags!(wire.MoveButton)(wire.MoveButton.forward, wire.MoveButton.left));
    pair.run(3);
    assert(!messages(pair).length);
    pair.key(0, Key.f, false);
    assert(!messages(pair).length);
    auto rogue = new Pair(false, ClassId(2), ClassId(1), 10, "free");
    rogue.key(0, Key.w);
    tap(rogue, 0, Key.f);
    assert(!messages(rogue).length);
}

unittest // invalid packets cannot enqueue, change steering, launch, or spend a cooldown
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    const world = pair.connections[0].view.world;
    const seats = [Seat("A", melee, 80, 0, Body(Vec3(-5, -3, 0))),
        Seat("B", caster, 80, 1, Body(Vec3(5, -3, 0), PI))];
    auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), world.rules, world.map,
        world.rules.tables.matchModes[0].id, 1, 1, seats, 1);
    area.enter(first);
    area.enter(other);
    area.advance();
    area.take(first);
    auto forward = wire.Input(Flags!(wire.MoveButton)(wire.MoveButton.forward));
    auto reply(wire.CastSpell message)
    {
        area.receive(first, message);
        area.receive(first, message);
        area.advance();
        wire.CastAnswer[] answers;
        foreach (event; area.take(first))
            if (event.op == Opcode.castAnswer)
                answers ~= decode!(wire.CastAnswer)(event.body_);
        assert(answers.length == 1 && answers[0].request == message.request);
        return answers[0].result;
    }
    alias Result = wire.CastResult;
    uint request;
    assert(reply(wire.CastSpell(++request, 70)) == Result.dropped);
    assert(reply(wire.CastSpell(++request, 70, 2, 0, 0, [forward])) == Result.dropped);
    assert(reply(wire.CastSpell(++request, 70, 0, 0, 1, [forward])) == Result.dropped);
    assert(reply(wire.CastSpell(++request, 68, 2, 0, 0, [forward])) == Result.dropped);
    foreach (extra; [wire.MoveButton.jump, wire.MoveButton.rise, wire.MoveButton.sink])
    {
        auto bad = forward;
        bad.flags.add(extra);
        assert(reply(wire.CastSpell(++request, 70, 0, 0, 0, [bad])) == Result.dropped);
    }
    auto pitched = forward;
    pitched.pitch = 1;
    assert(reply(wire.CastSpell(++request, 70, 0, 0, 0, [pitched])) == Result.dropped);
    assert(reply(wire.CastSpell(++request, 70, 0, 0, 0, [wire.Input.init])) == Result.cannotMove);
    assert(reply(wire.CastSpell(request + 2, 70, 0, 0, 0, [forward])) == Result.done);
}
