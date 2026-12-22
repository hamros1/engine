/// The wave throws its owner, too, and the grip shows a bar that empties. Both players see the same, with and without delay.
module engine.apps.studio.test.psychiconline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : UnitId;
import std.algorithm : any;
import std.conv : text;
import std.math : abs;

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
        tap(0, Key.digit4);
        pair.run(60);
        assert(own.screen.player.cast_.active && own.screen.player.cast_.name == "Grip" && abs(own.screen.player.cast_.total - 4) < 0.25f, text(delay));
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
