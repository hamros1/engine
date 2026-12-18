/// Turns keys and mouse into what the player's unit wants and where the camera looks, as WoW does: the right button turns the unit,
/// the left one only the camera, both together run.
module engine.client.input.controls;

import engine.core.flags : Flags;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.control : Button;
import std.algorithm : clamp, max, min;
import std.math : exp, floor, PI;

struct Controls
{
    private enum float turnSpeed = PI;              /// radians a second with the keys
    private enum float mouseTurn = 0.0035f;         /// radians for each step of the mouse
    private enum float steepest = 1.5f;
    private enum float farthest = 15, zoomStep = 1.5f;

    float facing = 0;
    float pitch = -0.3f;
    float distance = 8;
    private float aside = 0;                        /// of the camera from the facing
    private bool[256] held;
    private bool left, right, jumps;

    float yaw() const pure nothrow @nogc @safe
    {
        return facing + aside;
    }

    /// Should the pointer be hidden, and the mouse report how far it moves?
    bool wantsMouse() const pure nothrow @nogc @safe
    {
        return left || right;
    }

    void handle(const InputEvent event) pure nothrow @nogc @safe
    {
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
            if (right && down)
            {
                facing = round(yaw);                // the unit turns to where the camera looks
                aside = 0;
            }
            break;
        case InputEvent.Kind.turn:
            pitch = clamp(pitch - event.y * mouseTurn, -steepest, steepest);
            if (right)
                facing = round(facing - event.x * mouseTurn);
            else
                aside = round(aside - event.x * mouseTurn);
            break;
        case InputEvent.Kind.wheel:
            distance = clamp(distance - event.y * zoomStep, 0, farthest);
            break;
        case InputEvent.Kind.focusLost:
            held[] = false;
            left = right = false;
            break;
        default:
            break;
        }
    }

    /// Time goes by. Moving brings the camera back behind the unit, unless the player holds it.
    void pass(float seconds) pure nothrow @nogc @safe
    {
        if (!right)
            facing = round(facing + (held[Key.a] - held[Key.d]) * turnSpeed * seconds);
        const flags = directions;
        if (!left && flags.bits != 0)
            aside *= exp(-4 * seconds);
    }

    /// What to send for the next step. A jump counts once for each press.
    Flags!Button take() pure nothrow @nogc @safe
    {
        auto buttons = directions;
        if (jumps)
            buttons.add(Button.jump);
        jumps = false;
        return buttons;
    }

    private Flags!Button directions() const pure nothrow @nogc @safe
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

/// The same angle, between half a turn back and half a turn on.
private float round(float angle) pure nothrow @nogc @safe
{
    return cast(float)(angle - 2 * PI * floor(angle / (2 * PI) + 0.5));
}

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
}

unittest // A turns, and goes sideways while the right button is held
{
    import std.math : abs;

    Controls controls;
    controls.handle(key(Key.a, true));
    controls.pass(0.5);
    assert(abs(controls.facing - PI / 2) < 1e-5 && controls.take.bits == 0);
    controls.handle(mouse(MouseButton.right, true));
    controls.pass(0.5);
    assert(abs(controls.facing - PI / 2) < 1e-5 && controls.take == Flags!Button(Button.left) && controls.wantsMouse);
    controls.handle(mouse(MouseButton.left, true));
    assert(controls.take == Flags!Button(Button.left, Button.forward));
}

unittest // the left button turns only the camera; pressing the right one turns the unit to it
{
    import std.math : abs;

    Controls controls;
    controls.handle(mouse(MouseButton.left, true));
    controls.handle(moved(-100));
    assert(controls.facing == 0 && abs(controls.yaw - 0.35) < 1e-5);
    controls.handle(mouse(MouseButton.right, true));
    assert(abs(controls.facing - 0.35) < 1e-5 && abs(controls.yaw - 0.35) < 1e-5);
}

unittest // one jump for each press, and nothing stays held when the window loses the keyboard
{
    Controls controls;
    controls.handle(key(Key.space, true));
    assert(controls.take.has(Button.jump) && !controls.take.has(Button.jump));
    controls.handle(key(Key.w, true));
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(controls.take.bits == 0);
}
