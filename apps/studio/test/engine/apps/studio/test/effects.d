/// The two real kits, the cooked body and the gate used by Studio.
module engine.apps.studio.test.effects;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : castSteps, drawnAtRest;
import engine.assets.content : Content;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.fighter : Fighter;
import engine.client.view.matter : isMatter;
import engine.client.view.motions : Motion;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Kind, Visuals;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.protocol.messages : CastResult;
import engine.scene.frame : Camera, Fill, Frame;
import std.algorithm : any;
import std.math : abs, nextDown;

private enum melee = ClassId(3), caster = ClassId(4), first = UnitId(1), second = UnitId(2), impale = SpellId(55), beam = SpellId(59);

private Fighter* armed()
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    return assemble(content.files, looks.motions, scene.bodies[2], scene.heldItems, (path, mesh) => Fill.init);
}

private Animator bodyOf(const Fighter* fighter)
{
    return Animator(fighter.bones, &fighter.motions, 0, 1);
}

private bool hit(const ref Animator a)
{
    return a.reached.any!(m => m.name == "hit");
}

unittest // The stab's frames 10 and 13 are 333 and 433 ms. Take over the running strike and its queue.
{
    auto a = bodyOf(armed);
    Showing unit;
    a.act(Motion.strikeOneHand);
    a.advance(unit, 0.05f);
    a.act(Motion.finisher);
    a.actTimed(Motion.strikeDagger, 100, 500);
    assert(a.shows(Motion.strikeDagger) && a.intoAction == 333);
    a.act(Motion.strikeOneHand);
    a.advance(unit, 0.05f);
    assert(a.intoAction == 383 && !hit(a)); // neither the old rate of two nor a new one
    a.advance(unit, 0.05f);
    assert(a.intoAction == nextDown(433f) && !hit(a));
    a.act(Motion.finisher);
    a.advance(unit, 0.3f);
    assert(a.timed && a.intoAction == nextDown(433f) && !hit(a));
    a.releaseHit();
    a.advance(unit, 0);
    assert(hit(a) && a.intoAction == 433 && !a.timed);
    a.advance(unit, 0.01f);
    assert(!hit(a) && a.intoAction == 443);
    a.advance(unit, 2);
    assert(!hit(a) && a.intoAction == -1);
}

unittest // Cancel while held. 499 ms is still waiting, 500 ends it without a hit.
{
    auto fighter = armed();
    foreach (windup; [true, false])
    foreach (how; 0 .. (windup ? 4 : 5))
    {
        auto a = bodyOf(fighter);
        Showing unit;
        a.act(Motion.strikeOneHand);
        a.advance(unit, 0.05f);
        a.act(Motion.finisher);
        if (windup)
            a.aimAtMarker(Motion.strikeDagger, 7);
        else
            a.actTimed(Motion.strikeDagger, 100, 500, 7);
        a.advance(unit, 0.1f);
        if (windup)
            assert(a.intoAction == 333 && !a.reached.length);
        a.advance(unit, 0.499f);
        assert(a.timed && !hit(a));
        if (windup)
            assert(a.intoAction == 333 && !a.reached.length);
        switch (how)
        {
            case 0: a.refused(7); break;
            case 1: a.stopAction(); break;
            case 2: unit.stunned = true; break;
            case 3: unit.alive = false; break;
            default: break;
        }
        a.advance(unit, how == 4 ? 0.001f : 0);
        assert(!a.timed && !hit(a) && a.intoAction == -1);
        a.releaseHit();
        a.advance(unit, 0.03f);
        assert(!hit(a) && a.intoAction == -1);
    }
}

unittest // Early confirmation at 50 ms. Six frames at 60 Hz reach the marker exactly once.
{
    auto a = bodyOf(armed);
    a.actTimed(Motion.strikeDagger, 100, 500);
    foreach (i; 1 .. 8)
    {
        if (i == 4)
            a.releaseHit();
        a.advance(Showing.init, 1f / 60);
        assert(hit(a) == (i == 6));
    }
}

unittest // Contact at 0 and 50 holds through 130, then 10 ms of playback by 140.
{
    auto fighter = armed();
    auto a = bodyOf(fighter);
    Showing unit;
    a.act(Motion.strikeDagger);
    a.advance(unit, 0.1f);
    a.freeze(80);
    a.advance(unit, 0.05f);
    a.freeze(80);
    a.advance(unit, 0.08f);
    assert(a.intoBase == 100 && a.intoAction == 100);
    a.advance(unit, 0.01f);
    assert(a.intoBase == 110 && a.intoAction == 110);
    a.freeze(80);
    unit.velocity = Vec3(0, 7, 0);
    unit.facing = 1.57079633f;
    a.advance(unit, 0.02f);
    assert(a.hips == unit.facing && a.intoAction == 110);
    foreach (dies; [true, false])
    {
        auto b = bodyOf(fighter);
        b.act(Motion.strikeDagger);
        b.advance(Showing.init, 0.1f);
        b.freeze(80);
        Showing hurt = {alive: !dies, stunned: !dies};
        b.advance(hurt, 0.01f);
        assert(b.intoBase == 10 && b.intoAction == -1);
    }
}

private bool has(Visuals effects, Kind kind)
{
    return effects.active.any!(v => v.row.kind == kind);
}

unittest // First frame, both views of the moving chest, then Lash interrupts the charge.
{
    auto pair = new Pair(true, melee, caster, 3, "free");
    pair.key(0, Key.tab);
    pair.key(1, Key.tab);
    pair.key(1, Key.digit3);
    auto own = pair.windows[1], other = pair.windows[0];
    assert(own.visuals.aims[1].spell == beam && !other.visuals.aims[1].spell);
    Frame frame;
    own.show(frame, null, 16f / 9);
    assert(frame.effects.length);
    const chest = own.visuals.points[1].chest;
    pair.run(35);
    own.show(frame, null, 16f / 9);
    assert(own.visuals.points[1].chest != chest && frame.effects.length);
    other.show(frame, null, 16f / 9);
    assert(frame.effects.length && other.visuals.aims[1].spell == beam);
    pair.key(0, Key.digit5);
    pair.run(48); // also let the 300 ms of interrupt fragments finish after the round trip
    foreach (fight; pair.windows)
    {
        fight.show(frame, null, 16f / 9);
        assert(!fight.visuals.active.length && !fight.visuals.aims[1].spell);
    }
}

unittest // During the round trip the target steps beyond five yards. Cancel on the very frame of the refusal.
{
    auto pair = new Pair(true, melee, caster, 4.9f, "free");
    pair.key(0, Key.tab);
    pair.key(1, Key.s);
    pair.run(5);
    pair.key(0, Key.digit3);
    auto own = pair.windows[0];
    assert(own.visuals.aims[0].spell == impale);
    bool refused;
    foreach (_; 0 .. 40)
    {
        pair.run(1);
        foreach (answer; pair.connections[0].client.world.answers)
        {
            assert(answer.result == CastResult.outOfRange);
            refused = true;
            assert(!own.visuals.aims[0].spell && !own.visuals.active.length && own.motionOf(first)[0] == -1);
        }
    }
    assert(refused);
}

unittest // At 100 ms each way and 2% loss the local sword waits for confirmation.
{
    auto pair = new Pair(true, melee, caster, 3, "free");
    pair.key(0, Key.tab);
    pair.key(0, Key.digit3);
    auto own = pair.windows[0];
    Frame frame;
    pair.run(60);
    foreach (fight; pair.windows)
        assert(fight.motionOf(first)[0] == 333);
    own.show(frame, null, 16f / 9);
    assert(own.visuals.points[0].tip != own.visuals.points[0].hand && frame.effects.length);
    import engine.client.sounds : Cue, SoundGroup, SoundId, SpellMoment;
    SoundId impact;
    foreach (ref row; Content.named("../..", "free").load!LookTables.spellSounds)
        if (row.spell == impale && row.moment == SpellMoment.land)
            impact = row.sound;
    assert(impact);
    int heard;
    own.listen = (const Cue[] cues) {
        foreach (ref cue; cues)
            if (cue.sound == impact && cue.group == SoundGroup.general)
            {
                assert(cue.at == second && own.motionOf(first)[0] == 433);
                ++heard;
            }
    };
    bool held, landed;
    foreach (_; 0 .. 70)
    {
        pair.run(1);
        if (own.motionOf(first)[0] == nextDown(433f))
        {
            held = true;
            assert(!own.visuals.has(Kind.flash));
        }
        if (own.visuals.has(Kind.flash))
        {
            if (!landed)
                assert(own.motionOf(first)[0] == 433 && heard == 1);
            landed = true;
        }
    }
    assert(held && landed && heard == 1);
    pair.run(40);
    foreach (fight; pair.windows)
        assert(!fight.visuals.active.length && !fight.visuals.aims[0].spell);
}

unittest // The last 100 ms are dark. A single ray and the lights of the impact start together, all gone by 400 ms. Only stones and air stay longer.
{
    auto pair = new Pair(false, melee, caster, 6, "free");
    const rest = drawnAtRest(pair, 1);
    pair.key(1, Key.tab);
    pair.key(1, Key.digit3);
    Frame frame;
    bool dark, launched;
    foreach (_; 0 .. castSteps(pair.connections[1].view.world, pair.connections[1].view.own, beam) + 23)
    {
        pair.run(1);
        auto own = pair.windows[1];
        const aim = own.visuals.aims[1];
        if (aim.spell && aim.left <= 100)
        {
            own.show(frame, null, 16f / 9);
            assert(frame.effects.length == rest);   // only the growths and the Strain
            dark = true;
        }
        if (own.visuals.has(Kind.ray))
        {
            assert(dark);
            assert(own.visuals.has(Kind.flash) && own.visuals.has(Kind.fragments));
            launched = true;
            break;
        }
    }
    assert(launched);
    pair.run(12); // 200 ms
    foreach (fight; pair.windows)
        assert(fight.visuals.has(Kind.ray) && !fight.visuals.has(Kind.flash) && fight.visuals.has(Kind.fragments));
    pair.run(13);
    foreach (fight; pair.windows)
        assert(!fight.visuals.active.any!(v => !v.row.kind.isMatter));
}

unittest // An auto attack during the hold still supplies the swing sound and the number.
{
    const looks = Content.named("../..", "free").load!LookTables;
    auto fighter = armed();
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto world = pair.connections[0].view.world;
    foreach (cancel; [true, false])
    {
        auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
        stage.add(fighter.look, 0);
        stage.add(fighter.look, 0);
        auto units = [Showing.init, Showing.init];
        auto fx = new Visuals(visualsOf(looks), stage, first, 2);
        const start = CastStarted(first, impale, second, 1500);
        stage.heard([GameEvent(start)]);
        fx.begin(start);
        Damaged early = {source: first, target: second, amount: 100};
        stage.heard([GameEvent(early)]);
        stage.advance(units, first, 1.4f);
        assert(stage.intoAction(first) == 333 && stage.swings == [early] && stage.results == [early]);
        stage.swings = stage.results = null;
        fx.predict(impale, 1 - 100f / 1590); // 100 ms remaining of 1.5 s and 6%
        fx.advance(world, units, 0);
        stage.advance(units, first, 0.1f);
        fx.released();
        assert(stage.intoAction(first) == nextDown(433f));
        Damaged blow = {source: first, target: second, amount: 125};
        stage.heard([GameEvent(blow)]);
        assert(stage.swings == [blow] && stage.results == [blow]);
        if (cancel)
        {
            fx.stop(first);
            assert(stage.intoAction(first) == -1 && !fx.active.length && !fx.aims[0].spell);
            continue;
        }
        fx.advance(world, units, 0.5f);
        stage.advance(units, first, 0.5f);
        fx.released();
        assert(!fx.aims[0].kit && !fx.active.length && stage.intoAction(first) == -1);
        // Confirmation after timeout. Play the impact once, with no second swing.
        assert(fx.launch(CastLaunched(first, impale, second)));
        assert(!fx.defer(SpellLanded(first, second, impale, Outcome.hit)));
        assert(fx.has(Kind.flash) && !fx.has(Kind.trail) && stage.intoAction(first) == -1);
        assert(!fx.released().length && stage.results == [blow] && stage.swings == [blow]);
    }
}

unittest // Early reply at the start of the thrust. No contact feedback until frame six, even on a miss.
{
    const looks = Content.named("../..", "free").load!LookTables;
    auto fighter = armed();
    foreach (result; [Outcome.hit, Outcome.miss, Outcome.dodge, Outcome.parry, Outcome.immune])
    {
        auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
        stage.add(fighter.look, 0);
        stage.add(fighter.look, 0);
        auto units = [Showing.init, Showing.init];
        auto fx = new Visuals(visualsOf(looks), stage, second, 2);
        assert(fx.launch(CastLaunched(first, impale, second)));
        const event = SpellLanded(first, second, impale, result);
        assert(fx.has(Kind.trail) && fx.defer(event));
        foreach (step; 1 .. 8)
        {
            stage.advance(units, first, 1f / 60);
            const now = fx.released();
            if (step == 6)
                assert(now == [event]);
            else
                assert(!now.length);
            assert(fx.has(Kind.flash) == (step >= 6 && result == Outcome.hit));
        }
    }
}

unittest // Contact is SpellLanded, also when a shield takes all the damage. Only the participants shake.
{
    const looks = Content.named("../..", "free").load!LookTables;
    auto fighter = armed();
    foreach (viewer; [first, second, UnitId(3)])
    foreach (result; [Outcome.hit, Outcome.critical, Outcome.miss, Outcome.parry, Outcome.dodge, Outcome.immune])
    {
        auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
        auto units = [Showing.init, Showing.init, Showing.init];
        foreach (_; units)
            stage.add(fighter.look, 0);
        auto fx = new Visuals(visualsOf(looks), stage, viewer, 3);
        assert(!fx.launch(CastLaunched(second, beam, first)));
        assert(fx.has(Kind.ray) && !fx.defer(SpellLanded(second, first, beam, result)));
        if (result.landed)
        {
            Damaged absorbed = {source: second, target: first, spell: beam, outcome: result, absorbed: 3000};
            stage.heard([GameEvent(absorbed)]);
            assert(stage.results == [absorbed] && fx.active.length == 5);      // with a ring of air and stones
            foreach (ref v; fx.active)
                if (v.row.kind != Kind.ray)
                {
                    assert(v.size == (result == Outcome.critical ? 1.3f : 1f) && v.light == v.size);
                    if (v.row.kind == Kind.fragments)
                        assert(v.row.count == 20);
                }
        }
        else
            assert(fx.active.length == 1);
        stage.advance(units, viewer, 0.05f);
        assert(stage.intoBase(first) == (result.landed ? 0 : 50));
        assert(stage.intoBase(second) == stage.intoBase(first) && stage.intoBase(UnitId(3)) == 50);
        Camera camera;
        fx.shake.advance(1 / 60f); // quarter of one 15 Hz period, 243.33 / 260 of the amplitude left
        fx.shake.apply(camera, 0);
        assert(camera.position == Vec3.init);
        fx.shake.apply(camera, 0.5f);
        const displacement = viewer.value <= 2 && result.landed ? 0.045 * 243.3333 / 260 : 0;
        assert(abs(camera.position.z - displacement) < 0.000001);
        fx.shake.advance(0.25f);
        const after = camera.position;
        fx.shake.apply(camera, 1);
        assert(camera.position == after);
    }
}

unittest // Check the drawn head against the real critical flinch at contact, through the freeze and afterwards.
{
    import engine.assets.animation : BoneRole, find;
    import engine.core.math : length, Mat4;
    import std.algorithm : filter;
    import std.range : drop;
    auto fighter = armed();
    const head = find(fighter.bones, BoneRole.head);
    const pivot = fighter.bones[head].pivot;
    foreach (attacker; 0 .. 2) // Impale in the open, then Beam. At a wall a second blow follows, see walls.d.
    {
        auto pair = new Pair(false, melee, caster, 3, "free", null, 2);
        auto fight = pair.windows[attacker];
        const victim = attacker == 0 ? second : first;
        const view = pair.connections[attacker].view, windUp = castSteps(view.world, view.own, attacker ? beam : impale);
        pair.run(windUp < 122 ? 122 - windUp : 0); // land just after the idle clip began again, not just before
        pair.key(attacker, Key.tab);
        pair.key(attacker, Key.digit3);
        foreach (_; 0 .. windUp + 23)
            if (!fight.visuals.has(Kind.flash))
                pair.run(1);
        assert(fight.visuals.has(Kind.flash));
        const start = fight.motionOf(victim)[1];
        // An idle body and the same body starting its flinch on this frame.
        auto idle = bodyOf(fighter), hurt = bodyOf(fighter);
        Showing unit;
        idle.advance(unit, start / 1000);
        hurt.advance(unit, start / 1000);
        hurt.flinch(Motion.flinchCritical, unit);
        float previous = 0;
        foreach (step; 0 .. 13)
        {
            if (step)
                pair.run(1);
            const played = fight.motionOf(victim)[1] - start;
            if (step <= 3) // 50 ms
                assert(played == 0);
            if (step == 12) // 200 ms less the freeze, 130 for Impale and 110 for Beam, within one frame of when contact was received
                assert(played >= (attacker ? 89 : 69) && played < (attacker ? 107 : 87));
            idle.advance(unit, (played - previous) / 1000);
            hurt.advance(unit, (played - previous) / 1000);
            previous = played;
            Mat4[] normal, expected;
            idle.show(unit, normal);
            hurt.show(unit, expected);
            Frame frame;
            fight.show(frame, null, 16f / 9);
            auto bodies = frame.instances.filter!(instance => instance.bones.length);
            const actual = bodies.drop(victim.value - 1).front.bones[head].transformPoint(pivot);
            assert(length(actual - expected[head].transformPoint(pivot)) < 0.0001f);
            const shift = length(actual - normal[head].transformPoint(pivot));
            if (step == 0)
                assert(shift > 0.0001f); // the contact frame itself
            if (step == 12)
                assert(shift > 0.01f);
        }
    }
}

unittest // Pressing while running is refused. Moving during the wind-up cancels it in both views.
{
    import engine.client.sounds : Cue;
    foreach (running; [true, false])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        auto own = pair.windows[0];
        bool loop;
        own.listen = (const Cue[] cues) {
            foreach (cue; cues)
                if (cue.at == first && (cue.casting || !cue.sound))
                    loop = cue.casting;
        };
        pair.key(0, Key.tab);
        pair.key(0, running ? Key.q : Key.digit3);
        pair.run(6);
        assert(loop != running);
        pair.key(0, running ? Key.digit3 : Key.q);
        if (running)
            assert(!own.screen.player.cast_.active && !own.visuals.aims[0].spell);
        pair.run(6);
        assert(!loop);
        foreach (fight; pair.windows)
            assert(!fight.visuals.aims[0].spell && fight.motionOf(first)[0] == -1);
        pair.run(82);
        foreach (fight; pair.windows)
            assert(!fight.visuals.active.length && fight.motionOf(first)[0] == -1);
    }
}
