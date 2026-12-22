/// The most recent public travel report can contradict the interpolated facing test.
module engine.apps.studio.test.travelfacing;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : dashSteps, ran;
import engine.client.predict.feedback : Feedback;
import engine.core.input : Key;
import engine.game.cast_ : whyNot;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events : CastFailure, CastLaunched;
import engine.game.unit : UnitId;
import engine.protocol : Opcode, decode;
import engine.protocol.units : encodePosition;
import wire = engine.protocol.messages;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum bind = SpellId(56);

private void tap(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // Both players run east from a three and a half yard gap. Keep each link seed with its player.
{
    auto bodies = Bodies.load();
    foreach (reverse; [false, true])
    foreach (delay; [true, false])
    foreach (moveM; [true, false])
    foreach (moveC; [true, false])
    {
        const m = reverse ? 1 : 0, c = 1 - m;
        auto pair = new Pair(delay, reverse ? caster : melee, reverse ? melee : caster,
            3.5, "free", bodies.sides, 1007, reverse, cast(float)(PI / 2));
        const conflict = delay && moveM && moveC;
        pair.run(conflict ? 82 : 35);
        tap(pair, 0, Key.tab);
        tap(pair, 1, Key.tab);
        pair.run(10);
        // The views contradict each other only between two reports of a Dash of just this length, on this recorded link.
        assert(dashSteps(pair.connections[m].view.world) == 15, "The moments below need a Dash of 15 steps");
        const start = pair.connections[m].client.world.own.state.body_.position.x;
        pair.key(m, Key.w);
        pair.key(c, Key.e);
        if (moveM)
            tap(pair, m, Key.f);
        if (moveC)
            tap(pair, c, Key.f);
        pair.run(30);

        auto link = pair.connections[m];
        auto picture = &link.client.world;
        auto world = link.view.world;
        const target = pair.connections[c].client.world.area.you;
        const id = link.view.local(target);
        const self = world.unit(link.view.own);
        const reason = whyNot(world, self, bind, id, false);
        const expected = moveM == moveC ? 1 : 0;
        const request = moveM ? 2 : 1;
        assert(!picture.own.movementUncertain);
        if (conflict)
        {
            // At key-down, view time 150 - 6 = 144. The newer travelling point
            // is a little ahead of us. The reliable end has not arrived.
            const pose = picture.units[target].pose;
            assert(world.now.number == 150 && picture.lastSnapshot == 147);
            assert(pose.travelling && pose.at.number == 147 && pose.position.x == start + 10.96875f);
            assert(abs(self.body_.position.x - start - (8 + ran(world, 17, self.id))) < 0.00001, text(self.body_.position.x - start, " ", ran(world, 1, self.id)));
            assert(world.unit(id).body_.position.x == start + 9.375f && reason == CastFailure.notFacing);
        }
        else if (expected)
            assert(!reason);
        else
        {
            // Both run, so Bind reaches 5 + 8/3 yards. Behind counts before too far.
            const late = delay && moveC;    // 5.125 yards in this view, 8.4 on the server
            assert(reason == (moveM ? CastFailure.notFacing : late ? CastFailure.none : CastFailure.outOfRange));
            if (late)
            {
                tap(pair, m, Key.digit4);
                uint refusals;
                foreach (_; 0 .. 30)
                {
                    pair.run(1);
                    foreach (answer; picture.answers)
                        refusals += answer.spell == bind.value && answer.result == wire.CastResult.outOfRange;
                }
                assert(refusals == 1);
                continue;
            }
        }

        const power = pair.windows[m].screen.player.power;
        tap(pair, m, Key.digit4);
        assert(picture.casts.canStop == conflict);
        const now = link.client.nowMs;
        assert(picture.casts.shown.globalLeft(now) == (expected && !conflict ? (now + 1000) - now : 0));
        if (conflict)
        {
            assert(!picture.casts.shown.spell && !pair.windows[m].screen.slots[3].cooldownLeft);
            assert(pair.windows[m].screen.player.power == power && world.unit(id).body_.position.x == start + 9.375f);
        }

        // The server checks at 117 direct, 121 delayed with Dash, 122 delayed walking. The two Dashes began 47 steps later.
        const decision = delay ? (conflict ? 164 : moveM ? 121 : 122) : 117;
        const server = pair.matches.stateOf(link.client.welcome.session);
        int received, launched, answered;
        foreach (t; 30 .. 60)
        {
            pair.run(1, (batch) {
                foreach (ref event; batch)
                    if (event.op == Opcode.castSpell)
                    {
                        const cast_ = decode!(wire.CastSpell)(event.body_);
                        assert(event.session == link.client.welcome.session && cast_.spell == bind.value);
                        assert(cast_.request == request && cast_.target == target && server.now.number + 1 == decision, text(server.now.number + 1));
                        ++received;
                    }
            });
            foreach (ref event; server.events)
                event.match!(
                    (const CastLaunched cast_) {
                        assert(cast_.spell == bind && cast_.request == request && server.now.number == decision);
                        assert(cast_.target == UnitId(target) && cast_.caster == UnitId(picture.area.you));
                        ++launched;
                    },
                    (const _) {},
                );
            foreach (answer; picture.answers)
            {
                assert(answer.spell == bind.value && answer.request == request && answer.tick == decision);
                assert(answer.result == wire.CastResult.done, text(answer.result));
                assert(t == (delay ? (conflict ? 44 : moveM ? 47 : 48) : 31));
                ++answered;
            }
        }
        assert(received == expected && launched == expected && answered == expected);
        assert(!picture.casts.canStop);
        foreach (observer; pair.connections)
        {
            int roots;
            foreach (aura; observer.client.world.units[target].auras)
                if (aura.data.spell == bind.value && aura.data.caster == picture.area.you)
                    ++roots;
            assert(roots == expected);
        }
    }
}

unittest // Public reports are per wire unit. A different unit can acquire the same local slot.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto link = pair.connections[0];
    auto world = link.view.world;
    auto picture = &link.client.world;
    auto enemy = &world.unit(other);
    enemy.body_.position.x -= 6;
    const at = cast(uint) world.now.number;
    Feedback feedback;
    void refused(CastFailure reason = CastFailure.notFacing)
    {
        wire.CastSpell message;
        bool predict;
        assert(feedback.press(link.client, world, first, bind, other, link.view.number(other), message, predict) == reason);
        assert(!message.request && !predict && !picture.casts.canStop);
    }

    auto seen = &picture.units[2];
    seen.pose.at = world.now;
    refused(); // ordinary walking
    seen.pose.travelling = true;
    seen.pose.position.x -= 6;
    refused(); // still behind
    seen.pose.position.x += 9;
    refused(); // now six yards ahead
    seen.pose.position.x -= 3;
    seen.pose.at.number = picture.lastSnapshot - 1;
    refused(); // superseded by a snapshot
    seen.pose.at = world.now;
    world.now.number += 6;
    refused(); // the delayed view has caught up even without a new snapshot
    world.now.number -= 6;
    seen.flags.remove(wire.MoverFlag.alive);
    refused();
    seen.flags.add(wire.MoverFlag.alive);
    enemy.alive = false;
    refused(CastFailure.targetDead);
    enemy.alive = true;
    enemy.body_.position.x -= 3;
    refused(CastFailure.outOfRange);
    enemy.body_.position.x += 3;
    world.unit(first).globalCooldownEnds.number = at + 25;
    refused(CastFailure.globalCooldown);
    world.unit(first).globalCooldownEnds = world.now;

    // Opposite sides of the south-west pillar, four yards apart.
    import engine.core.math : Vec3;
    const start = world.unit(first).body_.position, before = enemy.body_.position;
    world.unit(first).body_.position = Vec3(-8, -6, 0);
    enemy.body_.position = Vec3(-4, -6, 0);
    refused(CastFailure.notInSight);
    world.unit(first).body_.position = start;
    enemy.body_.position = before;

    wire.SpawnUnit spawn = {tick: at, unit: 9, kind: seen.kind, definition: seen.definition,
        level: seen.level, side: seen.side, name: seen.name, health: seen.vitals.health,
        maxHealth: seen.maxHealth, flags: seen.flags};
    const pos = enemy.body_.position;
    spawn.position = [pos.x + 1.5f, pos.y, pos.z];
    spawn.flags.add(wire.MoverFlag.travelling);
    link.client.on(spawn);
    const ahead = encodePosition([pos.x + 4.5f, pos.y, pos.z], picture.area.origin);
    const mover = wire.Mover(9, ahead, 0, spawn.flags);
    link.client.on(wire.TravelPoint(at + 6, 1, mover));
    link.client.on(wire.RemoveUnit(at, 2, wire.RemoveReason.hidden));
    refused(); // removed before the view is rearranged
    assert(link.view.arrange(*picture) && link.view.number(other) == 9);
    link.view.update(*picture, at + 6);
    wire.CastSpell message;
    bool predict;
    assert(whyNot(world, world.unit(first), bind, other, false) == CastFailure.notFacing);
    assert(!feedback.press(link.client, world, first, bind, other, link.view.number(other), message, predict));
    assert(message.target == 9 && message.request == 1 && !predict && picture.casts.canStop);
    link.client.on(wire.CastAnswer(at + 6, 1, bind.value, wire.CastResult.notFacing));
    spawn.unit = 2;
    spawn.tick = at + 6;
    link.client.on(spawn);
    assert(link.view.arrange(*picture) && link.view.number(other) == 2);
    link.view.update(*picture, at + 6);
    assert(link.view.number(UnitId(3)) == 9 && picture.units[9].pose.travelling);
    refused(); // only unit 9 has contrary evidence. Unit 2 has a fresh Track.
}

unittest // Facing precedes power and combo checks. A later refusal retires only its own request.
{
    auto pair = new Pair(false, ClassId(2), melee, 3, "free");
    auto link = pair.connections[0];
    auto world = link.view.world;
    auto picture = &link.client.world;
    auto self = &world.unit(first);
    self.powers[Power.energy].parts = 0;
    picture.units[2].pose.travelling = true;
    picture.units[2].pose.at = world.now;
    Feedback feedback;
    foreach (id; [16, 17])
    {
        const spell = SpellId(id);
        const reason = id == 16 ? CastFailure.notEnoughPower : CastFailure.needsComboPoints;
        wire.CastSpell message;
        bool predict;
        assert(feedback.press(link.client, world, first, spell, other, 2, message, predict) == reason);
        assert(!message.request && !predict);
        world.unit(other).body_.position.x -= 6;
        assert(whyNot(world, *self, spell, other, false) == CastFailure.notFacing);
        assert(!feedback.press(link.client, world, first, spell, other, 2, message, predict));
        assert(!predict && message.request == id - 15 && message.target == 2);
        assert(!picture.casts.shown.globalLeft(link.client.nowMs));
        world.unit(other).body_.position.x += 6;
    }
    link.client.on(wire.CastAnswer(45, 1, 16, wire.CastResult.notEnoughPower));
    assert(picture.casts.cancellations == [2]);
    link.client.on(wire.CastAnswer(46, 2, 17, wire.CastResult.needsComboPoints));
    assert(!picture.casts.canStop && !picture.casts.shown.spell);
}

/// Supply contradictory positions only in the local view. The server still sees the original gap.
private void contradict(Pair pair)
{
    auto link = pair.connections[0];
    auto world = link.view.world;
    const pos = world.unit(first).body_.position;
    world.unit(other).body_.position.x = pos.x - 3;
    auto pose = &link.client.world.units[2].pose;
    pose.travelling = true;
    pose.at = world.now;
    pose.position.x = pos.x + 3;
}

unittest // Contrary evidence is permission to ask. Six yards is still too far at evaluation.
{
    auto pair = new Pair(true, melee, caster, 6, "free");
    tap(pair, 0, Key.tab);
    auto link = pair.connections[0];
    auto picture = &link.client.world;
    contradict(pair);
    tap(pair, 0, Key.digit4);
    assert(picture.casts.canStop);
    int refusals;
    foreach (_; 0 .. 40)
    {
        pair.run(1);
        assert(!picture.casts.shown.globalLeft(link.client.nowMs));
        foreach (answer; picture.answers)
        {
            assert(answer.request == 1 && answer.result == wire.CastResult.outOfRange);
            ++refusals;
        }
    }
    assert(refusals == 1 && !picture.casts.canStop && !pair.windows[0].screen.slots[3].cooldownLeft);
}

unittest // A disputed press can arrive during an authoritative GCD the client no longer sees.
{
    foreach (cancel; [true, false])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        tap(pair, 0, Key.tab);
        tap(pair, 0, Key.digit1);
        pair.run(48); // Server began a 59-tick global on the second step. 13 ticks remain.
        auto link = pair.connections[0];
        auto server = pair.matches.stateOf(link.client.welcome.session);
        auto self = &server.unit(first);
        assert(self.globalCooldownEnds.number == server.now.number + 13);
        auto world = link.view.world;
        world.unit(first).globalCooldownEnds = world.now;
        contradict(pair);
        tap(pair, 0, Key.digit4);
        pair.run(2);
        assert(self.queued.request == 2 && self.queued.spell == bind && link.client.world.casts.canStop);
        if (cancel)
        {
            tap(pair, 0, Key.escape);
            tap(pair, 0, Key.escape);
        }
        else
            tap(pair, 0, Key.digit2); // ordinary queue reservation replaces the first
        uint[] stops;
        pair.run(2, (batch) {
            foreach (ref event; batch)
                if (event.op == Opcode.stopCasting)
                    stops ~= decode!(wire.StopCasting)(event.body_).request;
        });
        if (cancel)
            assert(stops == [2] && !self.queued.spell);
        else
            assert(!stops.length && self.queued.request == 3 && self.queued.spell == SpellId(54));
        pair.run(20);
        assert(!self.queued.spell && !link.client.world.casts.canStop && pair.windows[0].screen.hasTarget);
        assert(!link.client.world.cooldownLeft(bind.value, world.now));
        foreach (aura; server.unit(other).auras)
            assert(aura.spell != bind);
    }
}
