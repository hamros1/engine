/// A result can unlock an older body after newer snapshots have changed permission to move.
module engine.apps.studio.test.restrictions;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : ran;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, OwnState;
import engine.game.defs : ClassId, SpellId;
import engine.game.events : CastFailure;
import engine.game.unit : Medium, UnitId;
import engine.protocol : decode, Opcode;
import wire = engine.protocol.messages;
import std.math : abs;

private enum root = 56, slow = 60, stun = 61;
private enum beam = 59, slash = 53;

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

unittest // Check the packet itself before another client step, in both directions.
{
    foreach (effect; [root, stun, slow])
    foreach (removed; [false, true])
    foreach (spell; [beam, slash])
    {
        const casting = spell == beam;
        auto pair = new Pair(false, ClassId(casting ? 4 : 3), ClassId(casting ? 3 : 4), casting ? 5.25 : 8.25, "free");
        press(pair, Key.tab);
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        auto owner = picture.own;
        OwnState start = owner.state;
        start.limits.held = true;
        start.body_.facing = 0;
        owner.reset(start);
        const first = start.lastInput + 1;
        const tick = cast(uint) picture.latest.number + 1;
        owner.step(Flags!Button(Button.jump), 0);
        owner.step(Flags!Button(Button.jump), 0);
        owner.step(Flags!Button.init, 0);
        // The server guessed the second press and recovered it later. Neither result has arrived.
        foreach (uint serial; 1 .. 3)
        {
            const restricted = serial == 1 ? removed : !removed;
            OwnState report = start;
            report.at.number = tick + serial * 3;
            report.lastInput = start.lastInput + serial * 3;
            report.mayTurn = !(restricted && effect == stun);
            report.limits.held = restricted && effect != slow;
            report.limits.forward = report.limits.backward = restricted && effect == slow ? 0.5f : 1;
            owner.answer(report, serial, serial == 1 ? first : report.lastInput);
        }
        if (!removed)
            link.client.on(wire.AuraChanged(tick + 6, 1, 1, wire.AuraChange.applied, effect, 2, 1, 3000, 3000));
        foreach (i; 0 .. 3)
        {
            auto buttons = casting ? Flags!Button.init : Flags!Button(Button.forward);
            if (casting && !i)
                buttons.add(Button.jump);
            owner.step(buttons, casting ? 1 : 0);
        }
        const before = owner.state.body_;
        link.client.on(wire.JumpResult(tick, 1, first, first, wire.JumpResultKind.refused));
        assert(owner.state.at.number == tick + 3 && !owner.movementUncertain);
        const body_ = owner.state.body_;
        assert(body_ == before && length(owner.shown - body_.position) < 0.00001);
        const held = !removed && effect != slow;
        const stunned = !removed && effect == stun;
        const airborne = casting && !held;
        const speed = casting || held ? 0 : link.view.world.rules.movement.runSpeed * (removed ? 1 : 0.5);
        assert(body_.medium == (airborne ? Medium.air : Medium.ground));
        assert((owner.currentFlight !is null) == airborne);
        assert(body_.facing == (casting && !stunned ? 1 : 0));
        // 3/60 s of movement. Jump height = 7.9555t - 19.2911t²/2.
        const delta = Vec3(cast(float)(speed / 20), 0, airborne ? 0.373661f : 0);
        assert(length(body_.position - start.body_.position - delta) < 0.00001);
        assert(length(body_.velocity - Vec3(cast(float) speed, 0, airborne ? 6.990945f : 0)) < 0.00001);
        link.view.update(*picture, picture.latest.number);
        auto world = link.view.world;
        const reason = stunned ? CastFailure.stunned
            : casting ? (held ? CastFailure.none : CastFailure.moving)
            : removed ? CastFailure.none : CastFailure.outOfRange;
        assert(whyNot(world, world.unit(UnitId(1)), SpellId(spell), UnitId(2), false) == reason);
        press(pair, casting ? Key.digit3 : Key.digit1);
        link.flush();
        uint requests;
        foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
            if (event.op == Opcode.castSpell)
            {
                auto cast_ = decode!(wire.CastSpell)(event.body_);
                assert(cast_.request == 1 && cast_.spell == spell && cast_.target == 2);
                requests++;
            }
        assert(requests == (reason == CastFailure.none ? 1 : 0));
    }
}
