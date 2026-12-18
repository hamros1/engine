/// A fighter to walk around with, moved by the same rules as in the game, but alone and without a server.
module engine.apps.studio.walk;

import engine.apps.studio.world : Fighter, leftHand, Place, rightHand;
import engine.client.camera : behind;
import engine.client.input.controls : Controls;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.motions : Motion;
import engine.core.input : InputEvent, Key;
import engine.core.math : lerp, Mat4, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.control : MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.unit : Medium;
import engine.scene.frame : Frame, Instance;

struct Walk
{
    private const(Place)* place;
    private const(Fighter)* fighter;
    private const MovementDef rules;
    private OwnState state;
    private Vec3 before;            /// where it was one step ago
    private Animator animator;
    private float left = 0;         /// time that did not fill a step yet
    private bool attacks;
    Controls controls;

    this(const(Place)* place, const(Fighter)* fighter, const MovementDef rules, Vec3 start)
    {
        this.place = place;
        this.fighter = fighter;
        this.rules = rules;
        state.body_.position = start;
        state.body_.medium = Medium.air;
        foreach (i; 0 .. 10 * ticksPerSecond)       // down to the floor
            if (state.body_.medium == Medium.air)
                predict(place.collision, rules, state, MoveInput(state.lastInput + 1));
        before = state.body_.position;
        animator = Animator(fighter.bones, &fighter.motions, 0, 1);
        animator.hold(fighter.holds(rightHand), fighter.holds(leftHand));
    }

    /// The digits show attacks: they hit nobody.
    void handle(const InputEvent event)
    {
        controls.handle(event);
        if (event.kind != InputEvent.Kind.keyDown)
            return;
        switch (event.key)
        {
        case Key.digit1: animator.act(Motion.strikeOneHand); break;
        case Key.digit2: animator.act(Motion.strikeOffHandDagger); break;
        case Key.digit3: animator.act(Motion.finisher); break;
        case Key.digit4: animator.act(Motion.strikeFoot); break;
        case Key.digit5: animator.act(Motion.aimAtOne); break;
        case Key.digit6: animator.act(Motion.launchAtOne); break;
        case Key.digit7: animator.stopAction(); break;
        case Key.t: attacks = !attacks; break;
        default: break;
        }
    }

    void advance(float seconds)
    {
        controls.pass(seconds);
        enum float step = 1.0f / ticksPerSecond;
        left += seconds;
        while (left >= step)
        {
            left -= step;
            before = state.body_.position;
            predict(place.collision, rules, state, MoveInput(state.lastInput + 1, controls.take, controls.facing));
        }
        animator.advance(showing, seconds);
    }

    Vec3 feet() const
    {
        return lerp(before, state.body_.position, left * ticksPerSecond);
    }

    /// Fills in the camera and adds the fighter to what stands there.
    void show(ref Frame frame, const(Instance)[] others)
    {
        Mat4[] matrices;
        animator.show(showing, matrices);
        frame.instances = others;
        if (controls.distance >= 1)
            frame.instances ~= fighter.instances(feet, animator.hips, matrices);
        frame.camera = behind(place.collision, feet, controls.yaw, controls.pitch, controls.distance);
    }

    private Showing showing() const
    {
        Showing unit = {velocity: state.body_.velocity, facing: controls.facing, medium: state.body_.medium};
        unit.atEase = attacks ? Motion.readyOneHand : Motion.idle;
        return unit;
    }
}
