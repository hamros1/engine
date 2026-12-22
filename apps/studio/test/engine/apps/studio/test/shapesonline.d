/// The living weapon's shapes with 100 ms each way, on the real rows: what the player sees and what the server does.
module engine.apps.studio.test.shapesonline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.defs;
import engine.game.powers : gain;
import engine.game.unit;
import engine.game.world : World;
import engine.protocol : decode, Opcode;
import wire = engine.protocol.messages;
import engine.server.gate : FromGate;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

private Pair ready(float apart, out World server)
{
    auto pair = new Pair(true, melee, caster, apart, "free");
    server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
    press(pair, Key.tab);
    pair.run(15);
    return pair;
}

unittest // After a change the three buttons light, and the great one is Reap at once. While the change is unanswered it is only asked for
{
    World server;
    auto pair = ready(3, server);
    auto slots = () => pair.windows[0].screen.slots;
    const before = slots()[2].picture;
    assert(!slots()[2].glows);
    press(pair, Key.digit0);
    pair.run(1);
    press(pair, Key.digit3);
    uint[] asked;
    pair.run(40, (const FromGate[] events) {
        foreach (ref event; events)
            if (event.op == Opcode.castSpell)
                asked ~= decode!(wire.CastSpell)(event.body_).spell;
    });
    assert(asked.length == 2, text(asked));
    assert(server.unit(one).powers[Power.growths].whole == 0 && server.unit(two).health < 300_000 - 25_000, text(server.unit(two).health));
    assert(slots()[2].picture != before && !slots()[2].glows && !pair.connections[0].unconfirmed);
}

unittest // Lit for as long as the surprise lasts
{
    World server;
    auto pair = ready(3, server);
    press(pair, Key.digit0);
    pair.run(30);
    foreach (i; 0 .. 3)
        assert(pair.windows[0].screen.slots[i].glows, text(i));
    pair.run(240);
    foreach (i; 0 .. 3)
        assert(!pair.windows[0].screen.slots[i].glows, text(i));
}

unittest // Haul's 12 seconds are not Rend's: the button is ready again in the next shape
{
    World server;
    auto pair = ready(9, server);
    press(pair, Key.digit0);
    pair.run(30);
    press(pair, Key.digit2);
    pair.run(90);
    assert(pair.windows[0].screen.slots[1].cooldownLeft > 9);
    pair.run(480);
    press(pair, Key.digit0);
    pair.run(30);
    press(pair, Key.digit0);
    pair.run(30);
    assert(pair.windows[0].screen.slots[1].cooldownLeft == 0, text(pair.windows[0].screen.slots[1].cooldownLeft));
}

unittest // A second press lets Bore go, and the cast bar is marked where that begins
{
    World server;
    auto pair = ready(3, server);
    press(pair, Key.digit0);
    pair.run(2);
    press(pair, Key.digit0);
    pair.run(260);
    press(pair, Key.digit3);
    pair.run(70);
    const bar = pair.windows[0].screen.player.cast_;
    assert(bar.active && abs(bar.standFrom - 1590 / 3090f) < 0.001, text(bar.standFrom));
    press(pair, Key.digit3);
    uint steps;
    while (server.unit(one).isCasting && ++steps < 200)
        pair.run(1);
    assert(steps < 60, text(steps));
    pair.run(20);
    assert(!pair.windows[0].screen.player.cast_.active && server.unit(two).health < 300_000);
}

unittest // Out of the bones behind the other, and looking at its back: the next input does not turn it round again
{
    World server;
    auto pair = ready(8, server);
    press(pair, Key.digit4);
    pair.run(75);
    press(pair, Key.digit4);
    pair.run(60);
    const a = server.unit(one).body_, b = server.unit(two).body_;
    assert(abs(a.position.x - b.position.x) < 2.1f && abs(a.position.x - b.position.x) > 1.5f, text(a.position, b.position));
    assert(abs(abs(a.facing - b.facing) % (2 * PI)) < 0.02, text(a.facing, " ", b.facing));
}
