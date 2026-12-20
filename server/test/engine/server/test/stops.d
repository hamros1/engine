/// What a connection can prove about a grounded release.
module engine.server.test.stops;

import engine.core.flags : Flags;
import engine.protocol;
import engine.server.area : Area;
import engine.server.test.support;

private enum forward = Input(Flags!MoveButton(MoveButton.forward));
private enum neutral = Input.init;
private enum leap = Input(Flags!MoveButton(MoveButton.jump));

private Area running()
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    area.enter(first);
    area.enter(second);
    area.receive(first, MoveInput(1, 0, [forward]));
    area.advance();
    return area;
}

private CastSpell castAt(uint n, uint request = 1)
{
    return CastSpell(request, spell("frostbolt"), 2, 0, n);
}

unittest // Both channels in either order. The neutral input can already be named or still be on its way.
{
    foreach (sampled; [true, false])
    foreach (castFirst; [true, false])
    {
        auto area = running();
        Client owner, viewer;
        const cast_ = castAt(sampled ? 3 : 2);
        if (castFirst)
            area.receive(first, cast_);
        area.receive(first, sampled ? MoveInput(3, 0, [forward, neutral]) : MoveInput(2, 0, [forward]));
        if (!castFirst)
            area.receive(first, cast_);
        area.advance();
        owner.read(area, first);
        assert(!owner.answers.length && !area.state.unit(first).isCasting);
        assert(area.state.unit(first).waitingStop.input == 3);
        area.receive(first, cast_); // duplicate
        area.receive(first, MoveInput(3, 0, [neutral]));
        area.advance();
        owner.read(area, first);
        viewer.read(area, second);
        assert(owner.answers.length == 1 && owner.answers[0].result == CastResult.done);
        assert(owner.started.length == 1 && owner.started == viewer.started && viewer.started[0].tick == 3);
    }
}

unittest // Old, absent, forged or stale IDs neither rescue movement nor veto a normal start.
{
    foreach (n; [0u, 1u, 5u, uint.max])
    {
        auto area = running();
        area.receive(first, MoveInput(2, 0, [forward]));
        area.receive(first, castAt(n));
        area.advance();
        area.receive(first, MoveInput(3, 0, [neutral]));
        area.receive(first, castAt(n, 2));
        area.advance();
        Client owner;
        owner.read(area, first);
        assert(owner.answers.length == 2 && owner.answers[0].result == CastResult.moving);
        assert(owner.answers[1].result == CastResult.done && owner.started[0].tick == 3);
    }
}

unittest // Matching Escape wins on either side of the stop packet. A wrong number cannot cancel it.
{
    foreach (cancelFirst; [false, true])
    foreach (id; [0u, 1u, 2u])
    {
        auto area = running();
        area.receive(first, MoveInput(2, 0, [forward]));
        area.receive(first, castAt(2));
        area.advance();
        if (cancelFirst)
            area.receive(first, StopCasting(id));
        area.receive(first, MoveInput(3, 0, [neutral]));
        if (!cancelFirst)
            area.receive(first, StopCasting(id));
        area.advance();
        Client owner;
        owner.read(area, first);
        assert(owner.answers.length == 1 && owner.answers[0].request == 1);
        assert(owner.answers[0].result == (id == 1 ? CastResult.dropped : CastResult.done));
        assert(owner.started.length == (id != 1));
    }
}

unittest // A new release on the very step the previous wait expires has its own identity.
{
    foreach (cancel; [false, true])
    {
        auto area = running();
        area.receive(first, MoveInput(2, 0, [forward]));
        area.receive(first, castAt(2));
        area.advance();
        area.receive(first, MoveInput(3, 0, [forward]));
        area.receive(first, castAt(3, 2));
        area.receive(first, StopCasting(cancel ? 2 : 1));
        area.advance();
        area.receive(first, MoveInput(4, 0, [neutral]));
        area.advance();
        Client owner;
        owner.read(area, first);
        assert(owner.answers.length == 2);
        assert(owner.answers[0].request == 1 && owner.answers[0].result == CastResult.dropped);
        assert(owner.answers[1].request == 2 && owner.answers[1].result == (cancel ? CastResult.dropped : CastResult.done));
        assert(owner.started.length == !cancel && !area.state.unit(first).waitingStop.request);
    }
}

unittest // A guessed, skipped, opposed, resumed or jumping successor cannot become a later stop.
{
    foreach (kind; ["guess", "skip", "opposed", "resume", "jump"])
    {
        auto area = running();
        area.receive(first, MoveInput(2, 0, [forward]));
        area.receive(first, castAt(2));
        area.advance();
        if (kind == "skip")
            area.receive(first, MoveInput(18, 0, [neutral, neutral]));
        if (kind == "opposed")
            area.receive(first, MoveInput(3, 0, [Input(Flags!MoveButton(MoveButton.forward, MoveButton.back))]));
        if (kind == "resume")
            area.receive(first, MoveInput(3, 0, [forward]));
        if (kind == "jump")
            area.receive(first, MoveInput(3, 0, [leap]));
        area.advance();
        area.receive(first, MoveInput(4, 0, [neutral, neutral]));
        area.advance();
        Client owner;
        owner.read(area, first);
        assert(owner.answers.length == 1 && owner.answers[0].tick == 3 && owner.answers[0].result == CastResult.moving);
        assert(!owner.started.length && !area.state.unit(first).waitingStop.request);
    }
}

unittest // Guess 2 and 3. The review on step 60 holds real input 59. Only step 61 consumes 60.
{
    auto area = running();
    area.advance();
    area.advance();
    foreach (n; 4 .. 60)
    {
        area.receive(first, MoveInput(n, 0, [forward]));
        if (n == 59)
            area.receive(first, castAt(59));
        area.advance();
    }
    area.receive(first, MoveInput(60, 0, [neutral]));
    area.advance();
    assert(area.state.unit(first).waitingStop.input == 60);
    area.advance();
    Client owner;
    owner.read(area, first);
    assert(owner.answers.length == 1 && owner.answers[0].tick == 61 && owner.answers[0].result == CastResult.done);
}

unittest // Neither the old wait nor its request number crosses a reconnect.
{
    auto area = running();
    area.receive(first, MoveInput(2, 0, [forward]));
    area.receive(first, castAt(2));
    area.advance();
    area.leave(first);
    area.enter(first);
    area.receive(first, MoveInput(1, 0, [neutral]));
    area.advance();
    assert(!area.state.unit(first).isCasting && !area.state.unit(first).waitingStop.request);
    area.receive(first, castAt(0));
    area.advance();
    Client owner;
    owner.read(area, first);
    assert(owner.answers.length == 1 && owner.answers[0].tick == 4 && owner.answers[0].result == CastResult.done);
}

unittest // New travel cannot reuse a stop from an older transition or reach across a missing input.
{
    foreach (n; [2u, 3u, 6u])
    {
        auto area = running();
        area.receive(first, MoveInput(2, 0, [neutral]));
        area.advance();
        area.receive(first, MoveInput(3, 0, [forward]));
        area.advance();
        area.receive(first, MoveInput(4, 0, [forward]));
        area.receive(first, MoveInput(6, 0, [forward])); // no 5
        area.receive(first, castAt(n));
        area.advance();
        Client owner;
        owner.read(area, first);
        assert(owner.answers.length == 1 && owner.answers[0].result == CastResult.moving);
        assert(!area.state.unit(first).waitingStop.request);
    }
}

unittest // New wait, cancellation and target selection are distinct. Exactly one answer for each request.
{
    auto area = running();
    area.receive(first, MoveInput(3, 0, [forward, forward]));
    area.receive(first, castAt(3));
    area.receive(first, castAt(3, 2));
    area.receive(first, StopCasting(1));
    area.receive(first, SetTarget(0));
    area.advance();
    Client owner;
    owner.read(area, first);
    assert(owner.answers.length == 1 && owner.answers[0].request == 1 && owner.answers[0].result == CastResult.dropped);
    assert(area.state.unit(first).waitingStop.request == 2);
    area.advance();
    area.receive(first, MoveInput(4, 0, [neutral]));
    area.advance();
    owner.read(area, first);
    assert(owner.answers.length == 2 && owner.answers[1].request == 2 && owner.answers[1].result == CastResult.done);
    assert(owner.started.length == 1 && owner.started[0].target == 2);
}
