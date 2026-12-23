/// The held wire, the smoke and the jammed ability as both players see them, with and without delay.
module engine.apps.studio.test.hackeronline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.cast_ : whyNot;
import engine.game.defs : ClassId, SpellId;
import engine.game.events : CastFailure;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.game.zones : layDown;
import std.algorithm : any;
import std.conv : text;

private enum hacker = ClassId(7), melee = ClassId(3);

unittest
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, hacker, melee, 10, "free", battleSeed: 3);
        const wait = delay ? 25 : 3;
        pair.run(wait);
        void tap(size_t who, Key key)
        {
            pair.key(who, key);
            pair.key(who, key, false);
        }
        auto own = pair.windows[0], other = pair.windows[1];
        tap(0, Key.tab);
        tap(1, Key.tab);
        tap(1, Key.digit1);                 // too far for Slash, and nothing happens
        tap(0, Key.digit1);
        pair.run(60);
        // The bar empties: after a second of three about two are left, for the one who holds and for the one who is held.
        const held = own.screen.player.cast_, seen = other.screen.target.cast_;
        assert(held.active && held.name == "Wire" && held.done > 1.5f && held.done < 2.3f && held.total == 3, text(delay, held));
        assert(seen.active && seen.name == "Wire" && seen.done > 1.5f && seen.done < 2.6f, text(delay, seen));
        pair.run(40);                       // the global cooldown
        tap(0, Key.digit2);                 // another ability
        pair.run(2 * wait);
        assert(!own.screen.player.cast_.active && !other.screen.target.cast_.active, text(delay));

        // Dash is the last that the enemy used, and Glitch jams it.
        pair.key(1, Key.s);
        tap(1, Key.f);
        pair.run(5);
        pair.key(1, Key.s, false);
        pair.run(60);
        tap(0, Key.digit5);
        pair.run(2 * wait);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        assert(server.unit(UnitId(2)).lastUsed.value, text(delay));
        const jammed = server.unit(UnitId(2)).lastUsed;
        assert(pair.connections[1].view.world.unit(pair.connections[1].view.own).cooldowns.any!(c => c.spell == jammed), text(delay, jammed));

        // The smoke: both know at once that nobody reaches in or out.
        auto world = cast(World) server;
        layDown(world, world.unit(UnitId(1)), SpellId(121), UnitId(1), world.unit(UnitId(1)).powers);    // a talent
        pair.run(2 * wait);
        foreach (link; pair.connections)
        {
            const w = link.view.world;
            assert(w.zones.length == 1);
            foreach (ref unit; w.units)
                if (unit.id != link.view.own)
                    assert(whyNot(w, w.unit(link.view.own), link.view.world.unit(link.view.own).class_ == hacker ? SpellId(117) : SpellId(54), unit.id, false) != CastFailure.none);
        }
        // The answer to a press through smoke is the same on both sides, so nothing is taken back.
        assert(!own.screen.slots[1].cooldownLeft);
    }
}
