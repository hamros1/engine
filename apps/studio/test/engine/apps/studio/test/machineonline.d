/// The rush as its owner and the other player see it. The brake is part of the movement, so nobody waits for the server.
module engine.apps.studio.test.machineonline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.defs : ClassId, Power, Stat;
import engine.game.unit : UnitId;
import std.algorithm : any;
import std.conv : text;
import std.math : abs;

private enum machine = ClassId(5), melee = ClassId(3);
private enum me = UnitId(1), other = UnitId(2);

unittest
{
    foreach (delay; [false, true])
    foreach (brakes; [false, true])
    {
        auto pair = new Pair(delay, machine, melee, 15, "free");
        const context = text(delay, " ", brakes);
        pair.run(delay ? 20 : 2);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        auto owner = pair.connections[0];
        float x() => pair.windows[0].feet(owner.view.own).x;
        const from = server.unit(me).body_.position.x;
        pair.key(0, Key.tab);
        pair.key(0, Key.digit2);
        pair.key(0, Key.digit2, false);
        float last = x;
        int moving;
        foreach (i; 0 .. 90)
        {
            if (brakes && last > from + 6)
                pair.key(0, Key.s);
            pair.run(1);
            if (moving && brakes && last > from + 6)
                pair.key(0, Key.s, false);
            const now = x;
            assert(now >= last - 0.2f, text(context, " slides back from ", last, " to ", now));
            moving += now > last;
            last = now;
        }
        const end = server.unit(me).body_.position.x;
        assert(brakes ? end > from + 5 && end < from + 10 : abs(end - from - 21) < 0.01f, text(context, " ", end - from));
        foreach (link; pair.connections)
            assert(length(link.view.world.unit(link.view.local(cast(ushort) me.value)).body_.position - server.unit(me).body_.position) < 0.04f, context);
        assert(!owner.client.world.own.movementUncertain);
        assert((server.unit(other).health < server.unit(other).stat(Stat.maxHealth)) == !brakes, context);
        // Both see 25 heat on the body, although this class has no second power. 20 and 15 for the brake, less a twelfth a step.
        foreach (window; pair.windows)
            assert(window.visuals.states.items.any!(s => s.row.minStacks == 25) == brakes, context);
        assert(abs(owner.view.world.unit(owner.view.own).powers[Power.heat].whole - server.unit(me).powers[Power.heat].whole) <= 1);
    }
}
