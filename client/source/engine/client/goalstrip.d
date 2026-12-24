/// What is to be done on a mission, in the upper right corner: a black strip with its name, a red seal with its rank, and the goals under it. When the
/// mission turns out to be harder than it was said to be, the seal is set down anew. All ours.
module engine.client.goalstrip;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : GoalsView;
import std.algorithm : min;

package struct GoalStrip
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum float stamps = 0.18f;      // seconds

    WidgetId root;
    private WidgetId title;
    private WidgetId[4] lines;
    private GoalsView view;
    private float age = 0;                  /// of the seal

    this(Ui ui)
    {
        root = ui.create("goals");
        title = ui.part(root, "title");
        foreach (i, name; ["line1", "line2", "line3", "line4"])
            lines[i] = ui.part(root, name);
    }

    void show(Ui ui, const GoalsView view, float seconds, const Vec4[3] colours)
    {
        if (view.rank != this.view.rank)
            age = 0;
        age += seconds;
        this.view = GoalsView(view.title, view.rank, view.lines.dup);
        ui[root].shown = view.title.length > 0;
        ui[title].text = view.title;
        foreach (i, line; lines)
        {
            const there = i < view.lines.length;
            ui[line].shown = there;
            if (!there)
                continue;
            ui[line].text = view.lines[i].text;
            ui[line].colour = colours[view.lines[i].done ? 2 : 0];
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!view.title.length)
            return;
        const box = ui.placeOf(root), one = ui.unit;
        const strip = Strip(Vec4(box.x + 30 * one, box.y + 6 * one, box.z, box.y + 34 * one), 8 * one, 3 * one, 71);
        strip.draw(paint, Vec4(black.x, black.y, black.z, 0.86f));
        strip.draw(paint, red, 0, 1, 0, 0.92f, 1);
        const lands = 1 - min(1.0f, age / stamps), size = (21 + 34 * lands * lands) * one, middle = Vec2(box.x + 21 * one, box.y + 20 * one);
        star(paint, middle, Vec2(size, size) * 1.12f, 11, 5, black);
        star(paint, middle, Vec2(size, size), 11, 5, red);
        write(paint, view.rank, middle, size * 1.05f, 0, paper, 23);
        foreach (i, line; view.lines)
            if (line.done && i < lines.length)
            {
                const place = ui.placeOf(lines[i]);
                stroke(paint, Vec2(place.x, (place.y + place.w) / 2), Vec2(place.z, (place.y + place.w) / 2 - 2 * one), 2.5f * one, red);
            }
    }
}
