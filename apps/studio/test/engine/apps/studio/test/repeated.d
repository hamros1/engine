/// The local timed strike, its observer and the ordered replies to repeated presses.
module engine.apps.studio.test.repeated;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.online : Pair;
import engine.assets.animation : BoneRole, find;
import engine.assets.content : Content;
import engine.client.sounds : Cue, SoundId, SpellMoment;
import engine.client.view.channel : holdAt;
import engine.client.view.fighter : Fighter, Side;
import engine.client.view.motions : Motion, MotionSet;
import engine.client.view.visuals : Kind;
import engine.core.input : Key;
import engine.core.math : Mat4;
import engine.formats.client : clientFiles;
import engine.formats.motion : clipPathOf, readBones, readClips;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : UnitId;
import engine.platform.files : localSetting, OpenFile;
import wire = engine.protocol.messages;
import engine.scene.frame : Frame, Fill;
import std.algorithm : count, map;
import std.array : array;
import std.conv : text;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum impale = SpellId(55);

private string[] sets()
{
    if (localSetting("../..", "wow").length)
        return ["free", "wow"];
    import std.stdio : writeln;
    writeln("SKIPPED: testing repeated presses with WoW clips needs local/wow.txt");
    return ["free"];
}

private struct Bodies
{
    Side[] sides;
    SoundId landing;
    uint swing, hit;
    size_t head;

    this(string set)
    {
        const content = Content.named("../..", set);
        const looks = content.load!LookTables;
        foreach (row; looks.spellSounds)
            if (row.spell == impale && row.moment == SpellMoment.land)
                landing = row.sound;
        assert(landing);
        if (content.hasFiles)
        {
            const scene = content.load!SceneryTables;
            foreach (ref row; scene.bodies)
                if (row.class_ == melee || row.class_ == caster)
                    sides ~= Side(assemble(content.files, looks.motions, row, scene.heldItems,
                        (path, mesh) => Fill.init), row.class_, barOf(looks, row.class_));
        }
        else
        {
            // The skeleton and every variation from world.loadFighter, without a renderer.
            const folder = localSetting("../..", "wow");
            assert(folder.length);
            auto files = clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
            enum path = "character/human/male/humanmale.m2";
            const file = files.read(path);
            const clips = readClips(file, looks.motions.map!(def => uint(def.clip)).array,
                (number, variation) => files.read(clipPathOf(path, number, variation)));
            auto body_ = new Fighter;
            body_.bones = readBones(file);
            body_.motions = MotionSet(looks.motions, clips);
            foreach (id; [melee, caster])
                sides ~= Side(body_, id, barOf(looks, id));
        }
        assert(sides.length == 2 && sides[0].class_ == melee);
        head = find(sides[1].fighter.bones, BoneRole.head);
        foreach (ref clip; sides[0].fighter.motions.entries[Motion.strikeDagger].variations)
        {
            swing = holdAt(clip, hit);
            assert(swing == (set == "free" ? 333 : 200) && hit == (set == "free" ? 433 : 300));
        }
    }
}

private void press(Pair pair, Key key, uint ticks = 0)
{
    pair.key(0, key);
    pair.key(0, key, false);
    pair.run(ticks);
}

private Pair ready(string set, Bodies bodies)
{
    auto pair = new Pair(true, melee, caster, 3, set, bodies.sides);
    press(pair, Key.tab, 2);
    press(pair, Key.digit2, 70);
    foreach (_; 0 .. 3)
        press(pair, Key.digit1, 70);
    assert(pair.windows[0].screen.slots[2].glows);
    return pair;
}

private struct Sample
{
    float time = 0;
    Mat4 target;
    uint strike, hits, flashes, sounds;
    float trailAge = -1;
}

private Sample[][2] observe(Pair pair, Bodies bodies, void delegate(uint) advance)
{
    Sample[][2] samples;
    uint[2] sounds;
    void listen(size_t index)
    {
        pair.windows[index].listen = (const Cue[] cues) {
            foreach (cue; cues)
                if (cue.sound == bodies.landing && cue.at == other)
                    sounds[index]++;
        };
    }
    foreach (i; 0 .. pair.windows.length)
        listen(i);
    foreach (uint step; 1 .. 39)
    {
        advance(step);
        foreach (i, fight; pair.windows)
        {
            Sample sample;
            sample.time = fight.motionOf(first)[0];
            const motion = &fight.visuals.animation(first);
            if (motion.shows(Motion.strikeDagger))
                sample.hits = cast(uint)motion.reached.count!(m => m.name == "hit");
            sample.sounds = sounds[i];
            foreach (ref v; fight.visuals.active)
            {
                if (v.row.kind == Kind.trail)
                {
                    assert(!sample.strike && v.strike);
                    sample.strike = v.strike;
                    sample.trailAge = v.age;
                }
                if (v.row.kind == Kind.flash && v.age == 0) ++sample.flashes;
            }
            Frame frame;
            fight.show(frame, null, 16f / 9);
            sample.target = fight.visuals.points[other.value - 1].pose[bodies.head];
            samples[i] ~= sample;
        }
    }
    return samples;
}

private Sample[][2] delayed(string set, Bodies bodies, uint repeat)
{
    auto pair = ready(set, bodies);
    press(pair, Key.digit3);
    wire.CastAnswer[] answers;
    auto seen = observe(pair, bodies, (step) {
        if (repeat && step == repeat + 1)
            press(pair, Key.digit3);
        pair.run(1);
        answers ~= pair.connections[0].client.world.answers.dup;
    });
    assert(answers.length == (repeat ? 2 : 1));
    assert(answers[0].spell == impale.value && answers[0].result == wire.CastResult.done);
    if (repeat)
        assert(answers[1].request != answers[0].request && answers[1].result != wire.CastResult.done);
    return seen;
}

private void checkContact(const Sample[] side, Bodies bodies, size_t start, size_t contact)
{
    const strike = side[start - 1].strike;
    assert(strike && side[start - 1].trailAge == 0);
    assert(side.count!(s => s.trailAge == 0) == 1);
    // 100 ms from swing to contact. A prediction waits one float short of the hit.
    foreach (i, ref sample; side)
    {
        assert(!sample.strike || sample.strike == strike);
        const frame = i + 1;
        if (frame >= start && frame < contact)
            assert(sample.time >= bodies.swing && sample.time < bodies.hit);
        if (frame == contact)
            assert(sample.time == bodies.hit);
        assert(sample.hits == (frame == contact));
        assert(sample.flashes == (frame == contact));
        assert(sample.sounds == (frame >= contact));
    }
    // The target's head moves when the flinch starts, even though its base clip pauses.
    assert(side[contact-1].target != side[contact-2].target);
}

unittest // Loss, 100 ms each way. A repeat during the thrust or while held cannot take it over.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        const once = delayed(set, bodies, 0);
        checkContact(once[0], bodies, 1, 13);
        checkContact(once[1], bodies, 13, 18);
        foreach (repeat; [4u, 11u])
        {
            const twice = delayed(set, bodies, repeat);
            foreach (i, side; twice)
                foreach (frame, ref sample; side)
                    assert(sample == once[i][frame], text(set, " repeat ", repeat, " view ", i, " frame ", frame + 1));
        }
    }
}

// Feed a chosen batch to the real client handlers, without stepping another server in between.
private void send(T)(Pair pair, T message)
{
    import engine.core.bytes : ByteWriter;
    import engine.protocol : encode, messageInfoFor;

    ByteWriter writer;
    encode(writer, message);
    enum info = messageInfoFor!T;
    foreach (i, link; pair.connections)
    {
        static if (is(T == wire.CastAnswer))
            if (i != 0) continue;
        pair.gate.send(link.client.welcome.session, info.op, info.channel, writer.bytes);
    }
}

private enum Replies { serverOnly, firstRefused, bothRefused, secondRefused }

private Sample[][2] replay(string set, Bodies bodies, Replies replies, bool split)
{
    import engine.game.launch : trigger;

    auto pair = new Pair(false, melee, caster, 3, set, bodies.sides);
    press(pair, Key.tab);
    void predict()
    {
        auto world = pair.connections[0].view.world;
        foreach (_; 0 .. 3)
            trigger(world, world.unit(first), SpellId(66), first);
        press(pair, Key.digit3);
    }
    if (replies != Replies.serverOnly)
        predict();
    const firstWins = replies == Replies.secondRefused;
    const secondWins = replies == Replies.firstRefused;
    return observe(pair, bodies, (step) {
        if (step == 5 && replies != Replies.serverOnly)
            predict();
        if (step == 8 && replies != Replies.serverOnly)
        {
            send(pair, wire.CastAnswer(41, 1, impale.value, firstWins ? wire.CastResult.done : wire.CastResult.notFacing));
            if (!firstWins)
                send(pair, wire.CastAnswer(42, 2, impale.value, secondWins ? wire.CastResult.done : wire.CastResult.notFacing));
        }
        // Split just after the acceptance. Keep the actual launch at the same frame in the control run.
        if (step == (split ? 9 : 8) && replies != Replies.bothRefused)
        {
            const tick = firstWins ? 41u : 42u;
            send(pair, wire.CastEnded(tick, 1, impale.value, 2, wire.CastEnd.launched));
            wire.CombatHit hit = {tick: tick, source: 1, target: 2, spell: impale.value,
                outcome: wire.HitOutcome.hit, amount: 1};
            send(pair, hit);
            if (firstWins)
                send(pair, wire.CastAnswer(42, 2, impale.value, wire.CastResult.cooldown));
        }
        pair.gate.flush();
        foreach (fight; pair.windows)
            fight.advance(1f / 60, [1600, 900]);
    });
}

unittest // Refusals on either side of an acceptance, both in one read and across a read boundary.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        foreach (split; [false, true])
        {
            const control = replay(set, bodies, Replies.serverOnly, split);
            const second = replay(set, bodies, Replies.firstRefused, split);
            const firstAccepted = replay(set, bodies, Replies.secondRefused, split);
            const neither = replay(set, bodies, Replies.bothRefused, split);
            const launch = split ? 9 : 8;
            foreach (i; 0 .. 2)
            {
                checkContact(control[i], bodies, launch, launch + 5);
                checkContact(firstAccepted[i], bodies, i ? launch : 1, i ? launch + 5 : launch);
                foreach (j, ref sample; second[i])
                {
                    if (j + 1 >= launch)
                    {
                        const expected = control[i][j];
                        // Only the owner used an additional local strike number before the refusal.
                        assert(sample.time == expected.time && sample.trailAge == expected.trailAge);
                        assert(sample.hits == expected.hits);
                        assert(sample.sounds == expected.sounds && sample.flashes == expected.flashes);
                        assert(sample.target == expected.target);
                    }
                    assert(!neither[i][j].hits && !neither[i][j].sounds && !neither[i][j].flashes);
                    if (i || j + 1 >= 8)
                        assert(!neither[i][j].strike && neither[i][j].time == -1);
                }
            }
        }
    }
}

unittest // An earlier unpredicted launch must not consume the later predicted launch of the same spell.
{
    import engine.client.predict.feedback : Feedback;

    const spell = impale.value;
    foreach (split; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        auto link = pair.connections[0];
        auto client = &link.client;
        Feedback feedback;
        feedback.shown(9, impale);
        client.beginStep(41);
        client.on(wire.CastAnswer(41, 7, spell, wire.CastResult.done));
        if (split)
            client.beginStep(42);
        client.on(wire.CastEnded(41, 1, spell, 2, wire.CastEnd.launched));
        client.on(wire.CastAnswer(42, 8, spell, wire.CastResult.dropped));
        client.on(wire.CastAnswer(43, 9, spell, wire.CastResult.done));
        // An observer's ending in the batch never belongs to our accepted request.
        client.on(wire.CastEnded(43, 2, spell, 1, wire.CastEnd.launched));
        client.on(wire.CastEnded(43, 1, spell, 2, wire.CastEnd.launched));
        assert(client.world.endRequests == [7, 0, 9]);
        link.view.update(client.world, 43);
        assert(link.view.world.events.length == 3);
        foreach (i, ref event; link.view.world.events)
        {
            const request = link.view.launchRequests.get(i, 0);
            assert(request == client.world.endRequests[i]);
            assert(feedback.predicted(first, event, request) == (i == 2));
        }
        assert(!feedback.take(9, impale));
        client.beginStep(44);
        assert(!client.world.endRequests.length);
        client.on(wire.CastEnded(44, 1, spell, 2, wire.CastEnd.launched));
        link.view.update(client.world, 44);
        assert(client.world.endRequests == [0] && !link.view.launchRequests.length);
    }
}

unittest // The target went out of sight and reappeared six ticks into a 90 tick cast.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto client = &pair.connections[0].client;
    const cast_ = client.press(impale, 2, 1500, 1500);
    client.on(wire.CastAnswer(41, cast_.request, impale.value, wire.CastResult.done));
    client.beginStep(42);
    client.on(wire.CastStarted(41, 1, impale.value, 2, 1500));
    client.on(wire.RemoveUnit(43, 2, wire.RemoveReason.outOfRange));
    assert(!client.world.units[1].casting.target);
    wire.SpawnUnit target = {tick: 47, unit: 2, kind: wire.UnitKind.player, definition: caster.value};
    client.on(target);
    client.on(wire.CastStarted(47, 1, impale.value, 2, 1500, 100));
    const running = client.world.units[1].casting;
    assert(client.world.castRequest == cast_.request && running.target == 2);
    assert(!client.world.corrected.length);
    client.on(wire.CastEnded(131, 1, impale.value, 2, wire.CastEnd.launched));
    assert(client.world.endRequests == [cast_.request]);
}

unittest // Re-entry while casting, or between an acceptance and its start.
{
    foreach (started; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        auto client = &pair.connections[0].client;
        auto reentry = client.world.area;
        const spell = impale.value;
        const cast_ = client.press(impale, 2, 1500, 1500);
        client.on(wire.CastAnswer(41, cast_.request, spell, wire.CastResult.done));
        if (started)
        {
            client.on(wire.CastStarted(41, 1, spell, 2, 1500));
            assert(client.world.castRequest == cast_.request);
        }
        // Even when the server tick and spell match the old answer, it cannot be reused.
        reentry.tick = started ? 47 : 41;
        client.on(reentry);
        wire.SpawnUnit own = {tick: reentry.tick, unit: 1, kind: wire.UnitKind.player, definition: melee.value};
        client.on(own);
        client.on(wire.CastStarted(reentry.tick, 1, spell, 0, 1500, started ? 100 : 0));
        assert(!client.world.castRequest && !client.world.casts.shown.requestNumber);
        client.on(wire.CastEnded(131, 1, spell, 2, wire.CastEnd.launched));
        assert(client.world.endRequests == [0]);
    }
}
