/// Rounds as two players see them, from the bytes that the gate sent: the count, the cards, the next round, and coming back in the middle of it.
module engine.apps.studio.test.roundsonline;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.talentsonline : choice;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Vec3;
import engine.game.defs : ClassId, TalentId;
import engine.game.rounds : isBreak, isBroughtBack;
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
        assert(server.rounds.begins.number == 900 && !mine.playing && mine.isStarting && mine.client.world.match.round == 1);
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
        assert(length(mine.client.world.own.shown - start) < 0.2 && server.now.number >= 900);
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
        while (!isBroughtBack(server))
            listen(1);
        assert(!said.length || said == ["FIGHT!"], text(said));     // nobody counts in the pause
        said = null;
        listen(delay ? 30 : 4);
        assert(mine.isStarting && mine.client.world.match.round == 2 && mine.client.world.match.won == [1] && t.fight.screen.hasTarget && t.fight.screen.target.hostile);
        assert(length(mine.client.world.own.shown - server.unit(me).start.position) < 0.01 && mine.view.world.unit(other).alive);
        assert(row.options.length == 4 && !row.decided && !row.closed);         // what I have, and three beside it
        while (!mine.playing)
            listen(1);
        t.pair.key(0, Key.w);
        listen(delay ? 40 : 30);
        t.pair.key(0, Key.w, false);
        assert(said[0] == "15" && said[$ - 1] == "FIGHT!", text(said));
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
        assert(world.match.startsInMs > 11_000 && world.match.startsInMs < 13_000, text(world.match));
        t.tap(Key.n);
        t.click(choice(3, 1));
        runTo(t, 902, delay);
        assert(server.unit(me).talents == [TalentId(row.options[0].talent)] && row.options.length == 1);
        t.reconnect();
        assert(row.options.length == 1 && row.options[0].chosen);

        auto idle = new Table(delay, countdown: true, rounds: true);
        runTo(idle, 902, delay);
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

unittest // The messages themselves. 899 steps are 14,983 ms, and 660 are 11 s. The rows' own countdown of 3 s does not come on top.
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
    assert(offers[$ - 1] == theirs && theirs.tick == 1 && theirs.row == 4 && theirs.talents.length == 3, text(theirs));
    assert(stands.phase == MatchPhase.waiting && stands.round == 1 && stands.begins == 900 && stands.startsInMs == 14983 && !stands.won.length);
    foreach (_; 1 .. 240)
    {
        area.advance();
        read(me);
        assert(!offers.length);         // once is enough
    }
    area.leave(me);
    area.enter(me);
    read(me);
    assert(offers.length == 1 && offers[0].tick == 240 && offers[0].talents == theirs.talents && stands.startsInMs == 11_000);
    foreach (_; 240 .. 901)
    {
        area.advance();
        read(me);
    }
    assert(offers.length == 1 && offers[0].tick == 901 && !offers[0].talents.length && stands.phase == MatchPhase.running);
}

private enum float unit = 1.0546875f;           // as in clicks.d

/// The middle of a card: 202 by 160 units and 9 apart, 144 over the lower edge.
private float[2] card(int number)
{
    return [800 + (number - 1) * 211 * unit, 900 - (144 + 80) * unit];
}

unittest // The cards over the bar: X, C and Z by their keys, a click, and any key that the player gave them. Nobody sees what somebody took before the round begins.
{
    import engine.client.input.bindings : Chord, Doing;
    import std.algorithm : countUntil;

    foreach (delay; [false, true])
    {
        auto t = new Table(delay, countdown: true, rounds: true);
        const server = serverOf(t), wait = delay ? 20 : 3;
        runTo(t, 60, delay);
        const cards = server.unit(me).offered;
        auto offer() => t.fight.screen.offer;
        assert(offer.cards.map!(one => TalentId(one.talent)).array == cards && offer.cards.all!(one => one.title.length && one.text.length && !one.taken));
        assert(offer.total == 15 && offer.left > 12 && offer.left <= 14);
        void taken(size_t number)
        {
            t.run(wait);
            assert(server.unit(me).planned == [cards[number]]);
            foreach (i, one; offer.cards)
                assert(one.taken == (i == number));
        }
        t.tap(Key.x);
        taken(1);
        t.tap(Key.c);
        taken(2);
        t.click(card(0));
        taken(0);
        t.click(card(1));
        taken(1);
        t.tap(Key.z);
        taken(0);
        auto keys = t.fight.display.bindings;
        keys.bind(keys.commands.countUntil!(row => row.does == Doing.card && row.slot == 3), 0, Chord(Key.b));
        t.tap(Key.c);
        taken(0);
        t.tap(Key.b);
        taken(2);
        t.tap(Key.tab);
        t.pair.key(1, Key.tab);
        assert(!t.fight.screen.player.vows.length);
        while (!t.pair.connections[0].playing)
        {
            t.run(1);
            assert(!t.pair.windows[1].screen.target.vows.length || !isBreak(server));
        }
        t.run(delay ? 30 : 4);
        assert(!offer.cards.length && t.fight.screen.player.vows.length == 1 && t.pair.windows[1].screen.target.vows.length == 1);
        t.tap(Key.z);                           // there is nothing to take any more
        t.run(wait);
        assert(server.unit(me).talents == [cards[2]] && !server.unit(me).planned.length);
    }
}

unittest // From one round to the next, as in the app, which loads every place: never a dark picture, the score is told, and W that is held all the time runs again.
{
    import engine.scene.frame : Frame;

    foreach (delay; [false, true])
    {
        auto t = new Table(delay, countdown: true, rounds: true);
        auto mine = t.pair.connections[0];
        mine.loads = true;
        auto server = serverOf(t);
        while (!mine.playing)
            t.run(1);
        t.pair.key(0, Key.w);
        t.run(delay ? 60 : 30);
        assert(t.fight.screen.rounds.number == 1 && t.fight.screen.rounds.toWin == 2 && !t.fight.screen.rounds.theirs);
        server.unit(me).health = 0;
        server.unit(me).alive = false;
        bool next;
        while (server.now.number < server.rounds.begins.number || !next || t.fight.screen.offer.cards.length)
        {
            t.run(1);
            Frame frame;
            t.fight.show(frame, null, 16f / 9);
            assert(!frame.black);
            next |= mine.client.world.match.round == 2;
        }
        assert(t.fight.screen.rounds.number == 2 && t.fight.screen.rounds.theirs == 1 && !t.fight.screen.rounds.mine);
        const start = server.unit(me).start.position;
        t.run(delay ? 60 : 30);
        assert(length(mine.client.world.own.shown - start) > 2 && length(server.unit(me).body_.position - start) > 1);
        t.pair.key(0, Key.w, false);
        t.run(delay ? 60 : 10);
        const stands = mine.client.world.own.shown;
        t.run(20);
        assert(length(mine.client.world.own.shown - stands) < 0.01);
    }
}

/// As the server lets somebody go for good. Nothing in a match does it yet.
private void removed(Table t, UnitId who)
{
    __traits(getMember, __traits(getMember, t.pair.matches, "maker").running[0], "area").remove(who);
}

unittest // The match ends in the first step of a break: the time is up in the step after a round, or the winner of the first round leaves for good. Everybody hears how it came out.
{
    import engine.core.time : ticksPerSecond;
    import engine.game.defs : MatchModeDef;

    foreach (delay; [false, true])
        foreach (leaves; [false, true])
        {
            auto t = new Table(delay, countdown: true, rounds: true);
            auto mine = t.pair.connections[0], theirs = t.pair.connections[1];
            mine.loads = true;                          // as in the app
            auto server = serverOf(t);
            while (!mine.playing)
                t.run(1);
            t.run(delay ? 30 : 5);
            server.unit(me).health = 0;
            server.unit(me).alive = false;
            const last = server.now.number + 1;         // of the first round
            // The next step gives them the round, and in the one that brings everybody back, 121 later, the time is up
            if (!leaves)
                (cast(MatchModeDef[]) server.rules.tables.matchModes)[0].limitMs = cast(uint)((last + 121) * 1000 / ticksPerSecond);
            t.pair.run(1);
            assert(server.now.number == last && server.rounds.won == [0, 1] && !server.ended);
            if (leaves)
                removed(t, other);
            // Whoever is alone wins the second round when they are back, and the third a step later, which brings them back once more
            t.pair.run(leaves ? 122 : 121);
            assert(server.ended && server.now.number == last + (leaves ? 122 : 121) && isBroughtBack(server));
            assert(server.rounds.won == (leaves ? [2, 1] : [0, 1]));
            t.run(70);                                  // the word comes 0.8 s after the end
            assert(mine.ready && !mine.arriving && mine.client.world.match.phase == MatchPhase.over);
            assert(mine.client.world.match.winner == (leaves ? 0 : 1), text(mine.client.world.match));
            assert(t.fight.display.banner.shown == (leaves ? "VICTORY" : "DEFEAT"), t.fight.display.banner.shown);
            assert(mine.view.world.ended && mine.view.world.unit(mine.view.own).alive && mine.view.world.units.length == (leaves ? 1 : 2));
            assert(leaves || theirs.ready && t.pair.windows[1].display.banner.shown == "VICTORY");
        }
}

unittest // Whoever attacks when a round ends does not in the next one, not even if the death and the new round are read together. Coming back to the same round changes nothing.
{
    foreach (delay; [false, true])
        foreach (hitch; [false, true])
        {
            auto t = new Table(delay, 3, countdown: true, rounds: true, turned: true);
            auto mine = t.pair.connections[0];
            auto server = serverOf(t);
            const wait = delay ? 40 : 6;
            t.tap(Key.tab);
            while (!mine.playing)
                t.run(1);
            t.run(5);
            t.tap(Key.t);
            t.run(wait);
            bool attacks() => cast(bool) mine.view.world.unit(me).attacking;
            assert(attacks && server.unit(me).attacking == other);

            // told everything anew, in the middle of the round
            const heard = mine.client.world.area.tick;
            __traits(getMember, __traits(getMember, t.pair.matches, "maker").running[0], "area").enter(me);
            t.run(wait);
            assert(mine.client.world.area.tick > heard && attacks && server.unit(me).attacking == other);

            server.unit(other).health = 0;
            server.unit(other).alive = false;
            if (hitch)
                foreach (_; 0 .. 125)                   // the server goes on through the pause while the windows stand still
                {
                    t.pair.seconds = ++t.pair.steps / 60.0;
                    t.pair.matches.step(t.pair.gate, t.pair.gate.poll(t.pair.seconds, &t.pair.matches.tickOf), t.pair.seconds);
                    t.pair.gate.flush();
                }
            while (!isBroughtBack(server) && !hitch)
                t.run(1);
            t.run(wait);
            assert(server.rounds.number == 2 && mine.isStarting && t.fight.screen.hasTarget && !attacks && !server.unit(me).attacking);
            while (!mine.playing)
                t.run(1);
            t.run(20);
            assert(!attacks && !server.unit(me).attacking);
            t.tap(Key.t);
            t.run(wait);
            assert(attacks && server.unit(me).attacking == other);
        }
}
