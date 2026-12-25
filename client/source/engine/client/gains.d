/// What a fight has given, said once: a dark strip that comes and goes slowly in the middle of the upper half, with one line for each thing. A click sends it
/// away. The next one waits until this one is gone. All ours.
module engine.client.gains;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : GainsView;
import std.algorithm : clamp, min;
import std.conv : text;
import std.string : toUpper;

package struct Gains
{
    private enum float comes = 0.5f, stays = 9, goes = 0.8f;       // seconds
    private enum float head = 46, perLine = 24, foot = 14;          // units
    private enum Vec4 dark = Vec4(0.05f, 0.04f, 0.08f, 0.90f), red = Vec4(0.72f, 0.10f, 0.12f, 1), gold = Vec4(1, 0.80f, 0.34f, 1);

    WidgetId root;
    private WidgetId[10] lines;         /// one of each kind there is, and a second thing to wear
    private GainsView[] all;            /// the first is shown, the others wait
    private uint last;
    private float age = 0;
    private bool covered;               /// by a sheet, a question or words in the same place: it waits, and loses no time

    this(Ui ui)
    {
        root = ui.create("gains");
        foreach (i, ref line; lines)
            line = ui.part(root, text("line", i + 1));
    }

    /// There is something to say, now or as soon as nothing covers it.
    bool isBusy() const
    {
        return all.length > 0;
    }

    void press()
    {
        if (all.length && age < stays)
            age = stays;
    }

    void show(Ui ui, const GainsView view, float seconds, bool covered)
    {
        this.covered = covered;
        if (view.title.length && view.number != last)
        {
            last = view.number;
            all ~= GainsView(view.number, view.title, view.lines.dup, view.great);
        }
        if (all.length && !covered)
            age += seconds;
        if (all.length && age >= stays + goes)
        {
            all = all[1 .. $];
            age = 0;
        }
        ui[root].shown = all.length > 0 && !covered;
        if (!all.length)
            return;
        ui[root].alpha = light;
        ui[root].size.y = head + perLine * min(lines.length, all[0].lines.length) + foot;
        foreach (i, line; lines)
        {
            ui[line].shown = i < all[0].lines.length;
            if (ui[line].shown)
                ui[line].text = all[0].lines[i];
        }
    }

    private float light() const
    {
        return clamp(min(age / comes, (stays + goes - age) / goes), 0.0f, 1.0f);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!all.length || covered)
            return;
        static Vec4 faded(Vec4 colour, float share) { return Vec4(colour.x, colour.y, colour.z, colour.w * share); }
        const box = ui.placeOf(root), one = ui.unit;
        Strip(box, 0, 2 * one, 83).draw(paint, faded(dark, light));
        // one thin line runs out from the middle under the title
        const wide = (box.z - box.x) * 0.42f * clamp(age / 0.9f, 0.0f, 1.0f), middle = Vec2((box.x + box.z) / 2, box.y + 38 * one);
        foreach (side; [-1, 1])
            stroke(paint, middle, middle + Vec2(side * wide, 0), 2 * one, faded(all[0].great ? gold : red, light), 0.1f);
        if (light > 0.5f)                   // letters have a black edge, which would show through them
            write(paint, all[0].title.toUpper, Vec2(middle.x, box.y + 20 * one), 17 * one, 0, all[0].great ? gold : paper, 29);
    }
}
