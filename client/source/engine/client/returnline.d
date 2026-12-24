/// What somebody reads who has gone too far from their duel. In the middle and small, over the fight and not in it. Ours.
module engine.client.returnline;

import engine.client.ink : paper, write;
import engine.core.math : Vec2;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : ReturnView;
import std.conv : text;
import std.math : ceil;

package void drawReturn(ref FlatVertex[] paint, const ReturnView view, Vec2 window)
{
    if (!view.there)
        return;
    const size = window.y * 0.024f, middle = Vec2(window.x / 2, window.y * 0.16f);
    write(paint, "Return to the flag", middle, size, 0, paper, 23);
    write(paint, text(cast(int) ceil(view.left)), middle + Vec2(0, size * 1.7f), size * 1.4f, 0, paper, 31);
}
