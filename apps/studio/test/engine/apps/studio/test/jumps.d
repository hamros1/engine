/// Count the real transitions and the footsteps they emit, independently of render rate.
module engine.apps.studio.test.jumps;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies, sets;
import engine.assets.content : Content;
import engine.client.predict.jumps : Flight;
import engine.client.predict.moving : Mover;
import engine.client.sounds : Cue, SoundGroup;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.motions : Motion;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.time : Tick;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : ClassId, Tables;
import engine.game.mapdata : MapTables, buildCollision;
import engine.game.rules : Rules;
import engine.game.unit : Medium, UnitId;
import engine.protocol.messages : JumpResult, JumpResultKind;
import std.algorithm : count;
import std.conv : text;

private struct Transitions
{
    Motion previous;
    float elapsed = 0;
    uint takeoffs, falls, landings, markers, cues;

    void see(ref const Animator animator)
    {
        const motion = animator.baseMotion;
        const lands = motion == Motion.landStanding || motion == Motion.landRunning;
        if (previous != motion || animator.intoBase < elapsed)
        {
            takeoffs += motion == Motion.jumpUp;
            falls += motion == Motion.fall;
            landings += lands;
        }
        if (lands)
            markers += animator.steps;
        previous = motion;
        elapsed = animator.intoBase;
    }
}

unittest // Both windows. The owner gets one takeoff, the observer uses its own interpolated track.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        auto clip = &bodies.sides[0].fighter.motions.entries[Motion.landStanding].variations[0];
        const steps = clip.markers.count!(m => m.name == "step" && m.at > 0);
        foreach (loss; [false, true])
        {
            auto pair = new Pair(loss, ClassId(3), ClassId(4), 3, set, bodies.sides);
            Transitions[2] runs;
            void watch(size_t i)
            {
                pair.windows[i].listen = (const Cue[] cues) {
                    foreach (cue; cues)
                        if (cue.at == UnitId(1) && cue.group == (i == 0 ? SoundGroup.ownStep : SoundGroup.otherStep))
                            ++runs[i].cues;
                };
            }
            watch(0);
            watch(1);
            foreach (jump; 1 .. 3)
            {
                pair.key(0, Key.space);
                pair.key(0, Key.space, false);
                foreach (_; 0 .. 150)
                {
                    pair.run(1);
                    foreach (i, fight; pair.windows)
                        runs[i].see(fight.visuals.animation(UnitId(1)));
                }
                foreach (i, run; runs)
                {
                    assert(run.takeoffs + run.falls == jump && run.landings == jump, text(set, loss, i, run));
                    assert(run.markers == jump * steps && run.cues == run.markers, text(set, loss, i, run, steps));
                }
                assert(runs[0].takeoffs == jump);
            }
        }
    }
}

unittest // The result and covering snapshot arrive after provisional landing. A new press still plays.
{
    foreach (set; sets())
    {
        auto bodies = Bodies(set);
        auto fighter = bodies.sides[0].fighter;
        auto content = Content.named("../..", set);
        auto map = buildCollision(content.load!MapTables);
        auto rules = new Rules(content.load!Tables);
        auto clip = &fighter.motions.entries[Motion.landStanding].variations[0];
        const markers = clip.markers.count!(m => m.name == "step" && m.at > 0);
        foreach (late; [false, true])
        {
            auto owner = Mover(map, rules.movement, OwnState.init);
            auto animator = Animator(fighter.bones, &fighter.motions, 0, 1);
            Transitions run;
            Flight last;
            void frame()
            {
                const b = owner.state.body_;
                Showing showing = {velocity: b.velocity, medium: b.medium};
                showing.follow(owner.currentFlight, last);
                animator.advance(showing, 1.0f / 60);
                run.see(animator);
            }
            enum leap = Flags!Button(Button.jump);
            OwnState server;
            // Authority is 40 steps behind the first press. After 51 local steps
            // the predicted landing has begun but the real jump is still rising.
            foreach (uint i; 1 .. 52)
            {
                owner.step(i == 1 ? leap : Flags!Button.init, 0);
                frame();
                predict(map, rules.movement, server, MoveInput(i, i == 41 ? leap : Flags!Button.init));
                if (i == 2)
                    owner.answer(OwnState(Tick(2), 2));
            }
            assert(run.takeoffs == 1 && run.landings == 1 && owner.state.body_.medium == Medium.ground);
            server.at = Tick(51);
            auto result = JumpResult(41, 1, 1, 41, JumpResultKind.started);
            if (late)
            {
                owner.answer(server, 1, 51);
                owner.result(result);
            }
            else
            {
                owner.result(result);
                owner.answer(server, 1, 51);
            }
            assert(owner.state.body_.medium == Medium.air && owner.state.body_.velocity.z > 0);
            assert(owner.currentFlight.takeoffShown && owner.currentFlight.landingShown);
            owner.result(result);
            frame();
            foreach (_; 0 .. 120)
            {
                owner.step(Flags!Button.init, 0);
                frame();
            }
            assert(run.takeoffs == 1 && run.falls == 0 && run.landings == 1 && run.markers == markers, text(set, run));
            owner.step(leap, 0);
            frame();
            assert(run.takeoffs == 2);
            foreach (_; 0 .. 120)
            {
                owner.step(Flags!Button.init, 0);
                frame();
            }
            assert(run.landings == 2 && run.markers == 2 * markers);
        }
    }
}
