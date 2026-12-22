/// A cast under way in the interface, and how it ends. The times are those of CastingBarFrame.lua.
module engine.client.castbar;

import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, CastView;
import std.algorithm : clamp, max, min;

package struct CastBar
{
    enum State : ubyte { idle, casting, over }

    WidgetId root;
    State state;
    private WidgetId bar, name, stopped, icon, spark, flash, mark;
    private float hold = 0, shine = 0, alpha = 1;
    private bool shines;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        bar = ui.part(root, "bar");
        name = ui.part(root, "text");
        static foreach (part; ["stopped", "icon", "spark", "flash", "mark"])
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
        ui[bar].share = 1;
        ui[bar].colour = colour;
        ui[spark].shown = ui[mark].shown = false;
        ui[name].shown = shines;
        ui[stopped].shown = !shines;
    }

    void show(Ui ui, const ref CastView cast_, float seconds, Vec4 colour)
    {
        if (cast_.active)
        {
            state = State.casting;
            const share = cast_.total > 0 ? clamp(cast_.done / cast_.total, 0, 1) : 1;
            ui[bar].share = share;
            ui[bar].colour = colour;
            ui[name].text = cast_.name;
            ui[icon].picture = AssetId.of(cast_.picture);
            ui[spark].offset = Vec2(share * ui[root].size.x, 2);
            ui[spark].shown = ui[name].shown = true;
            ui[stopped].shown = false;
            ui[mark].shown = cast_.standFrom > 0 && cast_.standFrom < 1;
            ui[mark].offset = Vec2(cast_.standFrom * ui[root].size.x, 0);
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
        ui[flash].alpha = shine;
    }
}
