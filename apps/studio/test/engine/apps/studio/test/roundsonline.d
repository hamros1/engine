/// Rounds as two players see them, from the bytes that the gate sent: the count, the cards, the next round, and coming back in the middle of it.
module engine.apps.studio.test.roundsonline;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.talentsonline : choice;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Vec3;
import engine.game.defs : ClassId, TalentId;
import engine.game.rounds : isBreak;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : MatchPhase;
import std.algorithm : all, canFind, map;
import std.array : array;
import std.conv : text;

private enum me = UnitId(1), other = UnitId(2);

private World serverOf(Table t)
{
    return cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
}

/// Runs until the server's step has this number, and then as long as the news need on this line.
private void runTo(Table t, long step, bool delay)
{
    const server = serverOf(t);
    while (server.now.number < step)
        t.pair.run(1);
    t.run(delay ? 20 : 2);
}

unittest // Two rounds and the match. The cards are those of the server, the enemy sees the one that was taken only when the round begins, and the target stays.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay, countdown: true, rounds: true);
        auto mine = t.pair.connections[0], theirs = t.pair.connections[1];
        auto server = serverOf(t);
        string[] said;
        auto banner = &t.fight.display.banner;
        void listen(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                t.run(1);
                if (banner.shown.length && (!said.length || said[$ - 1] != banner.shown))
                    said ~= banner.shown;
            }
        }
        auto row() => t.fight.screen.talents[3];
        while (server.now.number < 60)
            listen(1);
        assert(server.rounds.begins.number == 480 && !mine.playing && mine.isStarting && mine.client.world.match.round == 1);
        const cards = server.unit(me).offered;
        assert(cards.length == 3 && mine.client.world.offers[4] == cards.map!(id => uint(id.value)).array && theirs.client.world.offers[4] == mine.client.world.offers[4]);
        assert(row.options.length == 3 && row.options.all!(one => cards.canFind(TalentId(one.talent))) && !row.closed && !row.decided);
        t.tap(Key.tab);
        assert(t.fight.screen.hasTarget);
        t.tap(Key.n);
        t.click(choice(3, 0));
        t.click(choice(3, 1));                          // another one instead
        listen(delay ? 40 : 6);
        const taken = TalentId(row.options[1].talent);
        assert(row.options[1].planned && server.unit(me).planned == [taken]);
        assert(theirs.view.world.units.all!(unit => !unit.talents.length && !unit.planned.length));
        const start = mine.client.world.own.shown;
        t.pair.key(0, Key.w);
        while (!mine.playing)
            listen(1);
        assert(length(mine.client.world.own.shown - start) < 0.2 && server.now.number >= 480);
        listen(30);
        t.pair.key(0, Key.w, false);
        listen(delay ? 30 : 4);
        assert(said[$ - 1] == "FIGHT!" && said[$ - 2] == "1" && said[$ - 3] == "2" && said.canFind("6"), text(said));
        assert(length(mine.client.world.own.shown - start) > 1);
        assert(server.unit(me).talents == [taken] && row.options.length == 1 && row.options[0].chosen && row.decided);
        const seen = theirs.view.world.units[theirs.view.world.unit(UnitId(1)).class_ == ClassId(4) ? 0 : 1];
        assert(seen.talents == [taken]);

        // the second round
        said = null;
        bool died;
        server.unit(other).health = 1;
        server.unit(other).alive = false;
        server.unit(other).health = 0;
        foreach (_; 0 .. delay ? 40 : 6)
        {
            t.pair.run(1);
            died |= !mine.view.world.unit(other).alive;
        }
        assert(died && server.rounds.won == [1] && server.rounds.number == 2);
        listen(1);
        assert(mine.isStarting && mine.client.world.match.round == 2 && mine.client.world.match.won == [1] && t.fight.screen.hasTarget && t.fight.screen.target.hostile);
        assert(length(mine.client.world.own.shown - server.unit(me).start.position) < 0.01 && mine.view.world.unit(other).alive);
        assert(row.options.length == 4 && !row.decided && !row.closed);         // what I have, and three beside it
        while (!mine.playing)
            listen(1);
        t.pair.key(0, Key.w);
        listen(delay ? 40 : 30);
        t.pair.key(0, Key.w, false);
        assert(said[0] == "8" && said[$ - 1] == "FIGHT!", text(said));
        assert(length(mine.client.world.own.shown - server.unit(me).start.position) > 1);
        t.run(delay ? 30 : 4);
        assert(length(mine.client.world.own.shown - server.unit(me).body_.position) < 0.05);
        server.unit(other).alive = false;
        server.unit(other).health = 0;
        t.run(delay ? 40 : 6);
        assert(mine.client.world.match.phase == MatchPhase.over && mine.client.world.match.winner == 0 && mine.client.world.match.won == [2]);
    }
}

unittest // Whoever comes back in a break sees the cards and the time that is left, and can take one. In the round itself there is nothing to take.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay, countdown: true, rounds: true);
        const server = serverOf(t);
        auto row() => t.fight.screen.talents[3];
        runTo(t, 120, delay);
        t.reconnect();
        const world = &t.pair.connections[0].client.world;
        assert(isBreak(server) && world.match.phase == MatchPhase.waiting && row.options.length == 3 && !row.closed);
        assert(world.match.startsInMs > 4000 && world.match.startsInMs < 6000, text(world.match));
        t.tap(Key.n);
        t.click(choice(3, 1));
        runTo(t, 482, delay);
        assert(server.unit(me).talents == [TalentId(row.options[0].talent)] && row.options.length == 1);
        t.reconnect();
        assert(row.options.length == 1 && row.options[0].chosen);

        auto idle = new Table(delay, countdown: true, rounds: true);
        runTo(idle, 482, delay);
        idle.reconnect();
        assert(idle.fight.screen.talents.length == 3 && !idle.pair.connections[0].client.world.offers[4].length);     // the row of vows is not even there
    }
}

unittest // Without rounds the whole row is on offer until somebody fights. A client that begins anew afterwards is told that it is closed.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay, deals: true);
        t.run(delay ? 20 : 2);
        auto row() => t.fight.screen.talents[3];
        assert(row.options.length == 4 && !row.closed && t.pair.connections[0].client.world.offers[4].length == 4);
        t.tap(Key.tab);
        t.tap(Key.digit1);
        t.run(delay ? 60 : 30);
        assert(row.closed && !t.pair.connections[0].client.world.offers[4].length);
        t.reconnect();
        assert(row.closed && !row.decided);
    }
}

unittest // The messages themselves. 479 steps are 7,983 ms, and 240 are 4 s. The rows' own countdown of 3 s does not come on top.
{
    import engine.assets.content : Content;
    import std.math : PI;
    import engine.game.defs : Tables;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.game.rules : Rules;
    import engine.game.unit : Body;
    import engine.protocol : decode, Opcode;
    import engine.server.area : Area, AreaKindDef, Seat;
    import wire = engine.protocol.messages;

    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    const AreaKindDef kind = {sight: 100, sightEnds: 110, sendEvery: 1, ends: true, startMs: 3000};
    auto area = new Area(kind, rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 7, 8,
        [Seat("Erna", ClassId(3), 80, 0, Body(Vec3(-3, -3, 0), 0)), Seat("Bo", ClassId(4), 80, 1, Body(Vec3(0, -3, 0), PI))], 5);
    wire.Offer[] offers;
    wire.MatchState stands;
    void read(UnitId who)
    {
        offers = null;
        foreach (message; area.take(who))
            if (message.op == Opcode.offer)
                offers ~= decode!(wire.Offer)(message.body_);
            else if (message.op == Opcode.matchState)
                stands = decode!(wire.MatchState)(message.body_);
    }
    foreach (who; [me, other])
        area.enter(who);
    area.advance();
    read(other);
    const theirs = offers[$ - 1];
    read(me);
    assert(offers[$ - 1] == theirs && theirs.tick == 1 && theirs.row == 4 && theirs.closesInMs == 7983 && theirs.talents.length == 3, text(theirs));
    assert(stands.phase == MatchPhase.waiting && stands.round == 1 && stands.begins == 480 && !stands.won.length);
    foreach (_; 1 .. 240)
    {
        area.advance();
        read(me);
        assert(!offers.length);         // once is enough
    }
    area.leave(me);
    area.enter(me);
    read(me);
    assert(offers.length == 1 && offers[0].tick == 240 && offers[0].closesInMs == 4000 && offers[0].talents == theirs.talents && stands.startsInMs == 4000);
    foreach (_; 240 .. 481)
    {
        area.advance();
        read(me);
    }
    assert(offers.length == 1 && offers[0].tick == 481 && !offers[0].talents.length && !offers[0].closesInMs && stands.phase == MatchPhase.running);
}
