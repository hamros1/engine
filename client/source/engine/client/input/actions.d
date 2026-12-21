/// What one input event asks for. Only movement, modifiers and plate choices persist.
module engine.client.input.actions;

import engine.client.input.controls : Controls;
import engine.client.models : PlateChoice;
import engine.core.input : InputEvent, Key;

struct Actions
{
    Controls controls;
    PlateChoice plates = {everyDistance: true};     // an arena
    bool shift, control;

    bool toggle, press, next, attack, escape, directional, focus;
    size_t slot;

    void handle(const InputEvent event)
    {
        toggle = press = next = attack = escape = directional = focus = false;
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
        case Key.f: (shift ? focus : directional) = true; break;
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
}
