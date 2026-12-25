/// The large icon of what matters most on somebody, and the small ones for control that would last shorter now.
module engine.client.controlmarks;

import engine.client.ink : black, Strip;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : AuraView, ControlView;
import std.algorithm : clamp, min;
import std.conv : text;
import std.format : format;
import std.math : ceil;

package struct BigEffect
{
    private WidgetId root, icon, sweep, time;

    /// It fills the widget that it hangs on.
    this(Ui ui, WidgetId over)
    {
        root = ui.create("bigEffect", over);
        icon = ui.part(root, "icon");
        sweep = ui.part(root, "sweep");
        time = ui.part(root, "time");
    }

    void show(Ui ui, const ref AuraView effect)
    {
        ui[root].shown = effect.picture.length > 0;
        if (!effect.picture.length)
            return;
        ui[icon].picture = AssetId.of(effect.picture);
        ui[sweep].share = effect.total > 0 ? clamp(effect.left / effect.total, 0, 1) : 0;
        ui[time].text = effect.left < 3 ? format!"%.1f"(effect.left) : text(cast(int) ceil(effect.left));
    }
}

package struct ControlMarks
{
    private WidgetId place;
    private WidgetId[] marks;
    private uint[] spells;          /// of those that have a tooltip
    private float size;
    private float step;             /// from one to the next: to the left where a frame is mirrored

    this(WidgetId place, float size, bool leftwards = false)
    {
        step = leftwards ? -size - 3 : size + 3;
        this.place = place;
        this.size = size;
    }

    /// Colours are of the first step down, the next and none at all.
    void show(Ui ui, const ControlView[] views, const Vec4[3] colours)
    {
        while (marks.length < views.length)
        {
            marks ~= ui.create("controlMark", place);
            const last = marks[$ - 1];
            ui[last].size = Vec2(size, size);
            ui[last].offset = Vec2(step * (marks.length - 1.0f), 0);
        }
        spells.length = views.length;
        foreach (i, mark; marks)
        {
            ui[mark].shown = i < views.length;
            if (i >= views.length)
                continue;
            const view = &views[i];
            spells[i] = view.spell;
            ui[ui.part(mark, "icon")].picture = AssetId.of(view.picture);
            const sweep = ui.part(mark, "sweep"), share = ui.part(mark, "share");
            ui[sweep].shown = view.left > 0;
            ui[sweep].share = view.total > 0 ? clamp(view.left / view.total, 0, 1) : 0;
            ui[mark].scale = 1 + 0.7f * view.fresh;
            ui[share].text = view.share;
            ui[share].colour = colours[min(view.share == "0" ? 2 : view.step, 2)];
        }
    }

    /// The spell of the one that the pointer is on, or 0.
    uint under(const Ui ui, float[2] pointer) const
    {
        foreach (i, spell; spells)
            if (ui.contains(marks[i], pointer))
                return spell;
        return 0;
    }

    /// Those that are more than small pictures lie on a leaning panel of this colour.
    void drawBehind(Ui ui, ref FlatVertex[] paint, Vec4 colour) const
    {
        foreach (i, mark; marks)
            if (ui[mark].shown)
            {
                const box = ui.placeOf(mark), one = (box.w - box.y) / 20;
                const panel = Strip(box, 4 * one, 0, cast(uint) i * 41 + 7);
                panel.draw(paint, black, 0, 1, 2 * one);
                panel.draw(paint, colour, 0, 1, 1.1f * one);
            }
    }
}
