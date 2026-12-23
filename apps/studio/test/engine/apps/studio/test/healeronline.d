/// Two against two through the server: whom the keys choose, and what a heal looks like to the healer and to an enemy.
module engine.apps.studio.test.healeronline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.defs : ClassId, Stat;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : HitFlag;
import std.algorithm : any;
import std.conv : text;
import std.range : chunks;

private enum healer = ClassId(6), melee = ClassId(3);

unittest
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, healer, melee, 15, "free", others: [melee, melee]);
        pair.run(delay ? 20 : 2);
        auto own = pair.connections[0], window = pair.windows[0];
        auto server = cast(World) pair.matches.stateOf(own.client.welcome.session);
        const mine = UnitId(own.client.world.area.you);
        UnitId pal;
        foreach (ref unit; server.units)
            if (unit.id != mine && unit.side == server.unit(mine).side)
                pal = unit.id;
        assert(server.units.length == 4 && pal);
        // The frames: the friend, and both enemies. The other window sees it the other way round.
        assert(window.screen.friends.length == 1 && window.screen.enemies.length == 2, text(window.screen.friends.length, window.screen.enemies.length));
        assert(window.screen.friends[0].name == "Other" && !window.screen.friends[0].hostile && window.screen.enemies[0].hostile);
        void tap(Key key)
        {
            pair.key(0, key);
            pair.key(0, key, false);
        }
        int[] healed(size_t who)
        {
            int[] all;
            foreach (_; 0 .. 130)
            {
                pair.run(1);
                foreach (ref hit; pair.connections[who].client.world.hits)
                    if (hit.flags.has(HitFlag.heal))
                        all ~= [hit.target, hit.amount, hit.overkill];
            }
            return all;
        }
        // Nobody chosen: it goes to the healer.
        server.unit(mine).health -= 2000;
        tap(Key.digit2);
        auto seen = healed(0);
        assert(seen.length >= 3 && seen[0] == mine.value && seen[1] == 2000 && seen[2] >= 1300, text(seen));
        // An enemy chosen: still the healer. The friend by F2: the friend, and the enemy's window is told as well.
        tap(Key.tab);
        assert(window.screen.target.hostile);
        server.unit(pal).health -= 2000;
        tap(Key.f2);
        assert(window.screen.target.there && !window.screen.target.hostile && window.screen.target.name == "Other");
        tap(Key.digit2);
        seen = healed(1);
        assert(seen.chunks(3).any!(h => h[0] == pal.value && h[1] == 2000), text(seen));         // the first Graft ticks on meanwhile
        assert(server.unit(pal).health == cast(int) server.unit(pal).stat(Stat.maxHealth));
        assert(window.screen.friends[0].health == window.screen.friends[0].maxHealth);
        // Thread needs somebody else. With an enemy chosen it finds the only friend there is.
        tap(Key.tab);
        tap(Key.digit3);
        pair.run(30);
        assert(server.unit(pal).auras.any!(a => a.spell.value == 109));
        tap(Key.f1);
        assert(window.screen.target.name == "First");
    }
}
