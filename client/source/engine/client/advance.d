/// What a match or a mission has given in experience: a dark strip in the middle of the upper half with a thin bar that fills, and three lines. When the bar is full the new
/// level is said across the screen, for less than two seconds: a cut runs through the dark, it opens, and the strength rises out of it. All ours, drawn by code.
module engine.client.advance;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.client.titles : widthOf;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : AdvanceView;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.string : toUpper;

package struct Advance
{
    private enum float comes = 0.4f, fills = 0.9f, stays = 6.5f, goes = 0.6f;               // seconds
    private enum float bursts = comes + fills, lasts = 1.8f, cuts = 0.13f, opens = 0.12f, shuts = 0.25f;    // the new level: when it begins, and its parts
    private enum float low = 116, tall = 140;                                               // units: with three lines, and with four
    private enum float barTop = 45, barFoot = 50, barEdge = 40;                             // units
    private enum Vec4 dark = Vec4(0.05f, 0.04f, 0.08f, 0.90f), gold = Vec4(1, 0.80f, 0.34f, 1), pale = Vec4(1, 0.95f, 0.78f, 1), deep = Vec4(0.80f, 0.42f, 0.10f, 1);

    WidgetId root;
    Vec2 window;
    private WidgetId next, why, less;
    private AdvanceView[] all;              /// the first is shown, the others wait
    private uint last;
    private float age = 0;
    private bool covered;                   /// it waits, and loses no time

    this(Ui ui)
    {
        root = ui.create("advance");
        next = ui.part(root, "next");
        why = ui.part(root, "why");
        less = ui.part(root, "less");
    }

    /// A click sends it away, but not before a new level is said.
    void press()
    {
        if (all.length && age < stays && (!all[0].reached || age >= bursts + lasts))
            age = stays;
    }

    bool isShown() const
    {
        return all.length > 0 && !covered;
    }

    void show(Ui ui, const AdvanceView view, float seconds, bool covered)
    {
        this.covered = covered || view.waits;
        if (view.title.length && view.number != last)
        {
            last = view.number;
            all ~= view;
        }
        if (isShown)
            age += seconds;
        if (all.length && age >= stays + goes)
        {
            all = all[1 .. $];
            age = 0;
        }
        ui[root].shown = isShown;
        if (!isShown)
            return;
        ui[root].alpha = light;
        ui[next].text = all[0].next;
        ui[why].text = all[0].why;
        ui[less].text = all[0].less;
        ui[root].size.y = all[0].less.length ? tall : low;
    }

    private float light() const
    {
        return clamp(min(age / comes, (stays + goes - age) / goes), 0.0f, 1.0f);
    }

    /// The share of the bar: of the old level until it is full, and then of the new one.
    private float share() const
    {
        const view = &all[0], way = clamp((age - comes) / fills, 0.0f, 1.0f), slowly = 1 - (1 - way) * (1 - way);
        if (!view.reached)
            return view.from + (view.to - view.from) * slowly;
        return age < bursts ? view.from + (1 - view.from) * slowly : view.to * clamp((age - bursts - 0.3f) / fills, 0.0f, 1.0f);
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (!isShown)
            return;
        static Vec4 faded(Vec4 colour, float share) { return Vec4(colour.x, colour.y, colour.z, colour.w * share); }
        const box = ui.placeOf(root), one = ui.unit;
        Strip(box, 0, 2 * one, 87).draw(paint, faded(dark, light));
        const bar = Strip(Vec4(box.x + barEdge * one, box.y + barTop * one, box.z - barEdge * one, box.y + barFoot * one), 0, 0, 5);
        bar.draw(paint, faded(Vec4(0.24f, 0.21f, 0.30f, 1), light));
        bar.draw(paint, faded(gold, light), 0, share);
        if (share > 0.005f && age > comes && age < comes + fills)      // where it is filling
            stroke(paint, bar.at(share * bar.width, 0.5f), bar.at(share * bar.width, 0.5f) + Vec2(0, -11 * one), 5 * one, faded(pale, light), 0.1f);
        if (light > 0.5f)                   // letters have a black edge, which would show through them
            write(paint, all[0].title.toUpper, Vec2((box.x + box.z) / 2, box.y + 22 * one), 18 * one, 0, paper, 31);
        if (all[0].reached && age >= bursts && age < bursts + lasts)
            burst(paint, text(all[0].words.toUpper), text(all[0].reached), age - bursts, unquiet);
    }

    private void burst(ref FlatVertex[] paint, string word, string number, float now, float unquiet) const
    {
        const one = window.y / 900, middle = Vec2(window.x / 2, window.y * 0.48f), half = 330 * one, high = 118 * one;
        const cut = min(1.0f, now / cuts), shut = clamp((now - lasts + shuts) / shuts, 0.0f, 1.0f);
        const open = clamp((now - cuts) / opens, 0.0f, 1.0f) * (1 - shut);
        const leans = Vec2(1, -0.05f);      // it rises to the right
        const from = middle - leans * half * 1.25f, to = middle + leans * half * 1.25f;
        // the strength that rises: long strokes from the upper edge, longest in the middle
        const drawn = drawing(41, now, unquiet > 0);
        if (open > 0)
            foreach (i; 0 .. 34)
            {
                const place = (i + 0.7f * chance(drawn + i)) / 34 * 2 - 1, near = 1 - place * place;
                const foot = middle + leans * (place * half) + Vec2(0, -high * 0.40f * near * open);
                const rises = (30 + 62 * near * (0.45f + 0.55f * chance(drawn + i * 5 + 2))) * one * open;
                stroke(paint, foot, foot + Vec2(place * 16 * one, -rises), (10 + 13 * near) * one, i % 3 ? gold : i % 2 ? deep : pale, 0);
            }
        // the dark that opens, sharp at both ends
        if (open > 0)
        {
            const up = Vec2(0, -high * 0.5f * open), edge = Vec2(0, -5 * one);
            triangle(paint, from, to, middle + (up + edge) * 1.35f, gold);
            triangle(paint, from, to, middle - (up + edge) * 1.35f, gold);
            triangle(paint, from, to, middle + up * 1.35f, black);
            triangle(paint, from, to, middle - up * 1.35f, black);
        }
        // the cut itself runs from left to right, and is left when the dark has shut
        if (open < 1)
        {
            const begins = from + (to - from) * shut * 0.8f;
            stroke(paint, begins, from + (to - from) * cut, 9 * one * (1 - 0.6f * shut), pale, 0.15f);
        }
        if (open < 1 || shut > 0)
            return;
        // set down hard
        const lands = min(1.0f, (now - cuts - opens) / 0.10f), size = 62 * one * (1 + 0.5f * (1 - lands) * (1 - lands));
        const large = size * 1.35f, gap = size * 0.35f, wide = widthOf(word) * size + gap + widthOf(number) * large;
        write(paint, word, middle + Vec2(-wide / 2, 4 * one), size, -1, paper, 33);
        write(paint, number, middle + Vec2(wide / 2, -2 * one), large, 1, gold, 57);
    }
}
