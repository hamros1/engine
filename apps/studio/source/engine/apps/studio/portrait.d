/// The player's own body, for the window of the character over a fight.
module engine.apps.studio.portrait;

import engine.apps.studio.fight : Fight;
import engine.client.view.clothing : wearing;
import engine.client.view.finishstage : wornBy;
import engine.client.view.portrait : portraitOf;
import engine.scene.frame : Frame;
import std.algorithm : max;

/// After the picture of the world: the body, and how large it is in the window. False while nobody looks at it.
bool portrait(Fight fight, out Frame frame, out uint width, out uint height)
{
    auto play = fight.play;
    auto hud = play.presentation.hud;
    const shown = hud.portrait, place = shown.place;
    width = cast(uint) max(0, place.z - place.x);
    height = cast(uint) max(0, place.w - place.y);
    if (fight.between || !width || !height)
        return false;
    auto wears = wornBy(play.presentation, play.own).wearing(shown.look, shown.colour);
    if (shown.risen < 1)
    {
        wears.rising = shown.rising;
        wears.risen = shown.risen > 0 ? shown.risen : -2;      // far below its hem, or the light at the edge would be on it
    }
    frame = portraitOf(play.presentation, play.own, shown.turn, hud.colour("panel"), float(width) / height, shown.seconds, shown.near, wears);
    return true;
}
