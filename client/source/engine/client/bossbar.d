/// The bar of a creature across the top of the screen: its name, its health with a notch where it changes, and its ring. All ours.
module engine.client.bossbar;

import engine.client.figures : figure;
import engine.client.health : Health;
import engine.client.hunted : eye;
import engine.client.ink;
import engine.client.rings : Ring;
import engine.client.stops : drawStops;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : BossView, StopView;
import std.algorithm : clamp, max;
import std.uni : toUpper;

package struct BossBar
{
    WidgetId root;
    private BossView boss;
    private Vec4 colour;
    private Health health;
    private Ring ring;
    private StopView stops;                 /// at the end of the bar

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        ui[root].shown = false;
    }

    void forget()
    {
        health = Health.init;
        ring = Ring.init;
    }

    void show(Ui ui, const ref BossView view, float seconds, Vec4 colour)
    {
        ui[root].shown = boss.there = view.there;
        if (!view.there)
            return forget();
        static foreach (part; ["unit", "name", "health", "maxHealth", "after", "form"])
            mixin("boss." ~ part ~ " = view." ~ part ~ ";");
        boss.notches = view.notches.dup;
        this.colour = colour;
        health.feel(view.unit, clamp(float(view.health) / max(1, view.maxHealth), 0, 1), seconds);
        stops = view.ring.stops.copy;
        ring.show(view.ring, seconds, false);
    }

    /// Where its foot is, in pixels. 0 while it is not there.
    float foot(Ui ui) const
    {
        return boss.there ? ui.placeOf(root).w : 0;
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (!boss.there)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y;
        health.draw(paint, box, true, colour, one, unquiet);
        const strip = Strip(box, -leans * (box.w - box.y));
        foreach (share; boss.notches)
        {
            const over = strip.at(share * strip.width, -0.45f), under = strip.at(share * strip.width, 1.45f);
            stroke(paint, over, under, 7 * one, black, 0.8f);
            stroke(paint, over, under, 3 * one, paper, 0.8f);
        }
        const inset = ring.there ? 30 * one : 0;
        write(paint, boss.name.toUpper, Vec2(box.x + inset, box.y - 13 * one), 19 * one, -1, paper, 11);
        write(paint, figure(boss.health), Vec2(box.z - 4 * one, box.y - 11 * one), 13 * one, 1, paper, 3);
        if (boss.form.length)
            write(paint, boss.form, Vec2(box.z - 4 * one, box.w + 15 * one), 13 * one, 1, Vec4(0.80f, 0.76f, 0.80f, 1), 5);
        if (boss.after.length)
        {
            eye(paint, Vec2(box.x + inset + 12 * one, box.w + 15 * one), 10 * one, 1);
            write(paint, boss.after, Vec2(box.x + inset + 30 * one, box.w + 15 * one), 14 * one, -1, paper, 7);
        }
        ring.draw(paint, Vec2(box.x - 8 * one, (box.y + box.w) / 2), 22 * one, unquiet);
        if (stops.most)
            drawStops(paint, stops, Vec2(box.z + 96 * one, (box.y + box.w) / 2), 16 * one, 0);
    }
}
