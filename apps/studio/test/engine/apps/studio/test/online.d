/// Two Studio fights see only the bytes the gate sent them.
module engine.apps.studio.test.online;

import engine.apps.studio.fight : Fight;
import engine.client.online : Online;
import engine.apps.studio.screen : barsOf, hudOf, looksOf, macrosOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : barOf, LookTables, spellNamesIn, visualsOf;
import engine.client.view.fighter : Fighter, Side;
import engine.apps.studio.world : Place;
import engine.apps.studio.test.rows : oneFight;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.assets.animation : Bone, BoneMotion, BoneRole, Clip, Marker;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.speaker : Speaker;
import engine.client.view.motions : MotionSet;
import engine.client.view.stage : Stage;
import engine.client.view.states : State;
import engine.client.view.visuals : Visuals;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Vec3;
import engine.apps.studio.test.yard : addMissions, addYard, Yard;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.events : AuraApplied;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.minds : mindOf;
import engine.game.rules : Rules;
import engine.net : Connection, LinkSimulation, memoryPair, simulate;
import engine.protocol.messages : CastEnd, CastResult;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaPlan, AreaTables, GatePlan;
import engine.server.characters : Characters;
import engine.server.characters.memory : Memory;
import engine.server.computers : Opponent;
import engine.server.entrants : Entrants;
import engine.server.parties : PartyTables;
import engine.server.gate : Admission, FromGate, Gate, GateRules;
import engine.server.test.early : Early;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : filter;
import std.array : array;
import std.math : abs;
import std.sumtype : match;

private enum root = "../..";
private enum mage = ClassId(1), rogue = ClassId(2);

private Opponent opponentOf(const LookTables rows, ClassId class_, const Rules rules)
{
    return Opponent(class_, random => mindOf(rows, class_, rules, random));
}

/// What spells left on the bodies, without the growths and the Strain that always show.
package State[] ofSpells(Visuals visuals)
{
    return visuals.states.items.filter!(s => s.spell).array;
}

package final class Pair
{
    Gate gate;
    Whereabouts matches;
    Online[2] connections;
    Fight[2] windows;
    private Online[] standing;
    double seconds = 0;
    uint steps;
    private bool enters;            /// a new connection is held by the entrance until the world is there
    private bool straight;          /// to a match, without a yard
    private void delegate(size_t player) join;      /// a new connection and a new window with the same account

    this(bool delayed, ClassId first = rogue, ClassId second = mage, float apart = 32, string set = "", Side[] sides = null,
        ulong battleSeed = 2, bool reverse = false, float rightFacing = float.nan, float leftX = float.nan,
        bool helloAtZero = false, string ownBars = "", string ownMacros = "", ClassId[] others = null, Yard yard = Yard.none, bool countdown = false, bool rounds = false)
    in (others.length % 2 == 0)     // a friend of the first, a friend of the second, and so on. They log in and only stand there
    {
        // Match a recording with the handshake already at the gate at step zero.
        if (helloAtZero)
            seconds = -0.1;
        const content = Content.named(root, set);
        const looks = content.load!LookTables;
        const rules = new Rules(rounds ? content.load!Tables : oneFight(content.load!Tables));
        const places = content.at.load!MapTables;
        auto place = new Place;
        place.collision = buildCollision(places);
        auto left = standingAt(places, places.markers[0].name), right = standingAt(places, places.markers[1].name);
        import std.math : isNaN;
        if (!isNaN(leftX))
            left.position.x = leftX;
        left.position.y = -3;                                // clear of the pillar
        right.position = left.position + Vec3(apart, 0, 0);    // default one yard inside Frostbolt's reach
        auto areas = content.load!AreaTables;
        import std.algorithm : swap;
        if (!isNaN(rightFacing))
            right.facing = rightFacing;
        if (reverse)
            swap(left, right);
        // Without a place that never ends everybody goes straight to a match.
        auto plan = AreaPlan(areas.areas[0], areas.kinds[0], place.collision, [left, right]);
        plan.area.perSide = cast(uint)(1 + others.length / 2);
        plan.kind.startMs = countdown ? plan.kind.startMs : 0;
        AreaPlan[] plans = [plan];
        straight = !yard;
        CollisionMap[uint] maps = [plan.area.map.value: place.collision];
        if (yard)
            maps[areas.areas[1].map.value] = addYard(plans, content, areas, yard >= Yard.lived);
        GatePlan[] gates;
        Opponent[] opponents;
        if (yard == Yard.gated)
        {
            gates = addMissions(plans, maps, content, areas);
            foreach (ref row; looks.practice)
                opponents ~= opponentOf(looks, row.class_, rules);
        }
        const roster = [first, second] ~ others;             // accounts from 'A' on
        auto memory = new Memory;
        foreach (i; 0 .. roster.length)
            memory.add('A' + i, i == 0 ? "First" : i == 1 ? "Second" : "Other");
        auto characters = new Characters(memory, 80);
        gate = new Gate(GateRules.init, (const(ubyte)[] ticket) => Admission(true, ticket[0]));
        matches = new Whereabouts(new AreaMaker(rules, 1, plans, battleSeed - 1, opponents, gates), characters, Entrants(roster, null), content.load!PartyTables.partyRules[0]);

        // The bar and the frames beside it: 2 * 426 + 284 = 1136 units on the real rows, even in a tall half-window.
        assert(abs(hudOf(looks, content).fitBar(684) - 684.0 / 1136) < 0.00001);
        if (!sides.length && content.hasFiles)
        {
            import engine.apps.studio.scenery : assemble, SceneryTables;
            import engine.scene.frame : Fill;
            const scene = content.load!SceneryTables;
            auto meshes = new Meshes(content.files);
            foreach (ref body_; scene.bodies)
                if (body_.class_ == first || body_.class_ == second)
                {
                    auto fighter = assemble(meshes, looks.motions, body_, scene.heldItems, (path, mesh, colour) => Fill.init);
                    sides ~= Side(fighter, body_.class_, barOf(looks, body_.class_));
                }
        }
        else if (!sides.length)
        {
            Clip[] clips;
            foreach (ref def; looks.motions)
            {
                Clip clip = {number: def.clip, length: 1000, blend: 150, weight: 1, bones: new BoneMotion[2], markers: [Marker("hit", 400)]};
                clips ~= clip;
            }
            auto body_ = new Fighter;
            body_.bones = [Bone(-1, Vec3.init, BoneRole.root), Bone(0, Vec3.init, BoneRole.spine)];
            body_.motions = MotionSet(looks.motions, clips);
            body_.eyes = 1.9f;
            sides = [Side(body_, first, barOf(looks, first)), Side(body_, second, barOf(looks, second))];
        }
        join = (size_t i) {
            auto pair = memoryPair();
            gate.connected(pair.server);
            auto line = new Early(pair.client, roster[i]);
            Connection link = delayed ? simulate(line, LinkSimulation(100, 0, 2, 100), 31 + (reverse ? 1 - i : i), () => seconds) : line;
            connections[i] = new Online(link, [cast(ubyte)('A' + i)], rules, number => maps.get(number, place.collision));
            for (; enters && !connections[i].client.world.own; connections[i].attend())     // as on the way in, before there is a window
            {
                seconds = ++steps / 60.0;
                matches.step(gate, gate.poll(seconds, &matches.tickOf), seconds);
                gate.flush();
            }
            auto speaker = new Speaker(new Mixer, looks.sounds, looks.soundGroups, new SoundData[][](looks.sounds.length));
            auto fight = windows[i] = new Fight(place, rules, sides, spellNamesIn(content, looks), Vec3.init,
                () => new Stage(looks.weaponMotions, looks.spellMotions, looks.bodyStrains), looksOf(looks), hudOf(looks, content),
                looks.marks[0].picture, soundsOf(looks), speaker, connections[i], visualsOf(looks));
            auto bars = barsOf(looks, content);
            bars.load(ownBars);
            auto macros = macrosOf(looks, content);
            macros.load(ownMacros);
            if (ownMacros.length)       // their names are cut to fit, which needs letters
                fight.display.resize(1600, 900, testFonts(looks));
            fight.useBars(bars, macros);
        };
        foreach (i; 0 .. windows.length)
            join(i);
        if (helloAtZero)
        {
            seconds = 0;
            foreach (connection; connections)
                connection.flush();
        }
        foreach (i, class_; others)
        {
            auto pair = memoryPair();
            gate.connected(pair.server);
            standing ~= new Online(new Early(pair.client, class_), [cast(ubyte)('C' + i)], rules, _ => place.collision);
            standing[$ - 1].flush();
        }
        run(40);
    }

    /// The player loses the connection and starts the program again. Nothing that the old window knew is left.
    void reconnect(size_t player)
    {
        connections[player].close();
        join(player);
        run(40);
    }

    void run(uint count, scope void delegate(const FromGate[]) inspect = null)
    {
        foreach (_; 0 .. count)
        {
            seconds = ++steps / 60.0;
            auto batch = gate.poll(seconds, &matches.tickOf);
            if (inspect)
                inspect(batch);
            matches.step(gate, batch, seconds);
            // Who logs in is loaded a step later. While nothing runs that step takes no time, so that every number below counts from the login.
            if (straight && batch.length && !matches.count)
                matches.step(gate, null, seconds);
            gate.flush();
            foreach (fight; windows)
                fight.advance(1.0f / 60, [1600, 900]);
        }
    }

    void key(size_t player, Key key, bool down = true)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        assert(windows[player].handle(event));
    }
}

unittest // At 7 yd/s the first step is visible before a round trip. Measure both lines.
{
    checkRun(false, 60);
    // With seeds 31/32 the queue guesses twice, then holds one running input
    // for an extra step at its first one-second review (server.intent).
    checkRun(true, 61);
}

private void checkRun(bool delayed, int runningSteps)
{
    const distance = runningSteps * 7.0 / 60;
    auto pair = new Pair(delayed);
    auto player = pair.connections[0];
    const start = player.client.world.own.shown;
    pair.key(0, Key.w);
    pair.run(1);
    assert(abs(player.view.world.unit(player.view.own).body_.position.x - start.x - 7.0 / 60) < 0.00001);
    foreach (_; 1 .. 60)
    {
        const before = player.client.world.own.shown.x;
        pair.run(1);
        // Even while taking back a guessed input the display moves less than two running steps.
        assert(player.view.world.unit(player.view.own).body_.position == player.client.world.own.state.body_.position);
        const dx = pair.windows[0].feet(player.view.own).x - before;
        assert(dx > 0 && dx < 2 * 7.0 / 60);
    }
    pair.key(0, Key.w, false);
    assert(abs(player.client.world.own.state.body_.position.x - start.x - distance) < 0.001);
    pair.run(40);
    assert(abs(player.client.world.own.shown.x - start.x - distance) < 0.001);
    assert((player.retries + pair.connections[1].retries > 0) == delayed);
    const other = pair.connections[1].view;
    assert(abs(other.world.unit(other.local(player.client.world.area.you)).body_.position.x - start.x - distance) < 0.032);
}

unittest // The target vanishes during the round trip. Only the server knows that at the key press.
{
    auto pair = new Pair(true);
    auto fight = pair.windows[1];
    auto link = pair.connections[1];
    assert(fight.screen.player.name == "Second" && fight.screen.plates.length == 1);
    pair.key(1, Key.tab);
    assert(fight.screen.target.name == "First");
    pair.key(0, Key.tab);
    pair.key(0, Key.minus);
    pair.run(4);
    pair.key(1, Key.digit1);
    const press = fight.screen;
    assert(press.player.cast_.active && press.player.cast_.done == 0);
    // 784 haste gives 1 + 784 * 0.0304971 / 100 = 1.239097264.
    // 1500 / speed truncates to 1210, (3000 - 500 - 200) / speed to 1856.
    assert(abs(press.slots[0].cooldownLeft - 1.210) < 0.001);
    pair.run(3);
    // 50 ms into the baseline cast of 1856 ms. No answer is possible yet.
    assert(abs(fight.screen.player.cast_.done - 50.0 / 1856) < 0.0001);
    assert(pair.windows[0].screen.hasTarget && !pair.windows[0].screen.target.cast_.active);
    bool refused;
    foreach (_; 0 .. 40)
    {
        pair.run(1);
        foreach (answer; link.client.world.answers)
        {
            assert(answer.request == 1 && answer.result == CastResult.cannotSee);
            refused = true;
            const after = fight.screen;
            assert(!after.player.cast_.active && !after.hasTarget && !after.plates.length);
            assert(after.slots[0].cooldownLeft == 0 && after.player.power == press.player.power);
            assert(link.view.world.units.length == 1 && !link.client.world.hits.length);
        }
    }
    assert(refused && !fight.screen.player.cast_.active);
}

unittest // A second press before the first answer must leave the running cast alone.
{
    auto pair = new Pair(true);
    auto fight = pair.windows[1];
    pair.key(1, Key.tab);
    pair.key(1, Key.digit1);
    pair.run(2);
    const before = fight.screen;
    assert(abs(before.player.cast_.done - (2000.0 / 60) / 1856) < 0.0001);
    pair.key(1, Key.digit1);
    assert(fight.screen.player.cast_.done == before.player.cast_.done);
    assert(fight.screen.slots[0].cooldownLeft == before.slots[0].cooldownLeft);
    pair.key(1, Key.digit9);
    assert(fight.screen.player.cast_.name == "Frostbolt");
    assert(fight.screen.player.cast_.done == before.player.cast_.done);
    bool refused;
    foreach (_; 0 .. 30)
    {
        pair.run(1);
        foreach (answer; pair.connections[1].client.world.answers)
            if (answer.result == CastResult.casting)
                refused = true;
    }
    assert(refused);
    const seen = fight.screen;
    assert(seen.player.cast_.active && seen.player.cast_.name == "Frostbolt");
    assert(seen.player.cast_.done > 0.2 && seen.slots[0].cooldownLeft > 0);
    pair.key(0, Key.tab);
    assert(pair.windows[0].screen.target.cast_.name == "Frostbolt");
    pair.key(1, Key.escape);
    pair.run(30);
    assert(!fight.screen.player.cast_.active && !pair.windows[0].screen.target.cast_.active);
    assert(fight.screen.slots[0].cooldownLeft == 0);
}

unittest // A pause advances the local clock but must not flood the input queue on resuming.
{
    auto pair = new Pair(false);
    auto player = pair.connections[0];
    const before = player.client.nowMs;
    const input = player.client.world.own.state.lastInput;
    pair.windows[0].advance(1.0, [1600, 900]);
    assert(abs(player.client.nowMs - before - 1000) < 0.00001);
    assert(player.client.world.own.state.lastInput == input + 1);
}

unittest // A launch changes health on both screens, and the next cast uses the active haste aura.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    pair.key(1, Key.tab);
    const original = fight.screen.target.health;
    pair.key(1, Key.digit7);
    pair.run(3);
    assert(fight.screen.player.auras.length == 1);
    pair.key(1, Key.digit1);
    pair.run(1);
    // 2300 / (1.239097264 * 1.20) = 1546 ms, one step has passed.
    assert(abs(fight.screen.player.cast_.done - 1000.0 / 60 / 1546) < 0.0001);
    pair.run(200);
    assert(fight.screen.target.health < original && fight.screen.target.health == pair.windows[0].screen.player.health);
    assert(!fight.screen.player.cast_.active && fight.screen.slots[6].cooldownLeft > 0);
}

unittest // Press again in the last 400 ms. Only a launch can hand the bar to the queued cast.
{
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed);
        auto fight = pair.windows[1];
        auto client = &pair.connections[1].client;
        pair.key(1, Key.tab);
        pair.key(1, Key.digit1);
        pair.run(40);
        const you = client.world.area.you;
        const first = client.world.units[you].casting;
        // 1856 ms rounds up to 112 ticks. Enter the queue with at most 22 ticks left.
        assert(first.end.number == first.start.number + 112);
        while (client.world.latest.number + 22 < first.end.number && pair.steps < 200)
            pair.run(1);
        const before = fight.screen.player.cast_;
        assert(before.done > 0.75 && fight.screen.slots[0].cooldownLeft == 0);
        pair.key(1, Key.digit1);
        assert(fight.screen.player.cast_.done == before.done);
        assert(fight.screen.slots[0].cooldownLeft == 0);
        pair.run(2);
        pair.key(1, Key.digit9);
        bool launched;
        foreach (_; 0 .. 50)
        {
            assert(fight.screen.player.cast_.name == "Frostbolt");
            assert(fight.screen.player.cast_.done >= before.done);
            assert(client.world.casts.shown.requestNumber == 1);
            pair.run(1);
            foreach (event; client.world.ended)
                if (event.caster == you)
                {
                    assert(event.how == CastEnd.launched && event.tick == first.end.number);
                    launched = true;
                }
            if (launched)
                break;
        }
        assert(launched);
        assert(client.world.units[you].casting.start == first.end);
        assert(fight.screen.player.cast_.name == "Fireball");
        assert(client.world.casts.shown.requestNumber == 3);
        assert(fight.screen.player.cast_.done == 0);
        // The global sweep starts full too, with no time charged for waiting.
        const slot = fight.screen.slots[0];
        assert(slot.cooldownLeft > 0 && slot.cooldownTotal == slot.cooldownLeft);
        pair.run(3);
        assert(fight.screen.player.cast_.done > 0);
    }
}

private enum float oneStep = 1000.0f / 60;

unittest // The other one vanishes, and the mage becomes unit 1. The cast, the cooldowns and the auras go on as if nothing had happened.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    auto view = pair.connections[1].view;
    pair.key(1, Key.tab);
    pair.key(1, Key.digit7);                                // Icy Veins, 180 s, without the global cooldown
    pair.run(3);
    pair.key(1, Key.digit1);
    pair.run(20);
    pair.key(0, Key.minus);
    auto before = fight.motionOf(fight.self);
    const total = fight.screen.slots[6].cooldownTotal, number = fight.self;
    assert(before[0] > 250 && total > 170 && number.value == 2);
    foreach (_; 0 .. 10)
    {
        pair.run(1);
        const now = fight.motionOf(fight.self);
        assert(abs(now[0] - before[0] - oneStep) < 0.01 && abs(now[1] - before[1] - oneStep) < 0.01);
        before = now;
        foreach (ref event; view.world.events)
            event.match!((const AuraApplied _) { assert(false, "an old aura begins again"); }, (const _) {});
    }
    assert(view.world.units.length == 1 && fight.self.value == 1 && !fight.screen.hasTarget);
    assert(fight.screen.player.cast_.active && fight.screen.slots[6].cooldownTotal == total);
}

unittest // Running legs do not stumble either, when somebody vanishes and is found again.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    pair.key(1, Key.w);
    pair.run(12);
    auto before = fight.motionOf(fight.self)[1];
    pair.run(1);
    const each = fight.motionOf(fight.self)[1] - before;      // how fast the clip runs is the table's affair
    before += each;
    assert(each > 0);
    uint seen;
    foreach (i; 0 .. 270)                                   // 31.5 yards, right up to whoever hides
    {
        if (i == 5)
            pair.key(0, Key.minus);
        pair.run(1);
        const now = fight.motionOf(fight.self)[1];
        assert(abs((now - before + 1000) % 1000 - each) < 0.01);  // the clip is a second long and begins again
        before = now;
        seen |= 1 << pair.connections[1].view.world.units.length;
    }
    assert(seen & 1 << 1 && pair.connections[1].view.world.units.length == 2);
}

unittest // Frost Nova shows somebody who was hidden: the number flies over them and not over the middle of the map.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    auto view = pair.connections[1].view;
    pair.key(0, Key.minus);
    pair.run(5);
    pair.key(0, Key.w);
    pair.run(280);                                          // at 70% of 7 yd/s: 9 yards are left
    pair.key(0, Key.w, false);
    pair.run(5);
    assert(view.world.units.length == 1);
    pair.key(1, Key.digit3);
    foreach (_; 0 .. 10)
    {
        pair.run(1);
        if (fight.display.numberPlaces.length)
            break;
    }
    const places = fight.display.numberPlaces;
    assert(places.length == 1 && view.world.units.length == 2);
    const feet = view.world.units[0].body_.position;
    assert(abs(feet.x) > 5 && length(places[0] - feet - Vec3(0, 0, 1.9 + 0.4)) < 0.2);
}

unittest // the whole world has come before the window is made, and its first picture is less than a step long: nothing is there to show yet, and then all is
{
    auto pair = new Pair(false);
    pair.connections[0].close();
    pair.enters = true;
    pair.join(0);
    assert(pair.connections[0].client.world.own && !pair.connections[0].ready);
    pair.windows[0].advance(0.001, [1600, 900]);
    pair.key(0, Key.w);
    assert(!pair.connections[0].ready);
    pair.windows[0].advance(0.016, [1600, 900]);            // 17 ms are one step of 16.7
    assert(pair.connections[0].ready && pair.connections[0].view.world.units.length);
    pair.run(20);
}
