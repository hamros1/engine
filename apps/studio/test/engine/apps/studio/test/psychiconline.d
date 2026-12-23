/// The wave throws its owner, too, and the grip shows its bar. Both players see the same, with and without delay.
module engine.apps.studio.test.psychiconline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : UnitId;
import std.algorithm : any;
import std.conv : text;

private enum mind = ClassId(10), melee = ClassId(3);

unittest
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, mind, melee, 8, "free", battleSeed: 3);
        const wait = delay ? 25 : 3;
        pair.run(wait);
        void tap(size_t who, Key key)
        {
            pair.key(who, key);
            pair.key(who, key, false);
        }
        auto own = pair.windows[0], other = pair.windows[1];
        const me = pair.connections[0].view.own, him = UnitId(3 - me.value);
        tap(0, Key.tab);
        tap(0, Key.digit3);
        pair.run(20);
        assert(own.screen.player.cast_.active && own.screen.player.cast_.name == "Grip", text(delay));
        pair.run(40);
        assert(pair.connections[1].view.world.unit(him).auras.any!(a => a.spell == SpellId(151)), text(delay));

        // Step off the middle, so that the wave takes its owner along.
        pair.run(200);
        tap(0, Key.digit5);
        pair.key(0, Key.s);
        pair.run(20);
        pair.key(0, Key.s, false);
        pair.run(110 + 2 * wait);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const there = server.unit(me).body_.position, here = pair.connections[0].view.world.unit(me).body_.position;
        assert(length(there - here) < 0.1f, text(delay, there, here));
        assert(length(there - server.unit(him).body_.position) > 20, text(delay, there, server.unit(him).body_.position));
    }
}

unittest // Hammering Swap's key changes places, however fast, also over 100 ms with loss, and also when it begins in the global cooldown of a Debris.
// One press after a pause of 0.3 s is a feint.
{
    foreach (delay; [false, true])
        foreach (busy; [false, true])
        foreach (every; [4, 6, 8, 10, 12, 14, 18])
        {
            if (busy && every == 18)
                continue;
            auto pair = new Pair(delay, mind, melee, 8, "free", battleSeed: 3);
            const wait = delay ? 25 : 3;
            pair.run(wait);
            void tap(Key key)
            {
                pair.key(0, key);
                pair.key(0, key, false);
            }
            const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
            const me = pair.connections[0].view.own;
            const before = server.unit(me).body_.position;
            tap(Key.tab);
            pair.run(wait);
            if (busy)
            {
                tap(Key.digit1);
                pair.run(20);
            }
            const feints = every == 18;
            foreach (_; 0 .. feints ? 2 : (busy ? 110 : 28) / every)
            {
                tap(Key.digit0);
                pair.run(every);
            }
            pair.run(40 + 2 * wait);
            assert((length(server.unit(me).body_.position - before) > 5) == !feints, text(delay, " ", busy, " ", every, " ", server.unit(me).body_.position, before));
        }
}
