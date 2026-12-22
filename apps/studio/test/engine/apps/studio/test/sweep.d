/// A spell outside the global cooldown must not restart another button's sweep.
module engine.apps.studio.test.sweep;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.core.input : Key;
import engine.game.defs : ClassId;
import engine.game.unit : UnitId;
import engine.protocol.messages : CastResult;
import std.conv : text;
import std.math : abs;

private void tap(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

unittest // Slash, then Dash or Harden. On the delayed link repeat Harden before its reply.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    foreach (dash; [false, true])
    {
        auto pair = new Pair(delay, ClassId(3), ClassId(4), 3, "free", bodies.sides);
        auto client = &pair.connections[0].client;
        tap(pair, Key.tab);
        pair.run(21);
        tap(pair, Key.digit1);
        pair.run(30);
        const server = pair.matches.stateOf(client.welcome.session);
        const end = server.unit(UnitId(1)).globalCooldownEnds;
        const before = pair.windows[0].screen.slots[0];
        assert(end == client.world.globalEnds && before.cooldownLeft > 0);
        const bar = client.world.casts.shown;
        const start = client.nowMs + bar.globalLeft(client.nowMs) - bar.globalTotal;
        if (dash)
            pair.key(0, Key.s);
        tap(pair, dash ? Key.f : Key.digit6);
        if (dash)
            pair.key(0, Key.s, false);
        const repeat = delay && !dash;
        uint accepted, refused;
        foreach (i; 0 .. 60)
        {
            if (i == 1 && repeat)
                tap(pair, Key.digit6);
            pair.run(1);
            foreach (answer; client.world.answers)
            {
                assert(answer.spell == (dash ? 70 : 62));
                if (answer.request == 2 && answer.result == CastResult.done)
                    ++accepted;
                else
                {
                    assert(repeat && answer.request == 3 && answer.result == CastResult.cooldown);
                    ++refused;
                }
            }
            assert(server.unit(UnitId(1)).globalCooldownEnds == end);
            const slot = pair.windows[0].screen.slots[0];
            // First answer at 63 or 74, then 59 frames. Check every frame through expiry.
            if (pair.steps >= (delay ? 133 : 122))
                assert(!slot.cooldownLeft);
            else
            {
                assert(slot.cooldownLeft > 0);
                // A batched tick can trim the end. Total minus left is still elapsed time.
                assert(abs(slot.cooldownTotal - slot.cooldownLeft - (client.nowMs - start) / 1000) < 0.000001);
                if (!delay && i == 2)
                {
                    assert(abs(slot.cooldownLeft - 28.0 / 60) < 0.001);
                    assert(abs(slot.cooldownTotal - 59.0 / 60) < 0.001);
                }
            }
        }
        assert(accepted == 1 && refused == (repeat ? 1 : 0));
        assert(!pair.windows[0].screen.slots[0].cooldownLeft);
    }
}

unittest // Both answers can describe the new global cooldown before the queued bar takes over.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    foreach (dash; [false, true])
    foreach (turn; [0, -1, 1])
    {
        const press = (delay ? 120 : 122) + turn;
        auto pair = new Pair(delay, ClassId(3), ClassId(4), 3, "free", bodies.sides);
        auto client = &pair.connections[0].client;
        const server = pair.matches.stateOf(client.welcome.session);
        // Pair creates the match on connection, six pictures later on this link.
        const release = delay ? 126 : 123;
        const launch = delay ? 120 : 123;       // the early press and the next arrive in one step on the delayed link
        // With seeds 31/32 the answer reaches the owner twelve frames past the launch.
        const receipt = delay ? 132 : 123;
        const expires = delay ? 191 : 182;
        tap(pair, Key.tab);
        uint answers;
        foreach (frame; 41 .. expires + 1)
        {
            if (frame == 46)
            {
                tap(pair, Key.tab);
                pair.key(1, Key.tab);
            }
            if (frame == (delay ? 61 : 63) || frame == (delay ? 113 : 107))
                tap(pair, Key.digit1);
            if (frame == press)
            {
                if (dash)
                    pair.key(0, Key.s);
                tap(pair, dash ? Key.f : Key.digit6);
                if (dash)
                    pair.key(0, Key.s, false);
            }
            // The key at 127 sees the last completed picture, 126.
            if (frame == 127 && !delay && !turn)
            {
                const shown = pair.windows[0].screen.slots[0];
                assert(abs(shown.cooldownLeft - 56.0 / 60) < 0.001 && abs(shown.cooldownTotal - 59.0 / 60) < 0.001);
            }
            pair.run(1);
            const self = server.unit(UnitId(1));
            if (frame == release - 1)
                assert(self.queued.request == 2 && self.globalCooldownEnds.number == launch);
            if (frame >= release)
                assert(!self.queued.request && self.globalCooldownEnds.number == launch + 59);
            foreach (answer; client.world.answers)
            {
                assert(answer.result == CastResult.done);
                if (answer.request == 2)
                {
                    assert(answer.spell == 53 && answer.tick == launch && frame == receipt);
                    if (!turn)
                        assert(answers == 2 && answer.globalMs == 983);
                }
                if (answer.request == 3)
                {
                    assert(answer.spell == (dash ? 70 : 62) && answer.tick == launch + (delay && turn < 0 ? 0 : turn));
                    if (!turn)
                        assert(answers == 1 && answer.globalMs == 983 && frame == receipt);
                }
                ++answers;
            }
            if (frame < receipt)
                continue;
            const slot = pair.windows[0].screen.slots[0];
            const elapsed = (frame - receipt) / 60.0;
            if (frame == expires)
                assert(!slot.cooldownLeft);
            else
            {
                assert(slot.cooldownLeft > 0 && client.world.globalEnds.number == launch + 59);
                assert(abs(slot.cooldownTotal - slot.cooldownLeft - elapsed) < 0.000001);
                if (frame == receipt)
                {
                    assert(abs(slot.cooldownTotal - 59.0 / 60) < 0.001);
                }
            }
        }
        assert(answers == 3);
    }
}
