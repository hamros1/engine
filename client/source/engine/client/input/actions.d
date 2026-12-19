/// What one input event asks for. Only movement, modifiers and plate choices persist.
module engine.client.input.actions;

import engine.client.input.controls : Controls;
import engine.client.models : PlateChoice;
import engine.core.input : InputEvent, Key, MouseButton;

struct Actions
{
    Controls controls;
    PlateChoice plates = {everyDistance: true};     // an arena
    bool shift;
    private bool control;

    bool toggle, press, next, attack, escape;
    size_t slot;

    void handle(const InputEvent event)
    {
        toggle = press = next = attack = escape = false;
        if (event.key == Key.leftControl || event.key == Key.rightControl)
            control = event.kind == InputEvent.Kind.keyDown;
        if (event.kind == InputEvent.Kind.focusLost)
            control = shift = false;
        if (control && event.key == Key.s && event.kind == InputEvent.Kind.keyDown)
        {
            toggle = true;
            return;
        }
        controls.handle(event);
        if (event.key == Key.leftShift || event.key == Key.rightShift)
            shift = event.kind == InputEvent.Kind.keyDown;
        if (event.kind != InputEvent.Kind.keyDown)
            return;
        switch (event.key)
        {
        case Key.digit1: .. case Key.equals:        // the keys 1 to 0, - and = lie side by side
            press = true;
            slot = event.key - Key.digit1;
            break;
        case Key.tab: next = true; break;
        case Key.t: attack = true; break;
        case Key.escape: escape = true; break;
        case Key.v:
            if (shift)
                plates.friends = !plates.friends;
            else
                plates.enemies = !plates.enemies;
            break;
        default: break;
        }
    }

    MouseButton click(float[2] size, out float x, out float y)
    {
        const button = controls.takeClick(x, y);
        if (!button || size[0] <= 0 || size[1] <= 0)
            return MouseButton.none;
        x = x / size[0] * 2 - 1;
        y = 1 - y / size[1] * 2;
        return button;
    }
}
