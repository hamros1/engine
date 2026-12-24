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

// 372 wide, 16 from the right edge, and 56 + 3 * (24 + 46) + 24 + 3 * 46 + 10 = 438 high around the middle. Two columns of 172 from 14.
package float[2] choice(int row, int column)
{
    return [1600 - (388 - 14 - 172 * column - 86) * unit, 450 + (-219 + 56 + 70 * row + 24 + 23) * unit];
}
// 170 by 26, 150 over the bottom.
private enum float[2] reminder = [800 + 426 * unit, 900 - 223 * unit];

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
        assert(rows.length == 4 && rows[3].isVow && rows[3].inMatch && rows[3].options.length == 5 && rows[0].options.length == 2 && rows[2].options.length == 2 && !rows[0].opensIn && rows[1].opensIn > 8);
        assert(t.fight.display.spotAt(reminder[0], reminder[1]).kind == Spot.Kind.talent);
        t.click(reminder);
        assert(t.fight.display.talents.isOpen);
        t.click(choice(0, 0));
        t.click(choice(1, 1));
        t.run(delay ? 40 : 6);
        assert(server.unit(me).talents == [TalentId(8)] && server.unit(me).planned == [TalentId(10)]);
        assert(rows[0].decided && rows[0].options[0].chosen && !rows[1].decided && rows[1].options[1].planned);
        const theirs = t.pair.connections[1].view.world;
        const caster = theirs.units[theirs.unit(UnitId(1)).class_ == ClassId(4) ? 0 : 1];
        assert(caster.talents == [TalentId(8)] && !caster.planned.length && caster.auras.any!(a => a.spell == SpellId(86)));
        // Too late for the first row, and in time for the second.
        t.click(choice(0, 1));
        t.click(choice(1, 0));
        t.run(delay ? 40 : 6);
        assert(server.unit(me).talents == [TalentId(8)] && server.unit(me).planned == [TalentId(9)]);
        while (server.now.number < 600 + (delay ? 40 : 6))
            t.pair.run(1);
        t.run(1);
        assert(server.unit(me).talents == [TalentId(8), TalentId(9)] && rows[1].decided);
        // Nothing is open and undecided now. Escape closes the window.
        t.tap(Key.escape);
        assert(!t.fight.display.talents.isOpen && t.fight.display.spotAt(reminder[0], reminder[1]).kind != Spot.Kind.talent);
        t.tap(Key.n);
        assert(t.fight.display.talents.isOpen);
    }
}

unittest // Two talents come into force in one step, so one message tells of both. Each client reports each of them once.
{
    import engine.game.events : TalentGained;
    import engine.game.talents : choose;
    import engine.game.world : World;
    import std.sumtype : match;

    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        while (server.now.number <= 1200)
            t.pair.run(1);
        choose(server, server.unit(other), TalentId(24));       // Open Vein, in the first row
        choose(server, server.unit(other), TalentId(5));        // Twin Lunge, in the one that opens after 20 s
        TalentId[][2] heard;
        foreach (_; 0 .. delay ? 40 : 6)
        {
            t.pair.run(1);
            foreach (i, link; t.pair.connections)
                foreach (ref event; link.view.world.events)
                    event.match!((const TalentGained it) {
                        assert(link.view.names[it.unit.value - 1] == "Second");
                        heard[i] ~= it.talent;
                    }, (const _) {});
        }
        assert(server.unit(other).talents == [TalentId(24), TalentId(5)]);
        assert(heard[0] == server.unit(other).talents && heard[1] == heard[0]);
    }
}

unittest // The open window takes no key: one walks, chooses a target and casts behind it.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.tap(Key.n);
        const x = t.fight.feet(me).x;
        t.pair.key(0, Key.w);
        t.run(20);
        t.pair.key(0, Key.w, false);
        assert(t.fight.feet(me).x > x + 2);             // 20 steps at 7 yards a second are 2.33
        t.run(delay ? 30 : 6);
        t.tap(Key.tab);
        assert(t.fight.screen.hasTarget && t.fight.screen.target.hostile);
        const health = t.fight.screen.target.health, growths = t.growths;
        t.tap(Key.digit1);                              // Shard, at once
        t.run(90);
        assert(t.growths < growths && t.fight.screen.target.health < health);
        t.tap(Key.digit3);                              // Beam, which winds up
        t.run(delay ? 20 : 3);
        assert(t.fight.screen.player.cast_.active);
        assert(t.fight.display.talents.isOpen);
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
    assert(server.unit(me).talents == [TalentId(8)]);
}
