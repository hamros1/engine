/// The leap and the running cast together in every picture, at a rate of the screen that is not the server's.
module engine.apps.studio.test.midcastpictures;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.pictures : Screen;
import engine.core.input : InputEvent, Key;
import engine.core.math : dot, length, normalized, Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.net : LinkSimulation;
import engine.scene.frame : Frame;
import std.conv : text;
import std.math : abs;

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

unittest // The same at 60 pictures too, and with pictures of uneven length: nothing goes back during the leap, at the landing or after it. Then W for one picture: on the server
         // one step, or two if it lies across the end of one. It is drawn within a step of there, and nobody slides back when the key goes up
{
    foreach (rate; [60.0, 144.0, 180.0])
        foreach (uneven; [false, true])
            foreach (line; [LinkSimulation(0, 0, 0, 0), LinkSimulation(50, 0, 0, 100), LinkSimulation(100, 0, 2, 100)])
            {
                auto s = Screen(new Pair(line.delayMs > 0, ClassId(4), ClassId(3), 10, "free", null, 2, false, float.nan, -5, line: line), rate, uneven);
                auto fight = s.pair.windows[0];
                auto client = &s.pair.connections[0].client;
                auto server = cast(World) s.pair.matches.stateOf(client.welcome.session);
                const me = UnitId(client.world.area.you), he = UnitId(s.pair.connections[1].client.world.area.you);
                void tap(Key key)
                {
                    s.pair.key(0, key);
                    s.pair.key(0, key, false);
                }
                tap(Key.tab);
                foreach (_; 0 .. 60)
                    s.picture;
                const health = server.unit(he).health, run = server.rules.movement.runSpeed * client.world.own.state.limits.forward / 60;
                tap(Key.digit3);
                foreach (_; 0 .. cast(int)(rate / 2))
                    s.picture;
                const start = fight.feet(fight.self), away = normalized(server.unit(me).body_.position - server.unit(he).body_.position);
                tap(Key.digit7);
                float worst = 0, went = 0;
                void goesOn(Vec3 way, float sign)
                {
                    const was = fight.feet(fight.self);
                    s.picture;
                    const on = dot(fight.feet(fight.self) - was, way) * sign;
                    went += on;
                    worst = on < worst ? on : worst;
                }
                int pictures;
                while (client.world.casts.shown.spell)
                {
                    goesOn(away, 1);
                    assert(++pictures < 3 * rate);
                }
                foreach (_; 0 .. cast(int)(rate / 2))
                    goesOn(away, 1);
                const context = text(rate, " ", uneven, " ", line.delayMs, " went ", went, " worst ", worst);
                assert(pictures > 1.2 * rate && went > 14.88f && went < 15.12f && worst > -0.01f, context);     // 1.45 s of Beam were left
                assert(server.unit(he).health < health && !server.unit(me).isCasting, context);
                went = worst = 0;
                const stood = server.unit(me).body_.position;
                s.pair.key(0, Key.w);
                goesOn(away, -1);
                s.pair.key(0, Key.w, false);
                foreach (_; 0 .. cast(int) rate)
                    goesOn(away, -1);
                const at = server.unit(me).body_.position, really = length(at - stood), after = text(rate, " ", uneven, " ", line.delayMs, " went ", really, " drawn ", went, " worst ", worst, " step ", run);
                assert((abs(really - run) < 0.001f || abs(really - 2 * run) < 0.001f) && went > 0 && worst > -0.002f, after);
                assert(length(fight.feet(fight.self) - at) < run + 0.002f, after);
            }
}

unittest // The ground under Open Core breaks where the cast began, and stays broken there when Lunge carries its caster 15 yards off, also one that comes before the
         // server has said that the cast goes on. The dark middle of the cracks is 0.04 yards over the ground
{
    import engine.client.view.effects : drawEffects;
    import engine.game.defs : Power;
    import engine.game.unit : powerUnit;
    import engine.scene.effects : Triangles;
    import engine.scene.frame : Camera;
    import std.algorithm : count;
    foreach (line; [LinkSimulation(0, 0, 0, 0), LinkSimulation(50, 0, 0, 100)])
    {
        auto pair = new Pair(line.delayMs > 0, ClassId(4), ClassId(3), 10, "free", null, 2, false, float.nan, -5, line: line);
        auto fx = pair.windows[0].visuals;
        auto client = &pair.connections[0].client;
        const me = client.world.area.you;
        (cast(World) pair.matches.stateOf(client.welcome.session)).unit(UnitId(me)).powers[Power.strain].parts = 100 * powerUnit;
        size_t broken(Vec3 feet)
        {
            Triangles all;
            drawEffects(all, fx, Camera(feet - Vec3(0, 8, -3)));
            return all.all.count!(v => length(v.position - feet - Vec3(0, 0, 0.04f)) < 0.0001f);
        }
        pair.key(0, Key.tab);
        pair.run(20);
        pair.key(0, Key.digit8);
        void show()                     // where the bodies are drawn comes with the picture
        {
            Frame frame;
            pair.windows[0].show(frame, null, 16 / 9.0f);
        }
        pair.run(4);
        show();
        const start = fx.points[me - 1].feet;
        assert(broken(start) >= 18);
        pair.key(0, Key.digit7);
        foreach (step; 0 .. 100)
        {
            pair.run(1);
            show();
            const context = text(line.delayMs, " ", step);
            assert(broken(start) >= 18, context);
            assert(step < 2 || broken(fx.points[me - 1].feet) < 18, text(context, " ", broken(fx.points[me - 1].feet)));
        }
        assert(length(fx.points[me - 1].feet - start) > 14.9f);
    }
}
