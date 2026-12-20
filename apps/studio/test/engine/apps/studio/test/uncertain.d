/// Use a real missed sample to exercise the movement and combat boundary.
module engine.apps.studio.test.uncertain;

import engine.apps.studio.test.online : Pair;
import engine.client.predict.feedback : Feedback;
import engine.client.sounds : Cue, SoundEvent, SoundId;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.core.input : Key;
import engine.game.cast_ : whyNot;
import engine.game.control : OwnState;
import std.math : abs;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events : CastFailure;
import engine.game.unit : Medium, UnitId;
import engine.protocol : decode, Opcode;
import wire = engine.protocol.messages;

private enum rogue = ClassId(2), melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum beam = SpellId(59), shard = SpellId(65);

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

private Pair disputed()
{
    auto pair = new Pair(false, caster, melee, 12, "free");
    press(pair, Key.tab);
    missed(pair);
    return pair;
}

/// Read the actual ordered messages. These tests supply their own server answers.
private void expect(Pair pair, uint[] casts, uint[] stops)
{
    pair.connections[0].flush();
    uint[] sent, cancelled;
    foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
    {
        if (event.op == Opcode.castSpell)
        {
            const message = decode!(wire.CastSpell)(event.body_);
            assert(message.target == 2);
            sent ~= message.request;
        }
        if (event.op == Opcode.stopCasting)
            cancelled ~= decode!(wire.StopCasting)(event.body_).request;
    }
    assert(sent == casts && cancelled == stops);
    assert(pair.windows[0].screen.hasTarget);
}

unittest // Both acceptance orders, with a split between the answer and the visible bar.
{
    foreach (uint accepted; 1 .. 3)
    {
        auto pair = disputed();
        auto client = &pair.connections[0].client;
        press(pair, Key.digit3);
        press(pair, Key.digit3);
        assert(!client.world.casts.shown.spell && !client.world.casts.shown.globalLeft(client.nowMs));
        client.on(wire.CastAnswer(41, accepted, beam.value, wire.CastResult.done));
        press(pair, Key.escape);
        press(pair, Key.escape);
        expect(pair, [1, 2], [1, 2]);
        client.beginStep(42);
        client.on(wire.CastStarted(41, 1, beam.value, 2, 2500));
        assert(client.world.casts.shown.requestNumber == accepted && client.world.casts.shown.spell == beam);
        press(pair, Key.escape);
        expect(pair, [], []);
        client.on(wire.CastAnswer(42, 3 - accepted, beam.value, wire.CastResult.dropped));
        client.on(wire.CastEnded(42, 1, beam.value, 2, wire.CastEnd.stopped));
        assert(!client.world.casts.canStop);
        press(pair, Key.escape);
        assert(!pair.windows[0].screen.hasTarget);
    }
}

unittest // Visible wins, even with an older unresolved submission. Later presses join at the back.
{
    auto pair = disputed();
    auto client = &pair.connections[0].client;
    press(pair, Key.digit3);
    corrected(pair);
    press(pair, Key.digit3);
    assert(client.world.casts.shown.requestNumber == 2);
    press(pair, Key.escape);
    expect(pair, [1, 2], [2]);
    client.on(wire.CastAnswer(41, 2, beam.value, wire.CastResult.moving));
    press(pair, Key.escape);
    expect(pair, [], [1]);
    missed(pair);
    press(pair, Key.digit1);
    press(pair, Key.escape);
    expect(pair, [3], [3]);
    client.on(wire.CastAnswer(42, 1, beam.value, wire.CastResult.dropped));
    client.on(wire.CastAnswer(42, 3, shard.value, wire.CastResult.done));
    client.beginStep(43);
    client.on(wire.CastEnded(42, 1, shard.value, 2, wire.CastEnd.launched));
    assert(client.world.endRequests == [3] && !client.world.casts.canStop);
}

unittest // The instant launched before cancellation. Its missile and damage still reach both windows.
{
    auto pair = disputed();
    auto fight = pair.windows[0];
    pair.run(1); // Free uses the same sound for target selection and a spell press.
    const before = fight.screen;
    int sounds;
    SoundId pressed;
    foreach (ref row; Content.named("../..", "free").load!LookTables.eventSounds)
        if (row.event == SoundEvent.pressSpell)
            pressed = row.sound;
    assert(pressed);
    fight.listen = (const Cue[] cues) {
        foreach (cue; cues)
            if (cue.sound == pressed)
                ++sounds;
    };
    press(pair, Key.digit1);
    assert(fight.screen.player.power == before.player.power && !fight.screen.slots[0].cooldownLeft);
    press(pair, Key.escape);
    pair.run(1);
    assert(sounds == 1);
    pair.run(55);
    assert(fight.screen.hasTarget && fight.screen.target.health < before.target.health);
    assert(fight.screen.target.health == pair.windows[1].screen.player.health);
    assert(!pair.connections[0].client.world.casts.canStop);
}

unittest // A queued request gets no answer until it runs or drops. Cancel before the GCD ends.
{
    auto pair = disputed();
    auto client = &pair.connections[0].client;
    press(pair, Key.digit1);
    pair.run(59); // 1500 ms with 784 haste gives 1210 ms or 73 ticks. 14 left, inside the 24 tick queue window.
    missed(pair); // The earlier flight has landed. Dispute this queued press too.
    press(pair, Key.digit3);
    pair.run(3);
    assert(!client.world.casts.shown.spell && client.world.casts.canStop);
    press(pair, Key.escape);
    press(pair, Key.escape);
    pair.run(25);
    assert(!client.world.casts.canStop && pair.windows[0].screen.hasTarget);
    assert(!client.world.units[1].casting.spell);
}

unittest // Ordinary jumping and instant attacking stay immediate, including inputs still in flight.
{
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed, caster, melee, 12, "free");
        auto client = &pair.connections[0].client;
        press(pair, Key.tab);
        press(pair, Key.space);
        pair.run(1);
        assert(client.world.own.state.body_.medium == Medium.air);
        assert(!client.world.own.movementUncertain);
        const health = pair.windows[0].screen.target.health;
        press(pair, Key.digit1);
        assert(client.world.casts.shown.globalLeft(client.nowMs) == 1210);
        pair.run(60);
        assert(pair.windows[1].screen.player.health < health);
        assert(pair.windows[0].screen.target.health == pair.windows[1].screen.player.health);
    }
}

unittest // First failure wins. Range can hide either missing energy or missing combo points.
{
    auto pair = new Pair(false, rogue, melee, 3, "free");
    auto link = pair.connections[0];
    auto world = link.view.world;
    auto unit = &world.unit(first);
    Feedback feedback;
    wire.CastSpell message;
    bool predict;
    CastFailure check(uint id, UnitId target = other)
    {
        return feedback.press(link.client, world, first, SpellId(id), target, link.view.number(target), message, predict);
    }

    missed(pair);
    unit.powers[Power.energy].parts = 0;
    assert(check(16) == CastFailure.notEnoughPower && !message.request);
    assert(check(17) == CastFailure.needsComboPoints && !message.request);
    assert(check(16, UnitId.init) == CastFailure.noTarget && !message.request);
    assert(check(16, first) == CastFailure.badTarget && !message.request);
    const start = unit.body_.position;
    unit.body_.position.x -= 20;
    foreach (id; [16, 17])
    {
        assert(whyNot(world, *unit, SpellId(id), other, false) == CastFailure.outOfRange);
        assert(check(id) == CastFailure.none && message.target == 2 && !predict);
    }
    unit.globalCooldownEnds.number = world.now.number + 25;
    assert(check(17) == CastFailure.globalCooldown && !message.request);
    unit.globalCooldownEnds = world.now;
    unit.body_.position = start;
    unit.body_.facing = 3;
    assert(whyNot(world, *unit, SpellId(16), other, false) == CastFailure.notFacing);
    assert(check(16) == CastFailure.none && message.target == 2 && !predict);
    corrected(pair);
    unit.body_.facing = 3;
    assert(check(16) == CastFailure.notFacing && !message.request);
}

unittest // A disputed moving refusal can be legal on the server. An unrelated self instant stays immediate.
{
    auto pair = disputed();
    auto link = pair.connections[0];
    auto world = link.view.world;
    auto unit = &world.unit(first);
    unit.body_.medium = Medium.air;
    unit.powers[Power.mana].parts = 0;
    assert(whyNot(world, *unit, beam, other, false) == CastFailure.moving);
    press(pair, Key.digit3);
    assert(link.client.world.casts.canStop && !link.client.world.casts.shown.spell);
    assert(!link.client.world.casts.shown.globalLeft(link.client.nowMs));
    Feedback feedback;
    wire.CastSpell message;
    bool predict;
    assert(!feedback.press(link.client, world, first, SpellId(62), first, 1, message, predict));
    assert(predict && message.request == 2);
    pair.run(4);
    assert(link.client.world.casts.shown.spell == beam);
    assert(link.client.world.casts.shown.requestNumber == 1);
}

unittest // Cover in the local view, and a real refusal from the server with only one press.
{
    import engine.core.math : Vec3;

    auto pair = disputed();
    auto link = pair.connections[0];
    auto world = link.view.world;
    world.unit(first).body_.position = Vec3(2, 6, 0);
    world.unit(other).body_.position = Vec3(10, 6, 0);
    assert(whyNot(world, world.unit(first), beam, other, false) == CastFailure.notInSight);
    press(pair, Key.digit3);
    expect(pair, [1], []);
    assert(!link.client.world.casts.shown.spell);

    auto far = new Pair(true, melee, caster, 12, "free");
    auto client = &far.connections[0].client;
    missed(far);
    press(far, Key.tab);
    press(far, Key.digit1);
    assert(client.world.casts.canStop && !client.world.casts.shown.globalLeft(client.nowMs));
    uint answers;
    foreach (_; 0 .. 40)
    {
        far.run(1);
        foreach (answer; client.world.answers)
        {
            assert(answer.request == 1 && answer.result == wire.CastResult.outOfRange);
            ++answers;
        }
    }
    assert(answers == 1 && !client.world.casts.canStop);
}

private void corrected(Pair pair)
{
    auto link = pair.connections[0];
    auto picture = &link.client.world;
    OwnState grounded = picture.reported;
    grounded.lastInput = picture.own.state.lastInput;
    grounded.at.number = picture.latest.number + 2;
    picture.own.answer(grounded, 0, grounded.lastInput);
    assert(!picture.own.movementUncertain);
    link.view.update(*picture, picture.latest.number);
}

/// Simulate the missing packet. This press exists only in the owner's history.
private void missed(Pair pair)
{
    import engine.core.flags : Flags;
    import engine.game.control : Button;

    auto link = pair.connections[0];
    auto picture = &link.client.world;
    OwnState guess = picture.own.state;
    auto message = link.client.move(Flags!Button(Button.jump), guess.body_.facing);
    guess.lastInput = message.newest;
    if (picture.latest > guess.at)
        guess.at = picture.latest;
    ++guess.at.number;
    picture.own.answer(guess, 0, message.newest - 1);
    link.view.update(*picture, picture.latest.number);
    assert(picture.own.state.body_.medium == Medium.air && picture.own.movementUncertain);
}

unittest // A missing standing jump must not suppress a legal Beam or predict a visible cast.
{
    foreach (set; ["free", "wow"])
    {
        auto pair = new Pair(false, caster, melee, 12, set);
        press(pair, Key.tab);
        missed(pair);
        auto client = &pair.connections[0].client;
        press(pair, Key.digit3);
        assert(client.world.casts.canStop && !client.world.casts.shown.spell);
        assert(!client.world.casts.shown.globalLeft(client.nowMs));
        pair.run(5);
        assert(client.world.casts.shown.spell == beam && client.world.casts.shown.requestNumber == 1);
    }
}

unittest // At 4.75 yards the extra 0.144545 vertical yards cross the five-yard melee limit.
{
    import engine.core.math : length;

    foreach (set; ["free", "wow"])
    foreach (reverse; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 4.75, set);
        press(pair, Key.tab);
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        OwnState at = picture.own.state;
        const target = link.view.world.unit(other).body_.position;
        at.body_.medium = Medium.air;
        at.body_.position.z = target.z + (reverse ? 1.435561f : 1.580106f);
        picture.own.reset(at);
        ++at.at.number;
        at.body_.position.z = target.z + (reverse ? 1.580106f : 1.435561f);
        picture.own.answer(at);
        link.view.update(*picture, picture.latest.number);
        const physical = link.view.world.unit(first).body_.position;
        const shown = pair.windows[0].feet(first);
        assert(!picture.own.movementUncertain && physical == at.body_.position && shown == picture.own.shown);
        assert((length(target - physical) <= 5) == !reverse && (length(target - shown) <= 5) == reverse);
        assert(pair.windows[0].screen.slots[0].tooFar == reverse);
        press(pair, Key.digit1);
        assert(abs(picture.casts.shown.globalLeft(link.client.nowMs) - (reverse ? 0 : 1000)) < 1e-9);
        expect(pair, reverse ? [] : [1u], []);
    }
}

unittest // Attack early, around the acknowledgement, and late in successive ordinary flights.
{
    foreach (set; ["free", "wow"])
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed, caster, melee, 12, set);
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        press(pair, Key.tab);
        uint request;
        foreach (pressAt; [1, 13, 36])
        {
            press(pair, Key.space);
            uint answers, launches;
            ++request;
            foreach (frame; 1 .. 121)
            {
                pair.run(1);
                assert(!picture.own.movementUncertain);
                if (frame == pressAt)
                {
                    assert(picture.own.state.body_.medium == Medium.air);
                    press(pair, Key.digit1);
                    assert(abs(picture.casts.shown.globalLeft(link.client.nowMs) - 1210) < 1e-9);
                }
                foreach (answer; picture.answers)
                {
                    assert(answer.request == request && answer.result == wire.CastResult.done);
                    ++answers;
                }
                foreach (number; picture.endRequests)
                    if (number == request)
                        ++launches;
            }
            assert(answers == 1 && launches == 1);
        }
    }
}

unittest // Smoothing across a facing boundary or the edge of a pillar cannot decide eligibility.
{
    import engine.core.math : Vec3;

    foreach (cover; [false, true])
    foreach (reverse; [false, true])
    {
        auto pair = new Pair(false, cover ? caster : melee, cover ? melee : caster, 3, "free");
        auto link = pair.connections[0];
        auto picture = &link.client.world;
        auto world = link.view.world;
        OwnState at = picture.own.state;
        const valid = cover ? Vec3(2, 9, 0) : Vec3(-1, 0, 0);
        const invalid = cover ? Vec3(2, 6, 0) : Vec3(1, 0, 0);
        at.body_.position = reverse ? valid : invalid;
        picture.own.reset(at);
        ++at.at.number;
        at.body_.position = reverse ? invalid : valid;
        picture.own.answer(at);
        link.view.update(*picture, picture.latest.number);
        world.unit(other).body_.position = cover ? Vec3(10, 9, 0) : Vec3.init;
        auto drawn = world.unit(first);
        drawn.body_.position = pair.windows[0].feet(first);
        const id = cover ? shard : SpellId(53);
        const failure = cover ? CastFailure.notInSight : CastFailure.notFacing;
        assert(whyNot(world, drawn, id, other, false) == (reverse ? CastFailure.none : failure));
        Feedback feedback;
        wire.CastSpell message;
        bool predict;
        assert(feedback.press(link.client, world, first, id, other, 2, message, predict)
            == (reverse ? failure : CastFailure.none));
        assert(predict == !reverse && message.request == (reverse ? 0 : 1));
    }
}

unittest // Both modified casts still reach the gate, with no speculative cost, stack use or cooldown.
{
    import engine.game.launch : trigger;

    foreach (spec; [melee, caster])
    {
        auto pair = new Pair(false, spec, spec == melee ? caster : melee, 3, "free");
        press(pair, Key.tab);
        missed(pair);
        auto link = pair.connections[0];
        auto world = link.view.world;
        foreach (_; 0 .. 3)
            trigger(world, world.unit(first), SpellId(spec == melee ? 66 : 67), first);
        const before = pair.windows[0].screen;
        assert(before.slots[2].glows);
        press(pair, Key.digit3);
        assert(!link.client.world.casts.shown.spell && !link.client.world.casts.shown.globalLeft(link.client.nowMs));
        const after = pair.windows[0].screen;
        assert(after.slots[2].glows && !after.slots[2].cooldownLeft && after.player.power == before.player.power);
        expect(pair, [1], []);
    }
}

unittest // A known target can slip out of local stealth detection. Only the server knows for sure.
{
    import engine.game.launch : trigger;

    auto pair = disputed();
    auto world = pair.connections[0].view.world;
    trigger(world, world.unit(other), SpellId(22), other);
    world.unit(first).body_.facing = 3;
    assert(whyNot(world, world.unit(first), shard, other, false) == CastFailure.cannotSee);
    const count = pair.windows[0].screen.slots[0].uses;
    press(pair, Key.digit1);
    assert(count.length && pair.windows[0].screen.slots[0].uses == count);
    assert(!pair.windows[0].screen.slots[0].cooldownLeft);
    assert(!pair.windows[0].screen.hasTarget);
    auto link = pair.connections[0];
    link.view.update(link.client.world, link.client.world.latest.number); // The target reappears.
    expect(pair, [1], []);
}
