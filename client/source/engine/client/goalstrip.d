/// What is to be done on a mission, in the upper right corner: a black strip with its name, a red seal with its rank, and the goals on a dark ground under it,
/// so that they can be read before anything. When the mission turns out to be harder than it was said to be, the seal is set down anew. All ours.
module engine.client.goalstrip;

import engine.client.goalflame : lanternBlues;
import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : GoalLine, GoalsView;
import std.algorithm : any, min;
import std.math : PI, sin;

package struct GoalStrip
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum float stamps = 0.18f, strikes = 1.5f, blinks = 0.7f;      // seconds

    WidgetId root;
    private WidgetId title;
    private string bare, bareHint;          /// what stands there in a world of one's own where nothing has been built
    private WidgetId[4] lines;
    private GoalsView view;
    private float age = 0;                  /// of the seal
    private float blinked = blinks;         /// since the player was told that they get no further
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

    /// Where these words stand, or where the first ones do.
    Vec4 placeOf(Ui ui, string words) const
    {
        foreach (i, ref line; view.lines[0 .. min($, lines.length)])
            if (line.text == words)
                return ui.placeOf(lines[i]);
        return ui.placeOf(lines[0]);
    }

    /// Coming: words that are still on their way to it.
    void show(Ui ui, const GoalsView given, float seconds, const Vec4[3] colours, string coming = null)
    {
        const view = given.isBare ? GoalsView(bare, null, [GoalLine(bareHint)]) : given;
        if (view.rank != this.view.rank)
            age = 0;
        age += seconds;
        left -= seconds;
        blinked = given.stuck == this.view.stuck ? blinked + seconds : 0;
        const isSame = view.title == this.view.title;
        if (isSame && view.stage && view.stage != this.view.stage && this.view.lines.any!(line => !line.holds))
        {
            left = strikes;
            foreach (ref line; this.view.lines)
                line.done |= !line.holds;
        }
        const lines = isSame && left > 0 ? this.view.lines : view.lines.dup;
        this.view = GoalsView(view.title, view.rank, lines.dup, view.stage, stuck: given.stuck);
        ui[root].shown = view.title.length > 0;
        ui[title].text = view.title;
        foreach (i, line; this.lines)
        {
            const there = i < lines.length && (lines[i].done || lines[i].text != coming);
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
        const ground = Strip(Vec4(box.x + 38 * one, box.y + 34 * one, box.z, box.y + (38 + 20 * view.lines.length) * one), 4 * one, 2 * one, 73);
        if (view.lines.length)
            ground.draw(paint, Vec4(black.x, black.y, black.z, 0.86f));
        if (blinked < blinks)               // once, behind what is to be done now
            foreach (i, line; view.lines[0 .. min($, lines.length)])
                if (!line.done && !line.holds)
                {
                    const place = ui.placeOf(lines[i]), blue = lanternBlues[1];
                    Strip(Vec4(box.x + 42 * one, place.y - 2 * one, box.z - 2 * one, place.w + 2 * one), 4 * one, 2 * one, 75)
                        .draw(paint, Vec4(blue.x, blue.y, blue.z, 0.75f * sin(PI * blinked / blinks)));
                    break;
                }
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
