/// What everybody else sees of one cast after another: the hands, the glow around them and the sound begin again with each, as they do for the caster.
module engine.apps.studio.test.seencasts;

import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : sayReady, Yard;
import engine.assets.content : Content;
import engine.client.sounds : Cue;
import engine.core.input : Key;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events;
import engine.game.unit : powerUnit, UnitId;
import engine.game.world : World;
import engine.net : LinkSimulation;
import std.algorithm : canFind, count, countUntil, filter;
import std.array : array;
import std.conv : text;
import std.sumtype : match;
import wire = engine.protocol.messages;

private enum healer = ClassId(11), melee = ClassId(3), caster = ClassId(4);
private enum mend = SpellId(158), beam = SpellId(59), core = SpellId(72);
private enum first = UnitId(1), second = UnitId(2);

/// The first player casts, and the second one looks on.
private final class Seen
{
    Pair pair;
    World server;
    SpellId[] casts;            /// that the server has begun, in order
    SpellId[] told;             /// starts that the other window heard
    size_t loops, stops;        /// sounds of winding up, and casts that were broken off
    private const SpellId[] bar;
    private long last;

    this(ClassId class_, LinkSimulation line)
    {
        pair = new Pair(line.delayMs > 0, class_, melee, 12, "free", line: line);
        server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        bar = barOf(Content.named("../..", "free").load!LookTables, class_).dup;
        pair.windows[1].listen = (const Cue[] cues) { loops += cues.count!(cue => cue.casting && cue.at == first); };
    }

    void tap(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
    }

    void use(SpellId spell) { tap(cast(Key)(Key.digit1 + bar.countUntil(spell))); }

    /// One step. As long as the enemy sees the cast, they see hands that wind up that very spell.
    void step()
    {
        pair.run(1);
        const caster = &server.unit(first);
        if (caster.isCasting && (caster.cast_.ends - caster.cast_.length).number > last)
        {
            last = (caster.cast_.ends - caster.cast_.length).number;
            casts ~= caster.cast_.spell;
        }
        const view = pair.connections[1].view;
        foreach (ref event; view.world.events)
            event.match!(
                (const CastStarted e) { if (e.caster == first) told ~= e.spell; },
                (const CastStopped e) { stops += e.caster == first; },
                (const _) {});
        const seen = &view.world.unit(first);
        auto window = pair.windows[1];
        const aim = window.visuals.aims[0];
        const context = text("step ", pair.steps, ", cast ", told.length, ", ", seen.cast_, ", ", aim, ", ", window.motionOf(first));
        assert((aim.spell == seen.cast_.spell) && !!aim.kit == seen.isCasting, context);
        if (!seen.isCasting)
            return;
        assert(window.motionOf(first)[0] >= 0, context);
        // The glow is as far as the bar
        const left = seen.cast_.ends - view.world.now, whole = seen.cast_.length;
        const share = 1 - left.count / float(whole.count);
        assert(aim.progress <= 1 && aim.progress - share < 0.25f && share - aim.progress < 0.25f, text(share, " ", context));
    }
}

private enum lines = [LinkSimulation(0, 0, 0, 0), LinkSimulation(50, 0, 0, 100), LinkSimulation(100, 0, 2, 100)];

unittest // The curse healer's heal again and again for 20 s. The key goes down every sixth of a second, so each cast begins in the step in which the last one ends
{
    foreach (line; lines)
    {
        auto s = new Seen(healer, line);
        foreach (i; 0 .. 20 * 60)
        {
            if (i % 10 == 0)
                s.use(mend);
            s.step();
        }
        foreach (_; 0 .. 120)
            s.step();
        assert(s.casts.length >= 12 && s.told == s.casts, text(line, " ", s.casts.length, " ", s.told.length));
        assert(!s.stops && s.loops == s.casts.length, text(line, " ", s.loops));
    }
}

unittest // Escape, and the same heal again at once
{
    foreach (line; lines)
    {
        auto s = new Seen(healer, line);
        foreach (i; 0 .. 5)
        {
            s.use(mend);
            foreach (_; 0 .. 40)
                s.step();
            s.tap(Key.escape);
            s.step();
        }
        s.use(mend);
        foreach (_; 0 .. 180)
            s.step();
        assert(s.casts.length == 6 && s.told == s.casts && s.stops == 5, text(line, " ", s.casts, s.told, s.stops));
    }
}

unittest // Two different spells: the end of Beam must not take away the hands that have begun Open Core
{
    foreach (line; lines)
    {
        auto s = new Seen(caster, line);
        s.tap(Key.tab);
        auto power = &s.server.unit(first).powers[Power.strain];
        power.parts = 100 * powerUnit;
        s.use(beam);
        foreach (i; 0 .. 420)
        {
            if (i > 40 && i % 10 == 0)
                s.use(core);
            power.parts = 100 * powerUnit;
            s.step();
        }
        assert(s.casts.length > 1, text(line, " ", s.casts));
        assert(s.casts[0 .. 2] == [beam, core] && s.told[0 .. 2] == s.casts[0 .. 2] && !s.stops, text(line, " ", s.casts, s.told));
    }
}

unittest // Whoever looks on falls and comes back in a wave, so that they are told the whole area anew: the cast under way has its hands, its glow and its sound again
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, healer, melee, 32, "free", yard: Yard.held, rounds: true);
        pair.run(40);
        foreach (one; pair.connections)
            one.send(wire.SeekMatch(true, 4, 1));
        pair.run(60);
        sayReady(pair);
        pair.run(20 * 60);              // the place is loaded, and the break is over
        auto link = pair.connections[1];
        auto server = cast(World) pair.matches.stateOf(link.client.welcome.session);
        const healing = pair.connections[0].client.world.area.you, falls = server.at(link.client.world.area.you);
        size_t loops;
        pair.windows[1].listen = (const Cue[] cues) { loops += cues.count!(cue => cue.casting && cue.at == link.view.local(healing)); };
        const key = cast(Key)(Key.digit1 + barOf(Content.named("../..", "free").load!LookTables, healer)[].countUntil(mend));
        int middle, due = -1;           // so often was the area told in the midst of a cast
        size_t already;
        foreach (i; 0 .. 40 * 60)
        {
            if (i % 10 == 0)
            {
                pair.key(0, key);
                pair.key(0, key, false);
            }
            if (server.unit(falls).alive && i % (13 * 60) == 60)
            {
                server.unit(falls).health = 0;
                server.unit(falls).alive = false;
            }
            const before = link.client.world.area.tick, heard = loops;
            pair.run(1);
            const at = link.view.local(healing);
            assert(at, "too far away to see");
            const seen = &link.view.world.unit(at);
            const aim = pair.windows[1].visuals.aims[at.value - 1];
            const context = text(slow, " ", i, " ", loops, " ", seen.cast_, " ", aim, " ", pair.windows[1].motionOf(at));
            assert(aim.spell == seen.cast_.spell && !!aim.kit == seen.isCasting, context);
            assert(!seen.isCasting || pair.windows[1].motionOf(at)[0] >= 0, context);
            const now = link.view.world.now.number, ends = seen.cast_.ends.number;
            if (link.client.world.area.tick != before && seen.isCasting && ends - seen.cast_.length.count + 12 < now && now + 20 < ends)
            {
                middle++;
                due = i + 15;           // by then it is in the picture, and the cast still runs
                already = heard;
            }
            if (i == due)
            {
                assert(loops == already + 1, text(already, " ", context));
                const share = 1 - (seen.cast_.ends - link.view.world.now).count / float(seen.cast_.length.count);
                assert(aim.progress - share < 0.25f && share - aim.progress < 0.25f, context);
            }
        }
        assert(middle > 0, text(slow));
    }
}

/// Without a server that goes on: what it says is written by hand.
private struct Told
{
    Pair pair;
    uint tick;

    void say(T)(T message) { pair.connections[1].client.on(message); }

    /// What was heard since the last picture, starts and ends only.
    GameEvent[] picture()
    {
        auto link = pair.connections[1];
        link.view.arrange(link.client.world);
        link.view.update(link.client.world, tick);
        link.client.beginStep(++tick);
        return link.view.world.events.filter!(e => e.match!((const CastStarted _) => true, (const CastStopped _) => true, (const CastLaunched _) => true,
            (const Damaged _) => true, (const _) => false)).array;
    }
}

unittest // A blow delays the cast by half a second twice, and it is told again because its target came into sight: still the same one. Broken off and begun again in one picture it is another
{
    auto t = Told(new Pair(false, healer, melee, 12, "free"), 100);
    const started = GameEvent(CastStarted(first, mend, first, 1500));
    t.picture();
    t.say(wire.CastStarted(100, 1, mend.value, 1, 1500));
    assert(t.picture() == [started]);
    t.say(wire.CastDelayed(110, 1, 500));
    assert(!t.picture().length);
    t.say(wire.CastDelayed(120, 1, 500));
    t.say(wire.CastStarted(130, 1, mend.value, 1, 1500, 100));
    assert(!t.picture().length && t.pair.connections[1].view.world.unit(first).cast_.ends.number == 130 + 84);     // 1,400 ms are left
    t.say(wire.CastEnded(135, 1, mend.value, 0, wire.CastEnd.stopped, 1));
    t.say(wire.CastStarted(136, 1, mend.value, 1, 1500));
    assert(t.picture() == [GameEvent(CastStopped(first, mend, first)), started]);
    assert(!t.picture().length);
    // It dies, and casts the same after it has come back
    wire.Vitals dead = {tick: 150, unit: 1};
    t.say(dead);
    t.picture();
    assert(!t.pair.connections[1].view.world.unit(first).isCasting);
    dead.tick = 160;
    dead.health = 1000;
    t.say(dead);
    t.say(wire.CastStarted(160, 1, mend.value, 1, 1500));
    assert(t.picture() == [started]);
}

unittest // Begun, broken off and begun again within one step of the server, all with the same tick: the cast that runs is told last, and only once
{
    auto t = Told(new Pair(false, healer, melee, 12, "free"), 100);
    t.picture();
    t.say(wire.CastStarted(100, 1, mend.value, 1, 1500));
    t.say(wire.CastEnded(100, 1, mend.value, 0, wire.CastEnd.stopped, 1));
    t.say(wire.CastStarted(100, 1, mend.value, 1, 1500));
    const all = t.picture();
    assert(all == [GameEvent(CastStopped(first, mend, first)), GameEvent(CastStarted(first, mend, first, 1500))], text(all));
    assert(!t.picture().length && t.pair.connections[1].view.world.unit(first).isCasting);
}

unittest // A blow before the end of one heal, one between the end and the next start, and one after it, all in one picture: they stay in the order in which they came
{
    auto t = Told(new Pair(false, healer, melee, 12, "free"), 100);
    t.picture();
    t.say(wire.CastStarted(100, 1, mend.value, 1, 1500));
    t.picture();
    GameEvent hit(int amount)
    {
        wire.CombatHit blow = {tick: 190, source: 2, target: 1, outcome: wire.HitOutcome.hit, amount: amount};
        t.say(blow);
        Damaged shown = {source: second, target: first, outcome: Outcome.hit, amount: amount};
        return GameEvent(shown);
    }
    const one = hit(1);
    t.say(wire.CastEnded(190, 1, mend.value, 1, wire.CastEnd.launched));
    const two = hit(2);
    t.say(wire.CastStarted(190, 1, mend.value, 1, 1500));
    const three = hit(3);
    const all = t.picture();
    assert(all == [one, GameEvent(CastLaunched(first, mend, first)), two, GameEvent(CastStarted(first, mend, first, 1500)), three], text(all));
}

unittest // Somebody comes into sight in the middle of a cast: it is told once. Out of sight and back in the same cast: the hands are new, so it is told again
{
    auto t = Told(new Pair(false, healer, melee, 12, "free"), 100);
    t.picture();
    foreach (elapsed; [0, 300])
    {
        t.say(wire.RemoveUnit(100, 1, wire.RemoveReason.outOfRange));
        t.picture();
        wire.SpawnUnit back = {tick: 101, unit: 1, kind: wire.UnitKind.player, definition: healer.value, health: 1000, maxHealth: 1000};
        t.say(back);
        t.say(wire.CastStarted(101, 1, mend.value, 1, 1500, cast(ushort) elapsed));
        assert(t.picture() == [GameEvent(CastStarted(t.pair.connections[1].view.local(1), mend, t.pair.connections[1].view.local(1), 1500))]);
        assert(!t.picture().length);
    }
}
