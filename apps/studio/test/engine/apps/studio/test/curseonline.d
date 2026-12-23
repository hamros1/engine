/// Marks, the seal and the domain as both players see them, with and without delay.
module engine.apps.studio.test.curseonline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.defs : ClassId, SpellId, TalentId, ZoneDefId;
import engine.game.marks : marksOn;
import engine.game.unit : UnitId;
import std.algorithm : any;
import std.conv : text;

private enum hexer = ClassId(9), melee = ClassId(3);

unittest
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, hexer, melee, 10, "free", battleSeed: 3);
        const wait = delay ? 25 : 3;
        pair.run(wait);
        void tap(size_t who, Key key)
        {
            pair.key(who, key);
            pair.key(who, key, false);
        }
        int seen(size_t link, UnitId whose, UnitId on)
        {
            const w = pair.connections[link].view.world;
            return marksOn(w, whose, w.unit(on));
        }
        auto own = pair.windows[0], other = pair.windows[1];
        const me = pair.connections[0].view.own, him = other.screen.player.unit;
        tap(0, Key.tab);
        tap(0, Key.digit2);                 // no mark yet: refused at once, and nobody is told
        pair.run(2);
        assert(!own.screen.slots[1].cooldownLeft, text(delay));
        foreach (i; 0 .. 3)
        {
            tap(0, Key.digit1);
            pair.run(95);
        }
        pair.run(2 * wait);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const there = marksOn(server, me, server.unit(UnitId(3 - me.value)));
        assert(there >= 2 && there <= 3, text(delay, there));
        assert(seen(0, me, UnitId(3 - me.value)) == there && own.screen.target.auras.any!(a => a.stacks == there), text(delay));
        assert(other.screen.player.auras.any!(a => a.stacks == there && a.harmful), text(delay));

        // Command: after a second they who stand are told not to act, and the marks stay. The same key half a second later sets them off, and Malice comes, 15 for each and 6% more.
        tap(0, Key.digit2);
        pair.run(66 + 2 * wait);
        assert(seen(0, me, UnitId(3 - me.value)) == there, text(delay));
        foreach (window; pair.windows)
            assert(window.display.banner.shown == "Don't Act", text(delay, window.display.banner.shown));
        pair.run(34);
        tap(0, Key.digit2);
        pair.run(4 + 2 * wait);
        assert(seen(0, me, UnitId(3 - me.value)) == 0 && !other.screen.player.auras.any!(a => a.stacks == there), text(delay));
        assert(own.screen.player.power == cast(int)(15.9 * there) && own.screen.player.maxPower == 100, text(delay, own.screen.player.power));

        // The seal lies on the ground for both, and goes after two seconds.
        pair.run(95);
        tap(0, Key.digit4);
        pair.run(2 * wait);
        foreach (link; pair.connections)
            assert(link.view.world.zones.length == 1, text(delay));
        pair.run(130);
        foreach (link; pair.connections)
            assert(!link.view.world.zones.length, text(delay));
        assert(other.screen.player.auras.length, text(delay));
        cast(void) him;
    }
}

unittest // Black Spark over 100 ms each way: two presses 38 steps apart come as they were pressed, and hit the moment from the 30th to the 54th. Before a second Cut could.
{
    import engine.game.talents : choose;
    import engine.game.world : World;
    foreach (later; [38, 50, 14])
    {
        auto pair = new Pair(true, ClassId(8), ClassId(3), 3, "free");
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const me = pair.connections[0].view.own, him = UnitId(3 - me.value);
        choose(server, server.unit(me), TalentId(37));
        pair.key(0, Key.tab);
        pair.key(0, Key.tab, false);
        pair.run(30);
        foreach (wait; [later, 58 - later])
        {
            pair.key(0, Key.digit1);
            pair.key(0, Key.digit1, false);
            pair.run(wait);
        }
        assert(marksOn(server, me, server.unit(him)) == (later == 14 ? 1 : 2), text(later, " ", marksOn(server, me, server.unit(him))));
    }
}
