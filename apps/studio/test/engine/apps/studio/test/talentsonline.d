/// The window for talents, through the same clicks and messages as two players.
module engine.apps.studio.test.talentsonline;

import engine.apps.studio.test.clicks : Table, unit;
import engine.client.hud : Spot;
import engine.core.input : Key;
import engine.game.defs : ClassId, SpellId, Stat, TalentId;
import engine.game.unit : UnitId;
import std.algorithm : any;
import std.math : abs;

private enum me = UnitId(1), other = UnitId(2);

// 372 wide, 16 from the right edge, and 56 + 3 * (24 + 46) + 24 + 2 * 46 + 10 = 392 high around the middle. Two columns of 172 from 14.
private float[2] choice(int row, int column)
{
    return [1600 - (388 - 14 - 172 * column - 86) * unit, 450 + (-196 + 56 + 70 * row + 24 + 23) * unit];
}
// 170 by 26, 150 over the bottom.
private enum float[2] reminder = [800, 900 - 163 * unit];

unittest // The reminder opens the window. A click decides an open row and plans a closed one. The other player learns only what is in force.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        auto rows() => t.fight.screen.talents;
        import engine.uimodel.views : StatView;
        assert(t.fight.screen.stats == [StatView("body", 5), StatView("force", 6), StatView("speed", 4), StatView("control", 6), StatView("spirit", 4)]);
        assert(rows.length == 4 && rows[3].mayStayEmpty && !rows[3].closed && rows[3].options.length == 4 && rows[0].options.length == 2 && rows[2].options.length == 1 && !rows[0].opensIn && rows[1].opensIn > 18);
        assert(t.fight.display.spotAt(reminder[0], reminder[1]).kind == Spot.Kind.talent);
        t.click(reminder);
        assert(t.fight.display.talents.isOpen);
        t.click(choice(0, 0));
        t.click(choice(1, 1));
        t.run(delay ? 40 : 6);
        assert(server.unit(me).talents == [TalentId(7)] && server.unit(me).planned == [TalentId(10)]);
        assert(rows[0].decided && rows[0].options[0].chosen && !rows[1].decided && rows[1].options[1].planned);
        const theirs = t.pair.connections[1].view.world;
        const caster = theirs.units[theirs.unit(UnitId(1)).class_ == ClassId(4) ? 0 : 1];
        assert(caster.talents == [TalentId(7)] && !caster.planned.length && caster.auras.any!(a => a.spell == SpellId(85)));
        // Too late for the first row, and in time for the second.
        t.click(choice(0, 1));
        t.click(choice(1, 0));
        t.run(delay ? 40 : 6);
        assert(server.unit(me).talents == [TalentId(7)] && server.unit(me).planned == [TalentId(9)]);
        while (server.now.number < 1200 + (delay ? 40 : 6))
            t.pair.run(1);
        t.run(1);
        assert(server.unit(me).talents == [TalentId(7), TalentId(9)] && rows[1].decided);
        // Nothing is open and undecided now. Escape closes the window.
        t.tap(Key.escape);
        assert(!t.fight.display.talents.isOpen && t.fight.display.spotAt(reminder[0], reminder[1]).kind != Spot.Kind.talent);
        t.tap(Key.n);
        assert(t.fight.display.talents.isOpen);
    }
}

unittest // A Beam that starts while walking: the press goes through at once, for the owner and on the server.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        t.tap(Key.n);
        t.click(choice(0, 0));
        t.tap(Key.n);
        t.tap(Key.tab);
        t.run(delay ? 40 : 6);
        t.pair.key(0, Key.q);
        t.run(10);
        t.tap(Key.digit3);
        const from = server.unit(me).body_.position.y;
        t.run(delay ? 30 : 10);
        assert(server.unit(me).cast_.spell == SpellId(59) && abs(server.unit(me).body_.position.y - from) > 0.5f);
        assert(t.fight.screen.player.cast_.active && t.fight.screen.player.cast_.standFrom == 1);
        t.pair.key(0, Key.q, false);
        int steps;
        while (server.unit(me).isCasting && ++steps < 200)
            t.run(1);
        t.run(20);
        assert(server.unit(other).health < server.unit(other).stat(Stat.maxHealth));
    }
}

unittest // A talent chosen while the match counts down waits for its beginning, whatever is pressed or clicked after it.
{
    auto t = new Table(false, countdown: true);
    t.run(40);
    const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
    t.click(reminder);
    t.click(choice(0, 0));
    t.pair.key(0, Key.w);
    t.pair.key(0, Key.w, false);
    assert(!t.pair.connections[0].playing && !server.unit(me).talents.length);
    while (!t.pair.connections[0].playing)
        t.run(1);
    t.run(20);
    assert(server.unit(me).talents == [TalentId(7)]);
}
