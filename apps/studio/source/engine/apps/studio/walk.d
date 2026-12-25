/// A fighter to walk around with, moved by the same rules as in the game, but alone and without a server.
module engine.apps.studio.walk;

import engine.client.view.fighter : Fighter;
import engine.apps.studio.world : Place;
import engine.client.camera : FollowCamera;
import engine.client.input.actions : Actions;
import engine.client.input.bindings : Bindings;
import engine.client.input.controls : Controls;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.motions : Motion;
import engine.client.view.thinning : Thinning;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, lerp, Mat4, normalized, Vec3;
import engine.core.time : ticksPerSecond;
import engine.formats.armour : Point;
import engine.game.control : MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.unit : Medium;
import engine.scene.frame : Camera, Frame, Instance;
import std.algorithm : clamp;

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
    private Actions actions;
    private Thinning thinning;
    private double passed = 0;      /// seconds

    this(const(Place)* place, const(Fighter)* fighter, const MovementDef rules, Vec3 start, Bindings bindings)
    {
        this.place = place;
        this.fighter = fighter;
        this.rules = rules;
        actions.bindings = bindings;
        state.body_.position = start;
        state.body_.medium = Medium.air;
        foreach (i; 0 .. 10 * ticksPerSecond)       // down to the floor
            if (state.body_.medium == Medium.air)
                predict(place.collision, rules, state, MoveInput(state.lastInput + 1));
        before = state.body_.position;
        animator = Animator(fighter.bones, &fighter.motions, 0, 1);
        controls.camera = FollowCamera(fighter.eyes, rules.bodyHeight);
        animator.hold(fighter.holds(Point.rightHand), fighter.holds(Point.leftHand));
    }

    /// The digits show attacks: they hit nobody.
    void handle(const InputEvent event)
    {
        actions.hear(event);
        actions.handle(event);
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

    ref inout(Controls) controls() inout return
    {
        return actions.controls;
    }

    void advance(float seconds)
    {
        passed += seconds;
        controls.pass(seconds, state.body_.medium == Medium.air);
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
    void show(ref Frame frame, const(Instance)[] others, float aspect)
    {
        Mat4[] matrices;
        animator.show(showing, matrices);
        frame.instances = others;
        frame.camera = controls.camera.place(place.collision, feet, controls.facing, aspect);
        frame.follows = length(frame.camera.position - (feet + Vec3(0, 0, fighter.eyes)));
        // WoW fades the body out from two yards on; until the renderer can, it goes at once
        if (frame.follows >= 1.1f)
            frame.instances ~= fighter.instances(feet, animator.hips, matrices);
        thinning.show(frame, others.length, place.bulks, passed, aspect);
    }

    private Showing showing() const
    {
        Showing unit = {velocity: state.body_.velocity, facing: controls.facing, medium: state.body_.medium};
        unit.steered = controls.steers;
        unit.turning = controls.turning;
        unit.atEase = attacks ? Motion.readyOneHand : Motion.idle;
        return unit;
    }
}

/// W, A, S and D fly, space and X rise and sink, shift is faster, the right mouse button turns.
struct Flight
{
    private bool[256] held;
    bool turns;
    private float yaw = 0, pitch = 0;       /// turned since the last frame

    void handle(const InputEvent event)
    {
        switch (event.kind)
        {
        case InputEvent.Kind.keyDown:
        case InputEvent.Kind.keyUp:
            if (event.key < held.length)
                held[event.key] = event.kind == InputEvent.Kind.keyDown;
            break;
        case InputEvent.Kind.focusLost:
            held[] = false;
            turns = false;
            break;
        case InputEvent.Kind.buttonDown:
        case InputEvent.Kind.buttonUp:
            if (event.button == MouseButton.right)
                turns = event.kind == InputEvent.Kind.buttonDown;
            break;
        case InputEvent.Kind.turn:
            yaw -= event.x * 0.0025f;
            pitch -= event.y * 0.0025f;
            break;
        default:
            break;
        }
    }

    void advance(ref Camera camera, float seconds)
    {
        float way(Key more, Key less)
        {
            return held[more] - float(held[less]);
        }
        camera.yaw += yaw;
        camera.pitch = clamp(camera.pitch + pitch, -1.55f, 1.55f);
        yaw = pitch = 0;
        const direction = camera.forward * way(Key.w, Key.s) + camera.right * way(Key.d, Key.a) + Vec3(0, 0, way(Key.space, Key.x));
        camera.position += normalized(direction) * (seconds * (held[Key.leftShift] ? 40 : 10));
    }
}
