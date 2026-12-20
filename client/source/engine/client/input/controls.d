/// Turns keys and mouse into what the player's unit wants and where the camera looks, as WoW does: the right button turns the unit,
/// the left one only the camera, both together run.
module engine.client.input.controls;

import engine.client.camera : FollowCamera, shortWay;
import engine.core.flags : Flags;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.control : Button;
import std.math : abs, PI;

struct Controls
{
    // WoW's: 800 steps of the mouse are half a turn, 600 are a quarter turn up or down
    private enum float mouseTurn = PI / 800, mouseTilt = PI / 2 / 600;
    private enum float turnSpeed = PI;              /// radians a second with the keys
    private enum float turnOnTheMove = 0.75f;       /// of that, while it moves or falls
    private enum float zoomStep = 1;                /// yards for a step of the wheel

    FollowCamera camera;
    float facing = 0;
    private bool[256] held;
    private bool left, right, jumps, hasPointer;
    private bool sampledTravel, releasedTravel;
    bool sampledStop;                    /// the first neutral sample after a deliberate release
    private float[2] pointer = 0, pressedAt = 0, dragged = 0;
    private double time = 0, pressedTime = 0;       /// seconds
    private MouseButton pending, clicked;

pure nothrow @nogc @safe:

    /// A cast key can arrive before take samples this press.
    bool pendingJump() const
    {
        return jumps;
    }

    /// The last travel binding went up since we sampled movement.
    bool pendingRelease() const
    {
        return releasedTravel;
    }

    float[2] pointerPosition() const
    {
        if (!hasPointer || wantsMouse)
            return [float.nan, float.nan];
        return pointer;
    }

    /// Should the pointer be hidden, and the mouse report how far it moves?
    bool wantsMouse() const
    {
        return left || right;
    }

    /// 1 when the keys turn the unit to the left, -1 to the right.
    int turning() const
    {
        return right ? 0 : held[Key.a] - held[Key.d];
    }

    /// Does the player turn the unit, with the keys or the mouse? Then its feet wait.
    bool steers() const
    {
        return right || turning != 0;
    }

    void handle(const InputEvent event)
    {
        const before = doing;
        const previous = directions;
        switch (event.kind)
        {
        case InputEvent.Kind.keyDown:
        case InputEvent.Kind.keyUp:
            const down = event.kind == InputEvent.Kind.keyDown;
            if (event.key < held.length)
                held[event.key] = down;
            jumps |= down && event.key == Key.space;
            break;
        case InputEvent.Kind.buttonDown:
        case InputEvent.Kind.buttonUp:
            const down = event.kind == InputEvent.Kind.buttonDown;
            click(event);
            if (event.button == MouseButton.left)
                left = down;
            else if (event.button == MouseButton.right)
                right = down;
            camera.look(left || right, facing);
            if (left && right)
                facing = camera.yaw(facing);        // off it runs, to where the camera looks
            break;
        case InputEvent.Kind.pointer:
            hasPointer = true;
            pointer = [event.x, event.y];
            break;
        case InputEvent.Kind.pointerLeft:
            hasPointer = false;
            break;
        case InputEvent.Kind.turn:
            dragged[0] += abs(event.x);
            dragged[1] += abs(event.y);
            camera.turn(-event.x * mouseTurn, -event.y * mouseTilt);
            if (right)
                facing = camera.yaw(facing);
            break;
        case InputEvent.Kind.wheel:
            camera.zoom(-event.y * zoomStep);
            break;
        case InputEvent.Kind.focusLost:
            hasPointer = false;
            held[] = false;
            left = right = false;
            jumps = false;
            sampledTravel = releasedTravel = sampledStop = false;
            pending = MouseButton.none;
            camera.look(false, facing);
            break;
        default:
            break;
        }
        if (directions.bits || jumps)
            releasedTravel = sampledStop = false;
        else if ((event.kind == InputEvent.Kind.keyUp || event.kind == InputEvent.Kind.buttonUp) && travels(previous))
            releasedTravel = sampledTravel;
        if (doing != before)
            camera.settle((doing & ~lookBits) != 0);
    }

    void pass(float seconds, bool inAir)
    {
        time += seconds;
        const moves = travels(directions);
        facing = shortWay(facing + turning * turnSpeed * (moves || inAir ? turnOnTheMove : 1) * seconds);
        camera.pass(seconds);
    }

    /// The button of a click on the world, once, and where in the window it went down. Holding a button to look around is no click.
    MouseButton takeClick(out float x, out float y)
    {
        const button = clicked;
        clicked = MouseButton.none;
        x = pressedAt[0];
        y = pressedAt[1];
        return button;
    }

    /// What to send for the next step. A jump counts once for each press.
    Flags!Button take()
    {
        auto buttons = directions;
        sampledStop = releasedTravel && !jumps;
        sampledTravel = travels(buttons);
        releasedTravel = false;
        if (jumps)
            buttons.add(Button.jump);
        jumps = false;
        return buttons;
    }

    /// WoW's: up to 0.2 s always, up to 0.8 s if the mouse moved less than 8 steps, and never with both buttons.
    private void click(const InputEvent event)
    {
        const button = event.button;
        if (button != MouseButton.left && button != MouseButton.right)
            return;
        if (event.kind == InputEvent.Kind.buttonDown)
        {
            const alone = !left && !right;
            pending = alone ? button : MouseButton.none;
            if (!alone)
                return;
            dragged[] = 0;
            pressedTime = time;
            pressedAt = [event.x, event.y];
            return;
        }
        if (button == MouseButton.left ? right : left)
            return;
        const held = time - pressedTime;
        const drag = held >= 0.8 || held >= 0.2 && (dragged[0] >= 8 || dragged[1] >= 8);
        if (!drag)
            clicked = pending;
        pending = MouseButton.none;
    }

    private enum uint lookBits = 3;

    /// Everything that the camera reacts to when it changes: the two mouse buttons, then the keys to move and turn.
    private uint doing() const
    {
        uint bits;
        foreach (i, on; [left, right, held[Key.w] || held[Key.up], held[Key.s] || held[Key.down], held[Key.a], held[Key.d], held[Key.q],
                held[Key.e]].staticArray)
            bits |= on << i;
        return bits;
    }

    private static bool travels(Flags!Button buttons)
    {
        return buttons.has(Button.forward) != buttons.has(Button.back) || buttons.has(Button.left) != buttons.has(Button.right);
    }

    private Flags!Button directions() const
    {
        Flags!Button buttons;
        if (held[Key.w] || held[Key.up] || left && right)
            buttons.add(Button.forward);
        if (held[Key.s] || held[Key.down])
            buttons.add(Button.back);
        if (held[Key.q] || right && held[Key.a])
            buttons.add(Button.left);
        if (held[Key.e] || right && held[Key.d])
            buttons.add(Button.right);
        return buttons;
    }
}

private import std.array : staticArray;

version (unittest)
{
    private InputEvent key(Key key, bool down)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        return event;
    }

    private InputEvent mouse(MouseButton button, bool down)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp, button: button};
        return event;
    }

    private InputEvent moved(float x)
    {
        InputEvent event = {kind: InputEvent.Kind.turn, x: x};
        return event;
    }

    private Controls fresh()
    {
        Controls controls = {camera: FollowCamera(2, 2)};
        return controls;
    }
}

unittest // A turns, slower on the move, and goes sideways while the right button is held
{
    auto controls = fresh;
    controls.handle(key(Key.a, true));
    controls.pass(0.5, false);
    assert(abs(controls.facing - PI / 2) < 1e-5 && controls.take.bits == 0 && controls.turning == 1);
    controls.handle(key(Key.w, true));
    controls.pass(0.5, false);
    assert(abs(controls.facing - PI * 0.875) < 1e-5);
    controls.handle(key(Key.w, false));
    controls.handle(mouse(MouseButton.right, true));
    controls.pass(0.5, false);
    assert(abs(controls.facing - PI * 0.875) < 1e-5 && controls.take == Flags!Button(Button.left) && controls.wantsMouse);
    controls.handle(mouse(MouseButton.left, true));
    assert(controls.take == Flags!Button(Button.left, Button.forward));
}

unittest // the left button turns only the camera. With the right one the unit follows as soon as the mouse moves
{
    auto controls = fresh;
    controls.handle(mouse(MouseButton.left, true));
    controls.handle(moved(-200));
    assert(controls.facing == 0 && abs(controls.camera.yaw(0) - PI / 4) < 1e-5);
    controls.handle(mouse(MouseButton.left, false));
    controls.handle(mouse(MouseButton.right, true));
    assert(controls.facing == 0);
    controls.handle(moved(-200));
    assert(abs(controls.facing - PI / 2) < 1e-5);
}

unittest // while the left button is held the unit turns under the camera; afterwards running brings the camera back
{
    auto controls = fresh;
    controls.handle(mouse(MouseButton.left, true));
    controls.handle(key(Key.a, true));
    controls.pass(0.5, false);
    assert(abs(controls.facing - PI / 2) < 1e-5 && controls.camera.yaw(controls.facing) == 0);
    controls.handle(key(Key.a, false));
    controls.handle(mouse(MouseButton.left, false));
    controls.pass(1, false);
    assert(abs(controls.camera.yaw(controls.facing)) < 1e-5);
    controls.handle(key(Key.w, true));
    controls.pass(0.5, false);
    assert(abs(controls.camera.yaw(controls.facing) - PI / 2) < 1e-5);
}

unittest // one jump for each press, and nothing stays held when the window loses the keyboard
{
    auto controls = fresh;
    controls.handle(key(Key.space, true));
    assert(controls.take.has(Button.jump) && !controls.take.has(Button.jump));
    controls.handle(key(Key.w, true));
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(controls.take.bits == 0);
}

unittest // Focus loss discards a jump that has not yet been sampled, even after a short tap.
{
    foreach (released; [false, true])
    {
        auto controls = fresh;
        controls.handle(key(Key.space, true));
        if (released)
            controls.handle(key(Key.space, false));
        controls.handle(InputEvent(InputEvent.Kind.focusLost));
        assert(!controls.take.has(Button.jump));
        assert(!controls.take.has(Button.jump));
    }
}

unittest // A sampled jump belongs to its input, even if the window loses focus before the next step.
{
    auto controls = fresh;
    controls.handle(key(Key.space, true));
    const sampled = controls.take;
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(sampled.has(Button.jump));
    assert(!controls.take.has(Button.jump));
}

unittest // Focus return sends no key event. Only a fresh press jumps.
{
    auto controls = fresh;
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(!controls.take.has(Button.jump));
    controls.handle(key(Key.space, true));
    assert(controls.take.has(Button.jump));
    assert(!controls.take.has(Button.jump));
}

unittest // a click is short or still, and needs one button alone
{
    MouseButton tried(float seconds, float way, bool both = false)
    {
        auto controls = fresh;
        InputEvent place = {kind: InputEvent.Kind.pointer, x: 30, y: 40};
        controls.handle(place);
        auto press = mouse(MouseButton.right, true);
        press.x = place.x;
        press.y = place.y;
        controls.handle(press);
        if (both)
        {
            controls.handle(mouse(MouseButton.left, true));
            controls.handle(mouse(MouseButton.left, false));
        }
        controls.handle(moved(way));
        controls.pass(seconds, false);
        controls.handle(mouse(MouseButton.right, false));
        float x, y;
        const button = controls.takeClick(x, y);
        assert(!button || x == 30 && y == 40);
        assert(!controls.takeClick(x, y));
        return button;
    }
    assert(tried(0.1, 50) == MouseButton.right && tried(0.5, 7) == MouseButton.right);
    assert(!tried(0.5, 8) && !tried(0.9, 0) && !tried(0.1, 0, true));
}

unittest // Focus may restore hover before or after a press. Motion and release cannot move the click.
{
    import std.math : isNaN;

    foreach (focusFirst; [false, true])
    foreach (button; [MouseButton.left, MouseButton.right])
    {
        auto controls = fresh;
        InputEvent old = {kind: InputEvent.Kind.pointer, x: 480, y: 460};
        InputEvent hover = {kind: InputEvent.Kind.pointer, x: 650, y: 170};
        InputEvent press = {kind: InputEvent.Kind.buttonDown, button: button, x: 650, y: 170};
        controls.handle(old);
        controls.handle(InputEvent(InputEvent.Kind.focusLost));
        assert(isNaN(controls.pointerPosition[0]));
        if (focusFirst)
            controls.handle(hover);
        controls.handle(press);
        assert(isNaN(controls.pointerPosition[0]));
        if (!focusFirst)
            controls.handle(hover);
        controls.handle(old);
        controls.handle(mouse(button, false));
        float x, y;
        assert(controls.takeClick(x, y) == button && x == 650 && y == 170);
        assert(!controls.takeClick(x, y));
    }
}

unittest // Release requires a sampled run and the last source of travel going up.
{
    foreach (other; [Key.up, Key.e, Key.q])
    {
        auto controls = fresh;
        controls.handle(key(Key.w, true));
        controls.handle(key(Key.w, false));
        assert(!controls.pendingRelease);
        controls.handle(key(Key.w, true));
        controls.handle(key(other, true));
        controls.take();
        controls.handle(key(Key.w, false));
        assert(!controls.pendingRelease);
        controls.handle(key(other, false));
        assert(controls.pendingRelease);
        controls.handle(key(Key.w, true));
        assert(!controls.pendingRelease);
        controls.handle(key(Key.w, false));
        controls.handle(key(Key.digit3, true));
        controls.handle(key(Key.digit3, false));
        assert(controls.pendingRelease && controls.take.bits == 0 && !controls.pendingRelease);
        assert(controls.sampledStop);
        foreach (event; [key(Key.w, true), key(Key.space, true), InputEvent(InputEvent.Kind.focusLost)])
        {
            auto changed = controls;
            changed.handle(event);
            assert(!changed.sampledStop);
        }
        controls.take();
        assert(!controls.sampledStop);
    }
}

unittest // Opposed directions are still held. Neither cancellation nor resuming travel is a release.
{
    foreach (axis; [[Key.w, Key.s], [Key.q, Key.e]])
    {
        auto controls = fresh;
        controls.handle(key(axis[0], true));
        controls.take();
        controls.handle(key(axis[1], true));
        assert(!controls.pendingRelease);
        controls.take();
        controls.handle(key(axis[1], false));
        assert(!controls.pendingRelease);
        controls.handle(key(axis[0], false));
        assert(!controls.pendingRelease);
    }
}

unittest // Turning and dragging alone do not release travel. Both-button running and mouse strafing do.
{
    foreach (turn; [Key.a, Key.d])
    {
        auto controls = fresh;
        controls.handle(key(Key.w, true));
        controls.take();
        controls.handle(mouse(MouseButton.right, true));
        controls.handle(moved(40));
        controls.handle(InputEvent(InputEvent.Kind.wheel));
        controls.handle(mouse(MouseButton.right, false));
        assert(!controls.pendingRelease);
        controls.handle(mouse(MouseButton.left, true));
        controls.handle(mouse(MouseButton.right, true));
        controls.handle(key(Key.w, false));
        assert(!controls.pendingRelease);
        controls.take();
        controls.handle(mouse(MouseButton.left, false));
        assert(controls.pendingRelease);
        controls.handle(key(turn, true));
        assert(!controls.pendingRelease);
        controls.take();
        controls.handle(mouse(MouseButton.right, false));
        assert(controls.pendingRelease && controls.turning != 0);
    }
}

unittest // Focus loss clears both the release and the sample that could arm it.
{
    auto controls = fresh;
    controls.handle(key(Key.w, true));
    controls.take();
    controls.handle(key(Key.w, false));
    assert(controls.pendingRelease);
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(!controls.pendingRelease);
    controls.handle(key(Key.w, true));
    controls.handle(key(Key.w, false));
    assert(!controls.pendingRelease);
    controls.handle(key(Key.w, true));
    controls.take();
    controls.handle(key(Key.w, false));
    assert(controls.pendingRelease);
}
