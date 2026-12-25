/// The leap and the running cast together in every picture, at a rate of the screen that is not the server's.
module engine.apps.studio.test.midcastpictures;

import engine.apps.studio.test.online : Pair;
import engine.core.input : InputEvent, Key;
import engine.core.math : dot, length, Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.net : LinkSimulation;
import std.conv : text;

unittest // Beam, and Lunge half a second into it. At 144 and 180 pictures the body goes on in each picture of the first 0.38 s of 0.45: with a delay the server can be a step ahead at the end, and the bar fills by the steps of Beam, 117 in all
{
    foreach (rate; [144.0, 180.0])
        foreach (line; [LinkSimulation(0, 0, 0, 0), LinkSimulation(50, 0, 0, 100), LinkSimulation(100, 0, 2, 100)])
        {
            auto pair = new Pair(line.delayMs > 0, ClassId(4), ClassId(3), 10, "free", null, 2, false, float.nan, -5, line: line);
            auto fight = pair.windows[0];
            auto client = &pair.connections[0].client;
            void picture()
            {
                const until = pair.seconds + 1 / rate;
                while ((pair.steps + 1) / 60.0 <= until)
                {
                    pair.seconds = ++pair.steps / 60.0;
                    pair.matches.step(pair.gate, pair.gate.poll(pair.seconds, &pair.matches.tickOf), pair.seconds);
                    pair.gate.flush();
                }
                pair.seconds = until;
                foreach (window; pair.windows)
                    window.advance(1 / rate, [1600, 900]);
            }
            void tap(Key key)
            {
                pair.key(0, key);
                pair.key(0, key, false);
            }
            double filled() { return client.world.casts.shown.filled(client.nowMs); }
            tap(Key.tab);
            foreach (_; 0 .. 60)
                picture();
            tap(Key.digit3);
            foreach (_; 0 .. cast(int)(rate / 2))
                picture();
            const start = fight.feet(fight.self);
            tap(Key.digit7);
            picture();                                      // the first step begins with the next picture at the latest
            auto was = fight.feet(fight.self);
            auto full = filled;
            Vec3 before;
            foreach (i; 0 .. cast(int)(0.38 * rate))
            {
                picture();
                const at = fight.feet(fight.self), way = at - was, now = filled;
                const context = text(rate, " ", line.delayMs, " ", i, " ", way, " ", now - full);
                assert(client.world.casts.shown.spell == SpellId(59), context);
                assert(length(way) > 0.05f && length(way) < 0.7f && (!i || dot(way, before) > 0), context);
                assert(now >= full && now - full < 2.1 / 117, context);        // bars go by the steps, as for every cast
                before = way;
                was = at;
                full = now;
            }
            foreach (_; 0 .. cast(int)(rate / 3))
                picture();
            const went = length(fight.feet(fight.self) - start);
            assert(went > 14.88f && went < 15.12f, text(rate, " ", line.delayMs, " ", went));     // what gliding.d leaves unseen
        }
}
