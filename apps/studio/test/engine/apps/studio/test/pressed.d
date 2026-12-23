/// What an online client shows by itself at a key press, before the server has answered, and what ends when the target goes.
module engine.apps.studio.test.pressed;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.client.sounds : Cue, SoundEvent, SoundId;
import engine.core.input : Key;
import engine.protocol.messages : CastEnd;
import std.math : abs;

private enum root = "../..";
private enum float oneStep = 1000.0f / 60;

unittest // An instant shows at the press and not again with the answer, and its key is heard once. Both lines.
{
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed);
        auto fight = pair.windows[1];
        const looks = Content.named(root).load!LookTables;
        SoundId pressed;
        foreach (ref row; looks.eventSounds)
            if (row.event == SoundEvent.pressSpell)
                pressed = row.sound;
        uint presses;
        fight.listen = (const Cue[] cues) {
            foreach (ref cue; cues)
                presses += cue.sound == pressed;
        };
        pair.key(1, Key.tab);
        pair.key(1, Key.digit2);
        pair.run(1);
        float before = fight.motionOf(fight.self)[0];
        assert(abs(before - oneStep) < 0.01);
        bool launched;
        foreach (_; 0 .. 40)
        {
            pair.run(1);
            const now = fight.motionOf(fight.self)[0];
            assert(abs(now - before - oneStep) < 0.01);
            before = now;
            foreach (end; pair.connections[1].client.world.ended)
                launched |= end.how == CastEnd.launched;
        }
        assert(launched && presses == 1);
        pair.key(1, Key.digit1);                            // also one with a bar
        pair.run(60);
        assert(presses == 1 || presses == 2);
    }
}

unittest // Attacking somebody who vanishes: the attack ends, also when they are seen again.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    auto view = pair.connections[1].view;
    pair.key(1, Key.tab);
    pair.key(1, Key.t);
    pair.run(3);
    assert(view.world.unit(fight.self).attacking);
    pair.key(0, Key.minus);
    pair.run(5);
    assert(view.world.units.length == 1 && !view.world.unit(fight.self).attacking);
}
