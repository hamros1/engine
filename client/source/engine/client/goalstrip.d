/// What is to be done on a mission, in the upper right corner: a black strip with its name, a red seal with its rank, and the goals under it. When the
/// mission turns out to be harder than it was said to be, the seal is set down anew. All ours.
module engine.client.goalstrip;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : GoalLine, GoalsView;
import std.algorithm : any, min;

package struct GoalStrip
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum float stamps = 0.18f, strikes = 1.5f;      // seconds

    WidgetId root;
    private WidgetId title;
    private string bare, bareHint;          /// what stands there in a world of one's own where nothing has been built
    private WidgetId[4] lines;
    private GoalsView view;
    private float age = 0;                  /// of the seal
    private float left = 0;                 /// seconds for which what is done still stands there with its stroke

    this(Ui ui)
    {
        root = ui.create("goals");
        title = ui.part(root, "title");
        bare = ui[ui.part(root, "bare")].text.idup;
        bareHint = ui[ui.part(root, "bareHint")].text.idup;
        foreach (i, name; ["line1", "line2", "line3", "line4"])
            lines[i] = ui.part(root, name);
    }

    /// How far down it reaches, in units, or 0: what stands in the same corner begins there.
    float foot() const
    {
        return view.title.length ? 20 + 40 + 20 * view.lines.length + 8 : 0;
    }

    void show(Ui ui, const GoalsView given, float seconds, const Vec4[3] colours)
    {
        const view = given.isBare ? GoalsView(bare, null, [GoalLine(bareHint)]) : given;
        if (view.rank != this.view.rank)
            age = 0;
        age += seconds;
        left -= seconds;
        const isSame = view.title == this.view.title;
        if (isSame && view.stage != this.view.stage && this.view.lines.any!(line => !line.holds))
        {
            left = strikes;
            foreach (ref line; this.view.lines)
                line.done |= !line.holds;
        }
        const lines = isSame && left > 0 ? this.view.lines : view.lines.dup;
        this.view = GoalsView(view.title, view.rank, lines.dup, view.stage);
        ui[root].shown = view.title.length > 0;
        ui[title].text = view.title;
        foreach (i, line; this.lines)
        {
            const there = i < lines.length;
            ui[line].shown = there;
            if (!there)
                continue;
            ui[line].text = lines[i].text;
            ui[line].colour = colours[lines[i].done || lines[i].holds ? 2 : 0];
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
        foreach (i, line; view.lines)
            if (line.done && i < lines.length)
            {
                const place = ui.placeOf(lines[i]);
                stroke(paint, Vec2(place.x, (place.y + place.w) / 2), Vec2(place.z, (place.y + place.w) / 2 - 2 * one), 2.5f * one, red);
            }
        if (!view.rank.length)
            return;                         // nobody has said how hard it is
        const lands = 1 - min(1.0f, age / stamps), size = (21 + 34 * lands * lands) * one, middle = Vec2(box.x + 21 * one, box.y + 20 * one);
        star(paint, middle, Vec2(size, size) * 1.12f, 11, 5, black);
        star(paint, middle, Vec2(size, size), 11, 5, red);
        write(paint, view.rank, middle, size * 1.05f, 0, paper, 23);
    }
}
