/// A cast under way in the interface, and how it ends. The times are those of CastingBarFrame.lua, the look is ours: a strip of ink that snaps when
/// the cast is broken.
module engine.client.castbar;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, CastView;
import std.algorithm : clamp, max, min;

package struct CastBar
{
    enum State : ubyte { idle, casting, over }

    WidgetId root;
    State state;
    private WidgetId name, stopped;
    private Vec4 colour;
    private float share = 1, standFrom = 0;
    private float hold = 0, shine = 0, alpha = 1;
    private bool shines;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        name = ui.part(root, "text");
        stopped = ui.part(root, "stopped");
    }

    /// Green and a flash, or red for a second. Then it fades.
    void end(Ui ui, CastEnd how, Vec4 colour)
    {
        if (state != State.casting)
            return;
        state = State.over;
        shines = how == CastEnd.launched;
        hold = shines ? 0 : 1;
        shine = 0;
        alpha = 1;
        if (shines)
            share = 1;
        this.colour = colour;
        ui[name].shown = shines;
        ui[stopped].shown = !shines;
    }

    void show(Ui ui, const ref CastView cast_, float seconds, Vec4 colour)
    {
        if (cast_.active)
        {
            state = State.casting;
            share = cast_.total > 0 ? clamp(cast_.done / cast_.total, 0, 1) : 1;
            standFrom = cast_.standFrom;
            this.colour = colour;
            ui[name].text = cast_.name;
            ui[name].shown = true;
            ui[stopped].shown = false;
            shine = 0;
            alpha = 1;
        }
        else if (state == State.casting)
            state = State.idle;
        else if (state == State.over)
        {
            // WoW counts in frames, a fifth and a twentieth in each; this is the same at 60 a second
            if (hold > 0)
                hold -= seconds;
            else if (shines && shine < 1)
                shine = min(1, shine + 12 * seconds);
            else
                alpha -= 3 * seconds;
            if (alpha <= 0)
                state = State.idle;
        }
        ui[root].shown = state != State.idle;
        ui[root].alpha = max(0, alpha);
    }

    /// The place is that of the last layout. Nothing is drawn while its owner is hidden, who says so by not asking.
    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (state == State.idle)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y, first = paint.length;
        const strip = Strip(box, 0.6f * (box.w - box.y), 1.5f * one, 57);
        if (state == State.over && !shines)
        {
            // Snapped where it was: the two halves fall apart.
            const apart = 5 * one * min(1, (1 - hold) * 8 + 0.3f);
            foreach (half; 0 .. 2)
            {
                const by = Vec2(half ? apart : -apart, half ? apart : 0);
                const piece = Strip(Vec4(box.x + by.x, box.y + by.y, box.z + by.x, box.w + by.y), strip.slant, 3 * one, 57);
                const from = half ? share : 0, to = half ? 1 : share;
                piece.draw(paint, black, from, to, 2.5f * one);
                piece.draw(paint, half ? mixed(colour, black, 0.7f) : colour, from, to);
                piece.tear(paint, half ? mixed(colour, black, 0.7f) : colour, share, (half ? -8 : 8) * one);
            }
        }
        else
        {
            strip.draw(paint, black, 0, 1, 3 * one);
            strip.draw(paint, paper, 0, 1, 1.2f * one);
            strip.draw(paint, mixed(colour, black, 0.82f));
            const lit = mixed(colour, paper, shine);
            strip.draw(paint, lit, 0, share);
            strip.draw(paint, mixed(lit, paper, 0.4f), 0, share, 0, 0.12f, 0.28f);
            if (state == State.casting && share < 0.97f)
                strip.tear(paint, lit, share, 9 * one);
            // From here on a step breaks the cast.
            if (state == State.casting && standFrom > 0 && standFrom < 1)
                strip.draw(paint, paper, standFrom, standFrom + 2 * one / strip.width);
        }
        foreach (ref corner; paint[first .. $])
            corner.colour.w = corner.colour.w * max(0, alpha);
    }
}
