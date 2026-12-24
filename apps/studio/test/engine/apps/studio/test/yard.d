/// Two windows in a place where nobody can win, and their way to a match and back, from the bytes that the gate sent.
module engine.apps.studio.test.yard;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.game.unit : Medium;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Vec3;
import engine.game.collision : CollisionMap;
import engine.client.sounds : Cue, SoundEvent;
import engine.game.defs : ClassId, ModeId;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.protocol.messages : UnitKind;
import engine.scene.frame : Camera;
import engine.server.arearows : AreaPlan, AreaTables;
import engine.server.people : PeopleTables;
import std.algorithm : map;
import std.conv : text;
import std.array : array;

/// Whether there is a place besides the match, and whether anybody lives there.
enum Yard : ubyte { none, empty, lived }

/// Its first two starts are the gate and the bridge. The people are those of the set, if they are wanted.
package CollisionMap addYard(ref AreaPlan[] plans, const Content content, AreaTables rows, bool lived)
{
    const places = content.at(content.namesIn("maps")[$ - 1]).load!MapTables;
    auto map = buildCollision(places);
    auto lives = lived ? content.load!PeopleTables : PeopleTables.init;
    auto two = plans[0];                                    // for friends
    two.area = rows.areas[2];
    plans ~= AreaPlan(rows.areas[1], rows.kinds[1], map, rows.areas[1].starts.map!(name => standingAt(places, name)).array,
        lives.on(rows.areas[1].map, places));
    plans ~= two;
    return map;
}

/// The button lies in the middle at the top: 252 by 44 units 18 below the edge, and 900 pixels are 768 units.
private void click(Pair pair, size_t player)
{
    const looks = Content.named("../..").load!LookTables;
    pair.windows[player].display.resize(1600, 900, testFonts(looks));
    pair.windows[player].over(Camera.init.projection(16 / 9.0f));
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: 800, y: (18 + 22) * 900 / 768.0f};
        pair.windows[player].handle(event);
    }
}

/// Both ask for a match.
package void seekBoth(Pair pair)
{
    click(pair, 0);
    click(pair, 1);
}

unittest // They arrive at the gate and by the bridge, look for a match with the button, and are on another map a moment later
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, yard: Yard.empty);
        auto one = pair.connections[0], other = pair.connections[1];
        pair.run(40);
        const home = one.client.world.area.matchId;
        assert(one.client.world.area.map == 3 && other.client.world.area.matchId == home && pair.matches.count == 0);
        assert(one.view.world.units.length == 2 && one.view.world.mode == ModeId.init);
        assert(length(one.client.world.own.shown - Vec3(-42, 0, 0)) < 0.1 && length(other.client.world.own.shown - Vec3(-20, 1.5, 0)) < 0.1);
        assert(pair.windows[0].screen.seek.there && !pair.windows[0].screen.seek.on);

        // both walk there as anywhere else, and each sees the other do it
        pair.key(0, Key.w);
        pair.run(30);
        pair.key(0, Key.w, false);
        pair.run(40);
        assert(one.client.world.own.shown.x > -39 && other.view.world.units[0].body_.position.x > -39);

        click(pair, 0);
        pair.run(20);                           // the server says so
        assert(pair.windows[0].screen.seek.on);
        pair.run(60);
        assert(pair.matches.count == 0);
        // the first one's picture takes half a second to load
        one.loads = true;
        click(pair, 1);
        pair.run(60);
        assert(pair.matches.count == 1 && one.arriving == 1 && !one.playing && other.playing);
        pair.key(0, Key.w);
        pair.run(30);
        assert(one.client.world.own.shown == one.client.world.own.state.body_.position);
        const before = one.client.world.own.shown;
        one.arrived();
        pair.run(40);
        assert(one.playing && one.client.world.area.map == 1 && one.view.world.mode && !pair.windows[0].screen.seek.there);
        assert(one.view.world.units.length == 2 && other.view.world.units.length == 2 && length(one.client.world.own.shown - before) < 0.1);
        one.loads = false;

        // Frostbolts until the first one is dead. 10 s later both are in the village again, and may look for the next match
        bool looksBack;
        foreach (_; 0 .. 400)
        {
            looksBack |= pair.windows[0].display.recap.isOpen;
            if (pair.matches.count == 0)
                break;
            if (other.client.world.area.map == 1 && other.playing)
            {
                pair.key(1, Key.tab);
                pair.key(1, Key.digit1);
            }
            pair.run(60);
        }
        pair.run(60);
        assert(looksBack && !pair.windows[0].display.recap.isOpen);         // what killed them belongs to the arena
        assert(one.client.world.area.matchId == home && other.client.world.area.matchId == home);
        assert(one.view.world.units.length == 2 && pair.windows[0].screen.seek.there && !pair.windows[0].screen.seek.on);
        assert(one.view.world.mode == ModeId.init && one.playing);
    }
}

unittest // A match counts down: 3, 2, 1 across the screen, nobody moves until the word to fight, and then everybody does. Also over a slow line.
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 32, "free", countdown: true);        // 40 steps have gone by
        uint counts, fights;
        const heard = Content.named("../..", "free").load!LookTables.eventSounds;
        pair.windows[0].listen = (const Cue[] cues) {
            foreach (ref cue; cues)
                foreach (ref row; heard)
                {
                    counts += row.event == SoundEvent.count && row.sound == cue.sound;
                    fights += row.event == SoundEvent.fight && row.sound == cue.sound;
                }
        };
        auto one = pair.connections[0];
        auto banner = &pair.windows[0].display.banner;
        const server = pair.matches.stateOf(one.client.welcome.session);
        pair.key(0, Key.w);
        string[] said;
        void run(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                pair.run(1);
                if (banner.shown.length && (!said.length || said[$ - 1] != banner.shown))
                    said ~= banner.shown;
            }
        }
        run(60);
        assert(one.view.world.units.length == 2 && one.client.world.match.startsInMs == 3000 && !one.playing);
        const start = one.client.world.own.shown;
        run(60);
        pair.key(0, Key.space);                             // forgotten
        pair.key(0, Key.space, false);
        InputEvent escape = {kind: InputEvent.Kind.keyDown, key: Key.escape};
        assert(pair.windows[0].handle(escape));             // nobody leaves by that
        assert(!one.playing && length(one.client.world.own.shown - start) < 0.01 && !pair.windows[0].screen.seek.there);
        while (!one.playing)
            run(1);
        foreach (_; 0 .. 60)
        {
            run(1);
            assert(one.client.world.own.state.body_.medium == Medium.ground);
            // the picture of the others is a tenth of a second old, and a slow line's as much again
            const late = (server.now - one.view.world.now).count;
            assert(late >= 0 && late <= (slow ? 20 : 8), text(slow, late));
        }
        assert(said[$ - 1] == "FIGHT!" && said[$ - 2] == "1" && said[$ - 3] == "2", text(said));
        assert(fights == 1 && counts >= 2 && counts <= 3, text(counts, fights));     // the first number came during those 40 steps
        assert(length(one.client.world.own.shown - start) > 5);
        assert(length(server.unit(one.view.own).body_.position - one.client.world.own.shown) < 3);
    }
}

unittest // The first round is over before somebody has loaded the place. They still have to load it, and nothing is answered for them.
{
    import engine.game.rounds : isBroughtBack;
    import engine.game.unit : UnitId;
    import engine.game.world : World;

    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 32, "free", yard: Yard.empty, countdown: true, rounds: true);
        auto one = pair.connections[0], other = pair.connections[1];
        pair.run(40);
        one.loads = true;
        click(pair, 0);
        click(pair, 1);
        pair.run(60);
        const place = one.arriving;
        assert(pair.matches.count == 1 && place && !one.goesOn);
        while (!other.playing)                              // 10 s for whoever loads, and the 8 s of the break
            pair.run(1);
        auto server = cast(World) pair.matches.stateOf(one.client.welcome.session);
        assert(server.now.number >= 480 && one.arriving == place);
        server.unit(UnitId(2)).health = 0;
        server.unit(UnitId(2)).alive = false;
        pair.run(slow ? 40 : 6);
        while (!isBroughtBack(server))
            pair.run(1);
        pair.run(slow ? 40 : 6);
        assert(server.rounds.number == 2 && one.client.world.match.round == 2 && one.arriving == place && !one.goesOn && !one.isStarting);
        one.arrived();
        pair.run(slow ? 40 : 6);
        assert(!one.arriving && one.isStarting && one.view.world.units.length == 2);
        while (!one.playing)
            pair.run(1);
        const start = one.client.world.own.shown;
        pair.key(0, Key.w);
        pair.run(60);
        assert(length(one.client.world.own.shown - start) > 5);
    }
}
