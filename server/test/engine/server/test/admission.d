/// Request identity across the movement boundary, through the real area dispatcher.
module engine.server.test.admission;

import engine.core.flags : Flags;
import engine.game.unit : Medium;
import engine.protocol;
import engine.server.test.support;
import std.algorithm : count;

private MoveInput jump(uint number)
{
    return MoveInput(number, 0, [Input(Flags!MoveButton(MoveButton.jump), 0)]);
}

unittest // Lost step 2 was guessed. Its late jump is applied once on step 3.
{
    auto area = duel(withoutLuck, mage, rogue, 10);
    Client one, other;
    area.enter(first);
    area.enter(second);
    area.receive(first, MoveInput(1, 0, [Input.init]));
    run(area, one, other, 33);
    assert(area.now == 2);
    area.receive(first, CastSpell(1, spell("fireball"), 2, 0));
    area.receive(first, jump(2));
    area.receive(first, MoveInput(3, 0, [Input.init]));
    run(area, one, other, 16);
    assert(area.state.unit(first).tookOff && one.jumps.length == 1);
    assert(one.answers.length == 1 && one.answers[0].result == CastResult.moving);
    assert(!one.started.length && !one.ended.length && !other.started.length && !other.ended.length);
}

unittest // Cancel either request before landing. Retransmission and repeated Escape do nothing.
{
    foreach (uint cancel; [1, 2])
    foreach (split; [false, true])
    {
        auto area = duel(withoutLuck, mage, rogue, 10);
        Client one, other;
        area.enter(first);
        area.enter(second);
        area.receive(first, jump(1));
        for (uint i = 0; i < 49; ++i)
            run(area, one, other, 16);
        assert(area.state.unit(first).body_.medium == Medium.air);
        foreach (uint id; [1, 2])
            area.receive(first, CastSpell(id, spell("frostbolt"), 2, 0));
        area.receive(first, StopCasting(cancel));
        area.receive(first, StopCasting(cancel));
        area.receive(first, CastSpell(cancel, spell("frostbolt"), 2, 0));
        area.receive(second, StopCasting(3 - cancel)); // same numbers, different player
        run(area, one, other, 16);
        assert(area.state.unit(first).cast_.request == 3 - cancel);
        assert(one.started.length == 1 && one.started[0].tick == 50 && one.started == other.started);
        if (split)
            area.receive(first, StopCasting(3 - cancel));
        run(area, one, other, 3000);
        assert(one.ended.length == 1 && one.ended == other.ended);
        assert(one.ended[0].how == (split ? CastEnd.stopped : CastEnd.launched));
        assert(one.answers.length == 2 && !other.answers.length);
        assert(one.answers.count!(a => a.request == cancel && a.result == CastResult.dropped) == 1);
        assert(one.answers.count!(a => a.request == 3 - cancel && a.result == CastResult.done) == 1);
    }
}

unittest // Fire Blast on 1, ready on 481. Landing on 469 puts it inside the queue window.
{
    foreach (cancel; [false, true])
    {
        auto area = duel(withoutLuck, mage, rogue, 10);
        Client one, other;
        area.enter(first);
        area.enter(second);
        area.receive(first, CastSpell(1, spell("fire_blast"), 2, 0));
        run(area, one, other, 6983);
        assert(area.now == 419 && one.answers[0].result == CastResult.done);
        one.forget();
        other.forget();
        area.receive(first, jump(1));
        run(area, one, other, 816);
        assert(area.now == 468 && area.state.unit(first).body_.medium == Medium.air);
        area.receive(first, CastSpell(2, spell("frostbolt"), 2, 0));
        area.receive(first, CastSpell(3, spell("fire_blast"), 2, 0));
        if (cancel)
            area.receive(first, StopCasting(3));
        run(area, one, other, 16);
        assert(one.answers.length == (cancel ? 2 : 1));
        assert(one.answers[0].request == 2 && one.answers[0].result == CastResult.dropped);
        run(area, one, other, 500);
        assert(!one.started.length && !other.started.length && one.answers.length == 2);
        assert(one.answers[1].request == 3 && one.answers[1].result == (cancel ? CastResult.dropped : CastResult.done));
        if (!cancel)
            assert(one.ended.length == 1 && one.ended[0].tick == 481);
    }
}
