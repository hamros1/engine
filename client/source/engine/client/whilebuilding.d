/// What the player does while they build a world: what others say and ask goes on, and the body stands still.
module engine.client.whilebuilding;

import engine.client.input.bindings : Doing;
import engine.client.play : Play;
import engine.core.input : InputEvent;

/// What others say and ask goes on while one builds, and one can answer. Says whether it was that.
package bool besides(Play play, const InputEvent event)
{
    if (event.kind == InputEvent.Kind.pointer)
        play.actions.handle(event);
    if (play.presentation.hud.windows.chat.takes(event))
        return true;
    if (!play.presentation.builder.writes && play.actions.means(event, Doing.chat))
    {
        play.presentation.hud.windows.chat.open();
        return true;
    }
    return play.clicking.takes(event);           // of the interface only what is heard and asked is there
}

/// The body stays where it is, and whatever was held is let go.
package void build(Play play)
{
    play.presentation.hud.menu.builds = false;
    if (!play.presentation.builder)
        return;
    play.actions.hear(InputEvent(InputEvent.Kind.focusLost));
    play.actions.handle(InputEvent(InputEvent.Kind.focusLost));
    play.presentation.builder.open(play.presentation.displayed.camera, play.presentation.eyes);
}
