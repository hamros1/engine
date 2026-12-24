/// A button that has become another on the server, while the client still shows the old one, on the real rows.
module engine.apps.studio.test.formsonline;

import engine.apps.studio.test.online : Pair;
import engine.client.bars : Bar, Bars;
import engine.client.macros : Macros;
import engine.client.predict.feedback : Feedback;
import engine.core.input : Key;
import engine.game.defs;
import engine.game.powers : gain;
import engine.game.unit : UnitId;
import engine.game.uses : stored;
import engine.game.world : World;
import engine.protocol : decode, Opcode;
import wire = engine.protocol.messages;
import engine.server.gate : FromGate;
import engine.uimodel.views : barPlaces, barRow, firstBar;
import std.algorithm : canFind, count;
import std.conv : text;

private enum machine = ClassId(5), melee = ClassId(3);
private enum one = UnitId(1);
private enum strike = SpellId(94), launcher = SpellId(99), barrage = SpellId(203), reel = SpellId(205), bunker = SpellId(213);

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

/// 100 ms each way, 60 Heat, and so many Strikes used.
private Pair hot(uint strikes, out World server)
{
    auto pair = new Pair(true, machine, melee, 3, "free");
    server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);     // to give the heat at once
    press(pair, Key.tab);
    pair.run(15);
    foreach (_; 0 .. strikes)
    {
        press(pair, Key.digit1);
        pair.run(58);
    }
    gain(server, server.unit(one), Power.heat, 60 - server.unit(one).powers[Power.heat].whole);
    pair.run(20);
    assert(pair.windows[0].screen.player.power >= 58, pair.windows[0].screen.player.powerLabel);
    return pair;
}

unittest // Three are used and one is back after 120 steps. One Strike is left, too few for a Barrage. Overdrive takes the heat, so three steps later it is a Strike again, and the server is asked
{
    World server;
    auto pair = hot(3, server);
    const row = server.rules.spell(strike);
    const left = stored(server.unit(one), row).count;
    assert(left == 1, text(left));
    press(pair, Key.digit8);
    pair.run(3);
    press(pair, Key.digit1);
    pair.run(25);
    assert(server.unit(one).powers[Power.heat].whole == 0 && stored(server.unit(one), row).count == 0, text(stored(server.unit(one), row).count));
}

unittest // Reel is shown at once, but it was Launcher: its bar runs, and the blow is taken back
{
    World server;
    auto pair = hot(0, server);
    press(pair, Key.digit8);
    pair.run(3);
    press(pair, Key.digit3);
    pair.run(1);
    assert(pair.connections[0].unconfirmed);
    pair.run(40);
    assert(!pair.connections[0].unconfirmed);
    assert(server.unit(one).cast_.spell == launcher);
    const own = pair.windows[0].screen.player;
    assert(own.cast_.active && own.cast_.name == "Launcher", own.cast_.name);
}

unittest // One Strike makes 14 Heat, so Vent cannot be Meltdown a moment later: nothing is asked, and the answer is there at once
{
    auto pair = new Pair(true, machine, melee, 3, "free");
    press(pair, Key.tab);
    pair.run(15);
    press(pair, Key.digit1);
    pair.run(3);
    press(pair, Key.digit5);
    uint[] asked;
    pair.run(30, (const FromGate[] events) {
        foreach (ref event; events)
            if (event.op == Opcode.castSpell)
                asked ~= decode!(wire.CastSpell)(event.body_).spell;
    });
    assert(asked == [strike.value], text(asked));
}

unittest // Taken back when it is refused, or accepted as another spell, and only once
{
    Feedback feedback;
    feedback.shown(1, reel);
    assert(!feedback.wasWrong(1, reel, true) && feedback.wasWrong(1, launcher, true) && !feedback.wasWrong(1, launcher, true));
    feedback.shown(2, barrage);
    assert(feedback.wasWrong(2, strike, false) && !feedback.wasWrong(3, strike, false));
}

unittest // A bar from before there was a second row gets what is new: in its own place, or in the first free one. A newer bar is left as it is
{
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.livingweapon : duel;
    import engine.apps.studio.tables : barOf;
    import engine.assets.content : Content;

    const start = barOf(Content.named("../..", "free").load!LookTables, machine);
    const rules = duel(machine, 5, melee).rules;
    string[] classes = ["a", "b", "c", "d", "machine"], names = ["rush", "strike", "launcher"];
    auto bars = new Bars(classes, names, [SpellId(95), strike, launcher]);
    bars.load("machine = rush, -, launcher, strike, -, -, -, -, -, -, -, -");
    const bar = bars.of(machine, 80, start, rules, new Macros);
    assert(bar[0].spell == SpellId(95) && bar[2].spell == launcher && bar[3].spell == strike);
    // Hamstring belongs on 4, where Strike lies now, so it goes to 2. The rest is where it always is.
    assert(start[3] == SpellId(100) && bar[1].spell == SpellId(100));
    foreach (i; 4 .. barPlaces)
        assert(bar[i].spell == start[i], text(i));

    // Every place of the first row is taken: what is new goes to the second.
    bars.load("machine = rush, strike, launcher, strike, strike, strike, strike, strike, strike, strike, strike, strike");
    const full = bars.of(machine, 80, start, rules, new Macros);
    assert(full[barRow .. $].canFind!(place => place.spell == bunker) && full[0 .. firstBar].count!(place => !place) < firstBar - barRow);
    assert(!full[firstBar .. $].canFind!(place => place));

    // A file from before there was a second bar has 24 places. It lacks nothing, and the second bar is empty.
    string strikes = "strike";
    foreach (_; 1 .. barRow)
        strikes ~= ", strike";
    bars.load("machine = " ~ strikes ~ ", " ~ strikes);
    const crowded = bars.of(machine, 80, start, rules, new Macros);
    assert(crowded[0 .. firstBar].count!(place => place.spell == strike) == firstBar && !crowded[firstBar .. $].canFind!(place => place));

    Bar mine;
    mine[1].spell = strike;
    bars.keep(machine, mine);
    assert(bars.of(machine, 80, start, rules, new Macros) == mine);
}
