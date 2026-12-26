/// Two windows in a place where nobody can win, and their way to a match and back, from the bytes that the gate sent.
module engine.apps.studio.test.yard;

import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.game.unit : Medium;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Mat4, Vec3;
import engine.game.collision : CollisionMap;
import engine.client.sounds : Cue, SoundEvent;
import engine.game.defs : ClassId, MapId, ModeId;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.mission : MissionPlan, MissionTables;
import engine.game.objects : ObjectsPlan;
import engine.game.minds : mindOf;
import engine.game.rules : Rules;
import engine.protocol.messages : SeekMatch, UnitKind;
import engine.scene.frame : Camera, Frame;
import engine.server.arearows : AreaEntry, AreaPlan, AreaTables, GatePlan;
import engine.server.computers : Opponent;
import engine.server.duelrows : DuelPlace, duelPlaceOf;
import engine.server.people : PeopleTables;
import std.algorithm : countUntil, map;
import std.conv : text;
import std.array : array;

/// Whether there is a place besides the match, whether there is also one to fight over, whether anybody lives there, and whether its gate leads to the missions.
/// Flags: the ring only takes who stands on its ground, and elsewhere one duels around a flag, as the rows say. Before it the ring takes everybody.
enum Yard : ubyte { none, empty, held, lived, gated, flags }

package MapTables placesOf(const Content content, AreaTables rows, MapId map)
{
    return content.at(content.namesIn("maps")[rows.maps.countUntil!(row => row.id == map)]).load!MapTables;
}

private Opponent opponentOf(const LookTables rows, ClassId class_, const Rules rules)
{
    return Opponent(class_, random => mindOf(rows, class_, rules, random));
}

/// Every place with a mission and the world of one's own, and the gates that lead there. The opponents are who can fight there.
package GatePlan[] addMissions(ref AreaPlan[] plans, ref CollisionMap[uint] maps, const Content content, AreaTables rows,
    const LookTables looks, const Rules rules, ref Opponent[] opponents)
{
    foreach (ref row; looks.practice)
        opponents ~= opponentOf(looks, row.class_, rules);
    foreach (ref row; rules.tables.creatures)
        opponents ~= Opponent(row.class_, opponentOf(looks, row.class_, rules).made, true);
    const missions = content.load!MissionTables;
    foreach (ref area; rows.areas)
    {
        const kind = rows.kinds[rows.kinds.countUntil!(kind => kind.id == area.kind)];
        if (area.mission || kind.entry == AreaEntry.door)
        {
            const places = placesOf(content, rows, area.map);
            maps[area.map.value] = buildCollision(places);
            plans ~= AreaPlan(area, kind, maps[area.map.value], area.starts.map!(name => standingAt(places, name)).array, null,
                area.mission ? new const MissionPlan(missions, area.mission, places) : null, content.load!PeopleTables.thingsOn(area.map, places));
        }
    }
    GatePlan[] gates;
    foreach (ref gate; rows.gates)
    {
        const places = placesOf(content, rows, gate.map);
        gates ~= GatePlan(gate, standingAt(places, gate.place), standingAt(places, gate.back));
    }
    return gates;
}

/// The place that sides fight over, as in the rows and for one against one.
private void addHeld(ref AreaPlan[] plans, ref CollisionMap[uint] maps, const Content content, AreaTables rows, const Rules rules)
{
    foreach (area; rows.areas)
        foreach (ref objective; rules.tables.matchObjectives)
            if (area.mode == objective.mode)
            {
                const places = placesOf(content, rows, area.map);
                maps[area.map.value] = buildCollision(places);
                foreach (perSide; [area.perSide, 1])
                {
                    area.perSide = perSide;
                    plans ~= AreaPlan(area, rows.kinds[rows.kinds.countUntil!(kind => kind.id == area.kind)], maps[area.map.value],
                        area.starts.map!(name => standingAt(places, name)).array, null, null, ObjectsPlan.init,
                        standingAt(places, objective.place).position);
                }
            }
}

/// Its first two starts are the gate and the bridge. The people are those of the set, if they are wanted.
package void addYard(ref AreaPlan[] plans, ref CollisionMap[uint] maps, const Content content, AreaTables rows, Yard yard, const Rules rules)
{
    const places = placesOf(content, rows, rows.areas[1].map);
    auto map = maps[rows.areas[1].map.value] = buildCollision(places);
    auto lives = yard >= Yard.lived ? content.load!PeopleTables : PeopleTables.init;
    auto two = plans[0];                                    // for friends
    two.area = rows.areas[2];
    plans ~= AreaPlan(rows.areas[1], rows.kinds[1], map, rows.areas[1].starts.map!(name => standingAt(places, name)).array,
        lives.on(rows.areas[1].map, places), null, lives.thingsOn(rows.areas[1].map, places));
    if (plans[0].area.perSide != two.area.perSide)
        plans ~= two;
    foreach (ref area; rows.areas)                          // and two against two for a rating
    {
        auto rated = AreaPlan(area, rows.kinds[rows.kinds.countUntil!(kind => kind.id == area.kind)], plans[0].map, plans[0].starts);
        if (!rated.kind.rated || area.perSide != 2)
            continue;
        rated.kind.startMs = plans[0].kind.startMs;
        plans ~= rated;
    }
    foreach (ref area; rows.areas)                          // the ring in it
    {
        const kind = rows.kinds[rows.kinds.countUntil!(kind => kind.id == area.kind)];
        const ground = yard == Yard.flags ? duelPlaceOf(rows.duelPlaces, area.id, name => standingAt(places, name)) : DuelPlace.init;
        if (kind.entry == AreaEntry.challenge && area.map == rows.areas[1].map)
            plans ~= AreaPlan(area, kind, map, area.starts.map!(name => standingAt(places, name)).array, null, null, ObjectsPlan.init, Vec3.init, ground);
        if (yard == Yard.flags && kind.entry == AreaEntry.flag)
            plans ~= AreaPlan(area, kind, null, null, null, null, ObjectsPlan.init, Vec3.init, ground);
    }
    if (yard == Yard.held)
        addHeld(plans, maps, content, rows, rules);
}

/// The button lies in the middle at the top: 252 by 44 units 18 below the edge.
private void click(Pair pair, size_t player)
{
    click(pair, player, 800, (18 + 22) * unit);
}

package void click(Pair pair, size_t player, float x, float y)
{
    const looks = Content.named("../..").load!LookTables;
    pair.windows[player].display.resize(1600, 900, testFonts(looks));
    pair.windows[player].over(Camera.init.projection(16 / 9.0f));
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: x, y: y};
        pair.windows[player].handle(event);
    }
}

/// Which: of the sizes in the window, from 0. It opens 90 units below the edge, and its rows of 36 begin 34 lower, under its title. The button for practice has its middle 44 to the
/// right of that of the window, and the one for a rating 190.
package void seek(Pair pair, size_t player, size_t which = 0, bool rated = false)
{
    click(pair, player);
    pair.run(2);
    click(pair, player, 800 + (rated ? 190 : 44) * unit, (90 + 34 + 18 + 36 * which) * unit);
}

/// Their match is ready, and they say yes. The strip is 88 high and 132 below the edge, its button 26 high, 18 above the lower edge and 64 to the left.
package void sayReady(Pair pair)
{
    foreach (i, window; pair.windows)
    {
        assert(window.screen.question.words == "Your match is ready.", window.screen.question.words);
        click(pair, i, 800 - 64 * unit, (132 + 88 - 18 - 13) * unit);
    }
}

/// Both ask for a match and are ready.
package void seekBoth(Pair pair)
{
    seek(pair, 0);
    seek(pair, 1);
    pair.run(60);
    sayReady(pair);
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

        seek(pair, 0);
        pair.run(20);                           // the server says so
        assert(pair.windows[0].screen.seek.on);
        pair.run(60);
        assert(pair.matches.count == 0);
        // the first one's picture takes half a second to load
        one.loads = true;
        seek(pair, 1);
        pair.run(60);
        assert(pair.matches.count == 0);        // both are asked first
        sayReady(pair);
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

unittest // Out of a match by the menu, after one question, and back into it. The button is there only where the server lets one go
{
    auto pair = new Pair(false, ClassId(3), ClassId(4), 32, "free", yard: Yard.held, rounds: true);
    auto one = pair.connections[0];
    auto window = pair.windows[0];
    const looks = Content.named("../..", "free").load!LookTables;
    window.display.resize(1600, 900, testFonts(looks));
    void run(int steps)
    {
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            Frame frame;
            window.show(frame, null, 16f / 9);
            window.over(Mat4.init);                         // a click goes to what the last picture showed
        }
    }
    void press(float x, float y)                            // in pixels
    {
        foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: MouseButton.left, x: x, y: y};
            window.handle(event);
        }
        run(40);
    }
    void openMenu()
    {
        pair.key(0, Key.escape);
        run(2);
    }
    // The menu has twelve rows with this button, so it is 52 + 12 * 34 = 460 high. The button is the eleventh, 42 + 10 * 34 = 382 below its upper edge, above Exit Game, and 26 high
    enum float inMenu = 450 + (382 + 13 - 460 / 2f) * unit;
    pair.run(40);
    const home = one.client.world.area.map;
    assert(!window.display.menu.mayLeaveMatch && !window.display.menu.mayRejoin);
    foreach (other; pair.connections)
        other.send(SeekMatch(true, 4, 1));
    pair.run(60);
    sayReady(pair);
    pair.run(9 * 60);
    const match = one.client.world.area.matchId, place = one.client.world.area.map;
    assert(place != home && one.playing && window.display.menu.mayLeaveMatch && !window.display.menu.mayGoHome, text(place));
    openMenu();
    press(800, inMenu);
    assert(one.client.world.area.matchId == match && window.screen.question.words == "Leave this match? A computer takes your place.", text(window.screen.question));
    pair.key(0, Key.n);
    pair.key(0, Key.n, false);
    run(2);
    // The left button of the question, which is 88 high and 132 below the top. The window with classes and talents, 840 wide and 16 from the
    // right edge, begins 661 from the left, and the question, 470 wide, makes room for it: 14 before that, which is 346.5 left of the middle
    press(800 - (64 + 346.5f) * unit, (132 + 88 - 18 - 13) * unit);
    assert(one.client.world.area.map == home && !window.screen.question.words.length && window.display.menu.mayRejoin && !window.display.menu.mayLeaveMatch);
    openMenu();                                             // which only closes that window
    openMenu();
    press(800, inMenu);
    assert(one.client.world.area.matchId == match && one.playing && window.display.menu.mayLeaveMatch && !window.display.menu.mayRejoin);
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
        seekBoth(pair);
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

/// Everybody gets the test pieces, or there is nothing to own.
package auto thingsIn(const Content content, bool owns)
{
    import engine.game.itemdefs : ItemTables;
    import engine.game.forging : ForgeTables;
    import engine.server.items.bags : ItemRules;
    import engine.server.items.forging : ForgeRules;
    import engine.server.test.pieces : withPieces;

    return new const ItemRules(owns ? withPieces(content.load!ItemTables) : ItemTables.init, owns ? new const ForgeRules(content.load!ForgeTables) : null);
}

/// And what deeds give, or nothing.
package auto honoursIn(const Content content, bool gives)
{
    import engine.server.honourrows : HonourRows;

    return gives ? content.load!HonourRows : HonourRows.init;
}
