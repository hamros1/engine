/// A cast under way in the interface, and how it ends. The times are those of CastingBarFrame.lua, the look is ours: a
/// dark panel with the picture of the spell, its name and the seconds left, red and cracked when the cast is broken.
module engine.client.castbar;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, CastView;
import std.algorithm : clamp, max, min;
import std.format : format;

package struct CastBar
{
    enum State : ubyte { idle, casting, over }

    WidgetId root;
    State state;
    private WidgetId name, stopped, icon, time;
    private bool mirrored;
    private Vec4 colour;
    private float share = 1, standFrom = 0;
    private float hold = 0, shine = 0, alpha = 1;
    private bool shines;

    this(Ui ui, WidgetId root, bool mirrored)
    {
        this.root = root;
        this.mirrored = mirrored;
        name = ui.part(root, "text");
        static foreach (part; ["stopped", "icon", "time"])
            mixin(part) = ui.part(root, part);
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
        ui[time].text = "";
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
            ui[icon].picture = AssetId.of(cast_.picture);
            ui[time].text = cast_.left > 0 ? format!"%.1f"(cast_.left) : "";       // the server's word that it is over can come late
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

    /// Until it is shown again.
    void hide(Ui ui)
    {
        ui[root].shown = false;
    }

    /// The place is that of the last layout. Nothing is drawn while its owner is hidden, who says so by not asking.
    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (state == State.idle || !ui[root].shown)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y, first = paint.length;
        Strip(box, (mirrored ? -leans : leans) * (box.w - box.y)).draw(paint, black, 0, 1, 1.5f * one);
        // The picture stands before it, as wide as the bar is high.
        const place = Vec4(box.x + box.w - box.y, box.y + one, box.z - 2 * one, box.w - one);
        const broken = state == State.over && !shines;
        drawCast(paint, place, mirrored, mixed(colour, paper, shine), share, state == State.casting ? standFrom : 0, one, broken);
        foreach (ref corner; paint[first .. $])
            corner.colour.w = corner.colour.w * max(0, alpha);
    }
}

/// How far a cast has come. From a share on a step breaks it: there stands a line.
void drawCast(ref FlatVertex[] paint, Vec4 box, bool mirrored, Vec4 colour, float share, float standFrom, float one, bool broken = false)
{
    const strip = Strip(box, (mirrored ? -leans : leans) * (box.w - box.y));
    strip.draw(paint, mixed(colour, black, 0.82f));
    strip.shade(paint, mixed(colour, paper, 0.15f), mixed(colour, black, 0.3f), 0, share);
    if (share > 0 && share < 0.995f)
        strip.draw(paint, mixed(colour, paper, 0.7f), max(0, share - 2 * one / strip.width), share);
    if (standFrom > 0 && standFrom < 1)
        strip.draw(paint, paper, standFrom, standFrom + 1.5f * one / strip.width);
    if (broken)
        crack(paint, strip, max(0.1f, share), 2 * one, 57);
}
