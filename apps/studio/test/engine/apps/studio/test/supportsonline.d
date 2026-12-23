/// The two who help, through the server, with and without delay: a friend is pulled, and all windows learn of wards and rescues.
module engine.apps.studio.test.supportsonline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs : ClassId, Defense, Power, School, Schools, SpellId, Stat;
import engine.game.events : Outcome;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : HitFlag;
import std.algorithm : any, filter;
import std.array : array;
import std.conv : text;

private enum healer = ClassId(11), support = ClassId(12), melee = ClassId(3);

unittest
{
    foreach (delay; [false, true])
    foreach (class_; [support, healer])
    {
        auto pair = new Pair(delay, class_, melee, 15, "free", others: [melee, melee], battleSeed: 3);
        const wait = delay ? 30 : 4;
        pair.run(wait);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const mine = UnitId(pair.connections[0].client.world.area.you), him = UnitId(pair.connections[1].client.world.area.you);
        UnitId pal;
        foreach (ref unit; server.units)
            if (unit.id != mine && unit.side == server.unit(mine).side)
                pal = unit.id;
        void tap(Key key)
        {
            pair.key(0, key);
            pair.key(0, key, false);
        }
        bool sees(size_t who, UnitId whom, SpellId spell) => pair.connections[who].view.world.unit(whom).auras.any!(a => a.spell == spell);
        tap(Key.f2);
        if (class_ == support)
        {
            // Pull: the friend arrives, and every window and the server put them at the same place.
            server.unit(pal).body_.position = server.unit(mine).body_.position + Vec3(-10, 0, 0);
            pair.run(30 + wait);       // until the window shows it, too
            const from = server.unit(pal).body_.position;
            assert(length(from - server.unit(mine).body_.position) > 5, text(delay, from));
            tap(Key.digit3);
            pair.run(60 + 3 * wait);
            const there = server.unit(pal).body_.position;
            assert(length(there - server.unit(mine).body_.position) < 3, text(delay, from, there));
            foreach (ref one; pair.connections)
                assert(length(one.view.world.unit(pal).body_.position - there) < 0.1f, text(delay, there, one.view.world.unit(pal).body_.position));
            // What the Shield has kept is worth as much in the window as on the server: 1,000 for each stack.
            trigger(server, server.unit(mine), SpellId(164), pal);
            Hit blow = {source: him, target: pal, schools: Schools(School.shadow), defense: Defense.magic, outcome: Outcome.hit, amount: 12_000};
            apply(server, blow);
            pair.run(2 * wait);
            const kept = pair.connections[0].view.world.unit(mine).auras.filter!(a => a.spell == SpellId(360)).array;
            assert(kept.length == 1 && kept[0].stacks == 12 && kept[0].effects[0].amount == 12_000, text(delay, kept));
            // The dome is on the ground in both windows.
            gain(server, server.unit(mine), Power.pressure, 100);
            pair.run(wait);
            tap(Key.digit8);
            pair.run(2 * wait);
            foreach (ref one; pair.connections)
                assert(one.view.world.zones.length == 1, text(delay, one.view.world.zones.length));
        }
        else
        {
            tap(Key.digit3);
            pair.run(2 * wait);
            assert(sees(0, pal, SpellId(159)) && sees(1, pal, SpellId(159)), text(delay));
            gain(server, server.unit(mine), Power.spite, 100);
            pair.run(100);
            tap(Key.digit8);
            pair.run(2 * wait);
            assert(sees(0, pal, SpellId(162)) && sees(1, pal, SpellId(162)), text(delay));
            // The blow that would kill: everybody sees 40% of all health, and nobody sees a death.
            foreach (_; 0 .. 30)
                if (server.unit(pal).auras.any!(a => a.spell == SpellId(162)))
                {
                    server.unit(pal).health = 1;
                    trigger(server, server.unit(him), SpellId(153), pal);
                }
            pair.run(2 * wait);
            const most = server.unit(pal).stat(Stat.maxHealth), left = server.unit(pal).health;
            assert(left >= most * 0.39f, text(delay, left));
            foreach (ref one; pair.connections)
                assert(one.view.world.unit(pal).alive && !one.view.world.unit(pal).auras.any!(a => a.spell == SpellId(162)), text(delay));
            assert(pair.windows[0].screen.friends[0].health == left, text(pair.windows[0].screen.friends[0].health, " ", left));
        }
    }
}
