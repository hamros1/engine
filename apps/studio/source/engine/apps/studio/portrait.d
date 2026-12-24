/// The player's own body, for the window of the character over a fight.
module engine.apps.studio.portrait;

import engine.apps.studio.fight : Fight;
import engine.client.view.portrait : portraitOf;
import engine.scene.frame : Frame;
import std.algorithm : max;

/// After the picture of the world: the body, and how large it is in the window. False while nobody looks at it.
bool portrait(Fight fight, out Frame frame, out uint width, out uint height)
{
    auto play = fight.play;
    auto hud = play.presentation.hud;
    const place = hud.portraitPlace;
    width = cast(uint) max(0, place.z - place.x);
    height = cast(uint) max(0, place.w - place.y);
    if (fight.between || !width || !height)
        return false;
    const own = &play.world.unit(play.own);
    frame = portraitOf(play.presentation, play.own, own.body_.facing, hud.windows.goods.character.turn, hud.colour("panel"), float(width) / height, hud.tried);
    return true;
}
