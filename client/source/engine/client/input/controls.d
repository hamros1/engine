/// Turns keys and mouse into what the player's unit wants and where the camera looks, as WoW does: the right button turns the unit,
/// the left one only the camera, both together run.
module engine.client.input.controls;

import engine.client.camera : FollowCamera, shortWay;
import engine.core.flags : Flags;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.control : Button;
import std.math : PI;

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
    private bool left, right, jumps;

pure nothrow @nogc @safe:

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
            if (event.button == MouseButton.left)
                left = down;
            else if (event.button == MouseButton.right)
                right = down;
            camera.look(left || right, facing);
            if (left && right)
                facing = camera.yaw(facing);        // off it runs, to where the camera looks
            break;
        case InputEvent.Kind.turn:
            camera.turn(-event.x * mouseTurn, -event.y * mouseTilt);
            if (right)
                facing = camera.yaw(facing);
            break;
        case InputEvent.Kind.wheel:
            camera.zoom(-event.y * zoomStep);
            break;
        case InputEvent.Kind.focusLost:
            held[] = false;
            left = right = false;
            camera.look(false, facing);
            break;
        default:
            break;
        }
        if (doing != before)
            camera.settle((doing & ~lookBits) != 0);
    }

    void pass(float seconds, bool inAir)
    {
        const buttons = directions;
        const moves = buttons.has(Button.forward) != buttons.has(Button.back) || buttons.has(Button.left) != buttons.has(Button.right);
        facing = shortWay(facing + turning * turnSpeed * (moves || inAir ? turnOnTheMove : 1) * seconds);
        camera.pass(seconds);
    }

    /// What to send for the next step. A jump counts once for each press.
    Flags!Button take()
    {
        auto buttons = directions;
        if (jumps)
            buttons.add(Button.jump);
        jumps = false;
        return buttons;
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
    import std.math : abs;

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
