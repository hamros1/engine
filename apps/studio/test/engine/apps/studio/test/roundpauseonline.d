/// The 2 s after a round as two players see them, and a vow that only its mark shows.
module engine.apps.studio.test.roundpauseonline;

import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.vows : bind, blood;
import engine.core.input : Key;
import engine.core.math : length;
import engine.core.time : ticksPerSecond;
import engine.game.defs : MatchModeDef, SpellId;
import engine.game.rounds : isBroughtBack, isPause;
import engine.game.unit : Medium, UnitId;
import engine.game.world : World;
import engine.protocol.messages : MatchPhase;
import std.algorithm : any, canFind;
import std.conv : text;

private enum me = UnitId(1), other = UnitId(2);

private World serverOf(Table t)
{
    return cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
}

private Table fighting(bool delay)
{
    auto t = new Table(delay, countdown: true, rounds: true);
    t.pair.connections[0].loads = true;                 // as in the app
    while (!t.pair.connections[0].playing)
        t.run(1);
    t.run(delay ? 30 : 5);
    return t;
}

private void kill(Table t, UnitId who)
{
    auto server = serverOf(t);
    server.unit(who).health = 0;
    server.unit(who).alive = false;
    t.pair.run(1);
    assert(isPause(server));
}

unittest // Whoever runs and leaps stops and lands, the other lies there, the round is on the board at once, and nobody counts. Then an 8 comes.
{
    foreach (delay; [false, true])
    {
        auto t = fighting(delay);
        auto mine = t.pair.connections[0];
        auto server = serverOf(t);
        t.pair.key(0, Key.w);
        t.run(20);
        t.pair.key(0, Key.space);
        t.pair.key(0, Key.space, false);
        t.run(delay ? 25 : 10);
        assert(server.unit(me).body_.medium == Medium.air);
        kill(t, other);
        t.run(delay ? 25 : 6);
        const heard = mine.client.world.area.tick;
        assert(mine.isStarting && t.fight.screen.rounds.mine == 1 && t.fight.screen.rounds.number == 2);
        while (isPause(server))
        {
            t.run(1);
            if (!isPause(server))
                break;
            assert(mine.ready && !mine.view.world.unit(other).alive);
            assert(!["1", "2", "3", "5", "6", "7", "8"].canFind(t.fight.display.banner.shown), t.fight.display.banner.shown);
            if (server.rounds.begins.number - server.now.number < 480 + 40)     // more than a second after the blow
            {
                assert(server.unit(me).body_.medium == Medium.ground && mine.client.world.own.state.body_.medium == Medium.ground);
                assert(length(mine.client.world.own.shown - server.unit(me).body_.position) < 0.05);
            }
        }
        t.run(delay ? 25 : 4);
        assert(mine.client.world.area.tick > heard && mine.view.world.unit(other).alive);
        assert(t.fight.display.banner.shown == "8");
        while (!mine.playing)                           // W is held all the time
            t.run(1);
        t.run(delay ? 60 : 30);
        assert(length(server.unit(me).body_.position - server.unit(me).start.position) > 1);
    }
}

unittest // Coming back in the pause: the other lies there, the round is on the board, nobody counts, and then an 8 comes.
{
    foreach (delay; [false, true])
    {
        auto t = fighting(delay);
        auto server = serverOf(t);
        kill(t, other);
        t.run(20);
        t.reconnect();                                  // 41 steps
        auto mine = t.pair.connections[0];
        assert(isPause(server) && mine.isStarting && mine.client.world.match.won == [1] && mine.client.world.match.startsInMs == 0);
        assert(!mine.view.world.unit(other).alive && t.fight.screen.rounds.mine == 1 && !t.fight.display.banner.shown.length);
        while (!isBroughtBack(server))
            t.run(1);
        t.run(delay ? 25 : 4);
        assert(mine.isStarting && mine.view.world.unit(other).alive && t.fight.display.banner.shown == "8");
    }
}

unittest // The time runs out in the pause: whoever has the round has the match. And whoever is left alone in it has won 121 steps after the blow.
{
    foreach (delay; [false, true])
        foreach (leaves; [false, true])
        {
            auto t = fighting(delay);
            auto mine = t.pair.connections[0];
            auto server = serverOf(t);
            const blow = server.now.number + 1;
            kill(t, other);
            if (leaves)
                __traits(getMember, __traits(getMember, t.pair.matches, "maker").running[0], "area").remove(other);
            else
                (cast(MatchModeDef[]) server.rules.tables.matchModes)[0].limitMs = cast(uint)((blow + 60) * 1000 / ticksPerSecond);
            t.pair.run(leaves ? 120 : 59);
            assert(!server.ended && isPause(server));
            t.pair.run(1);
            assert(server.ended && server.rounds.won == [leaves ? 2 : 1], text(server.rounds));
            t.run(70);
            assert(mine.ready && mine.client.world.match.phase == MatchPhase.over && mine.client.world.match.winner == 0);
            assert(t.fight.display.banner.shown == "VICTORY");
            assert(leaves || t.pair.windows[1].display.banner.shown == "DEFEAT");
        }
}

unittest // A vow is in no list of auras, on nobody's screen, but the marks have it, and the pointer on a mark reads what it does. The other auras are all there.
{
    import engine.client.models : Models;
    import engine.core.math : Mat4;
    import engine.uimodel.views : FrameOf;

    foreach (delay; [false, true])
    {
        auto t = new Table(delay, countdown: true, rounds: true);
        auto server = serverOf(t);
        t.run(delay ? 20 : 3);
        bind(server, me, blood);
        t.tap(Key.tab);
        t.pair.key(1, Key.tab);
        while (!t.pair.connections[0].playing)
            t.run(1);
        t.run(delay ? 30 : 4);
        const vow = server.rules.talent(server.unit(me).talents[0]).spell;
        assert(server.unit(me).auras.any!(aura => aura.spell == vow));
        const own = t.fight.screen.player, seen = t.pair.windows[1].screen.target;
        foreach (view; [own, seen])
        {
            assert(view.vows.length == 1 && view.vows[0].spell == vow.value);
            assert(!view.auras.any!(aura => aura.picture == view.vows[0].picture));
        }
        auto models = __traits(getMember, t.fight, "play").presentation.models;
        assert(models.markTooltip(vow).title.length && models.markTooltip(vow).description.length);
        foreach (i; 0 .. own.auras.length + 1)
            assert((models.auraTooltip(FrameOf.player, i).title.length > 0) == (i < own.auras.length));

        // 22 by 22 units, 34 from the left end of the frame and 3 over its top, which is 94 over the edge. The frame is 284 wide, its middle 426 to the left
        auto hud = t.fight.display;
        size_t drawn(float x)
        {
            hud.pointerPosition = [x, 900 - (94 + 3 + 11) * unit];
            return t.fight.over(Mat4.init).quads.length;
        }
        const left = 800 + (-426 - 142 + 34) * unit;
        assert(drawn(left + 11 * unit) > drawn(left + 60 * unit));
    }
}
