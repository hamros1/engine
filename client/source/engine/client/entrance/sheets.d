/// How the entrance looks: ink sheets with torn red titles over the place behind them, lines to write in as strips of paper, and the chosen class in broad
/// strokes. Everything is painted by code and every number here is ours.
module engine.client.entrance.sheets;

import engine.client.entrance.form : Form, Shape, Spot;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.client.titles : widthOf;
import engine.client.windowink : drawSheet;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : DrawList, FlatVertex;
import engine.ui.ui : Ui;
import std.algorithm : clamp, max, min;
import std.math : sin;

private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), warm = Vec4(1, 0.72f, 0.28f, 1), ground = Vec4(0.10f, 0.08f, 0.13f, 1);
private enum float wipes = 0.5f;        /// seconds until the ink has left the picture
private enum float strikes = 0.35f;     /// seconds until the name of a class stands there

/// What the entrance knows and the sheets show.
package struct Shown
{
    bool waits, isFault, hasClasses;
    size_t chosen;
    const(Vec4)[] colours;      /// of the classes
}

package struct Sheets
{
    private float clock = 0;
    private float since = 0;            /// that the class was chosen
    private float gone = wipes;         /// since the place behind changed
    private size_t chosen;
    private bool hadClasses;

    void advance(const Shown shown, float seconds)
    {
        clock += seconds;
        since += seconds;
        gone += seconds;
        if (shown.hasClasses != hadClasses)
            gone = since = 0;
        if (shown.chosen != chosen)
            since = 0;
        hadClasses = shown.hasClasses;
        chosen = shown.chosen;
    }

    /// Under the words of the widgets, whose places are those of the last layout.
    DrawList draw(Ui ui, Form form, DrawList list, const Shown shown)
    {
        FlatVertex[] paint;
        const one = ui.unit;
        const game = form.said("game");
        if (game.length)
            write(paint, game, middleOf(form.placeOf("game")), 84 * one, 0, paper, 11);
        if (shown.hasClasses)
        {
            drawSheet(paint, form.placeOf("choice"), form.said("choiceTitle"), one, ground, 2101);
            drawClass(paint, form, shown, one);
        }
        drawSheet(paint, form.placeOf("sheet"), form.said("title"), one, ground, 2203);
        const box = form.placeOf("sheet");
        if (shown.waits)
            drawWaiting(paint, Vec2(box.x + 56 * one, box.w - 38 * one), one);
        if (shown.isFault && form.said("message").length)
            drawFault(paint, form.placeOf("message"), one);
        foreach (ref spot; form.spots)
            drawSpot(paint, ui, spot, shown, one);

        const window = ui.placeOf(form.whole), before = paint.length;
        if (gone < wipes)
            wipe(paint, window, gone / wipes);
        list.triangles = paint;
        list.topTriangles = list.menuTriangles = before;
        list.topQuads = list.menuQuads = list.askQuads = list.quads.length;
        return list;
    }

    /// Three drops of ink, one after the other.
    private void drawWaiting(ref FlatVertex[] paint, Vec2 at, float one) const
    {
        foreach (i; 0 .. 3)
        {
            const beat = 0.55f + 0.45f * sin(clock * 4 - i * 0.9f);
            star(paint, at + Vec2(i * 34 * one, 0), Vec2(12, 12) * (one * beat), 8, drawing(31 + i, clock, true), i == 1 ? red : paper);
        }
    }

    /// The class in broad strokes in its colour, and under it a strip for the line that says what it does.
    private void drawClass(ref FlatVertex[] paint, Form form, const Shown shown, float one) const
    {
        const place = form.placeOf("className"), middle = middleOf(place), title = form.said("className"), colour = shown.colours[shown.chosen];
        const height = min(place.w - place.y, (place.z - place.x) / max(0.1f, widthOf(title)));
        const half = widthOf(title) * height / 2 + 26 * one, come = clamp(since / strikes, 0.0f, 1.0f), far = 1 - (1 - come) * (1 - come);
        // a dry brush in ink, and hairs of the colour that leave it
        const from = middle + Vec2(-half, height * 0.16f), to = middle + Vec2(-half + 2 * half * far, -height * 0.10f);
        stroke(paint, from, to, height * 1.5f, black, 0.72f);
        foreach (i; 0 .. 5)
            stroke(paint, from + (to - from) * (0.965f + 0.006f * i) + Vec2(0, height * (0.62f - 0.3f * i)),
                to + Vec2(height * (0.3f + 0.9f * chance(41 + i)) * far, height * (0.50f - 0.27f * i)), height * 0.16f, i % 2 ? colour : black, 0.1f);
        stroke(paint, middle + Vec2(-half * 0.96f, height * 0.72f), middle + Vec2((-0.96f + 1.9f * far) * half, height * 0.60f), height * 0.12f, colour, 0.15f);
        write(paint, title, middle + Vec2(0, (1 - far) * height * 0.3f), height * (1.25f - 0.25f * far), 0, colour, 61);

        const words = form.placeOf("classSays");
        const strip = Strip(Vec4(words.x - 22 * one, words.y - 8 * one, words.z + 22 * one, words.w + 8 * one), 9 * one, 2 * one, 2307);
        strip.draw(paint, black, 0, 1, 3 * one);
        strip.draw(paint, ground);
        strip.tear(paint, ground, 1, 12 * one);
        strip.draw(paint, colour, 0, 0.012f);
    }

    /// One line or button.
    private void drawSpot(ref FlatVertex[] paint, Ui ui, const Spot spot, const Shown shown, float one) const
    {
        const place = ui.placeOf(spot.root), seed = 2400 + cast(uint)(place.y / one);
        if (spot.isLine)
        {
            const strip = Strip(Vec4(place.x, place.w - 28 * one, place.z, place.w), 5 * one, 1.5f * one, seed);
            strip.draw(paint, black, 0, 1, 4 * one);
            if (spot.on)
                strip.draw(paint, warm, 0, 1, 2.5f * one);
            strip.draw(paint, spot.on || spot.lit ? paper : mixed(paper, black, 0.18f));
            return;
        }
        final switch (spot.shape)
        {
        case Shape.main:
            const strip = Strip(place, 9 * one, 2 * one, seed);
            strip.draw(paint, black, 0, 1, 4 * one);
            const tone = spot.lit ? warm : paper;
            strip.draw(paint, tone);
            strip.tear(paint, tone, 1, 14 * one);
            star(paint, Vec2(place.x + 22 * one, (place.y + place.w) / 2), Vec2(12, 12) * one, 9, seed, red);
            break;
        case Shape.plain:
            if (spot.lit)
                brushed(paint, place, red, seed, one);
            break;
        case Shape.tick:
            if (spot.lit)
                brushed(paint, place, red, seed, one);
            const middle = (place.y + place.w) / 2, box = Vec4(place.x + 8 * one, middle - 8 * one, place.x + 24 * one, middle + 8 * one);
            const strip = Strip(box, 2 * one, one, seed);
            strip.draw(paint, black, 0, 1, 3 * one);
            strip.draw(paint, paper);
            if (spot.on)
            {
                stroke(paint, Vec2(box.x + 2 * one, middle - 1 * one), Vec2(box.x + 7 * one, box.w - 2 * one), 4 * one, red, 0.8f);
                stroke(paint, Vec2(box.x + 6 * one, box.w - 2 * one), Vec2(box.z + 5 * one, box.y - 4 * one), 5 * one, red, 0.2f);
            }
            break;
        case Shape.row:
            const colour = spot.name.length > 5 && spot.name[0 .. 5] == "class" ? shown.colours[numberOf(spot.name)] : warm;
            if (spot.on)
            {
                const strip = Strip(Vec4(place.x, place.y + 2 * one, place.z, place.w - 2 * one), 7 * one, 1.5f * one, seed);
                strip.draw(paint, black, 0, 1, 3 * one);
                strip.draw(paint, colour);
                strip.tear(paint, colour, 1, 14 * one);
            }
            else if (spot.lit)
                brushed(paint, place, mixed(ground, colour, 0.45f), seed, one);
            // a dab of its colour
            stroke(paint, Vec2(place.x + 7 * one, place.w - 8 * one), Vec2(place.x + 21 * one, place.y + 7 * one), 7 * one, spot.on ? black : colour, 0.35f);
            break;
        }
        if (spot.hasKeys)       // the keyboard is here
            star(paint, Vec2(place.x - 12 * one, (place.y + place.w) / 2), Vec2(9, 9) * (one * (1 + 0.15f * sin(clock * 6))), 8, seed, warm);
    }

    /// Something has gone wrong: a torn strip in red, with a mark of its own, under the words.
    private static void drawFault(ref FlatVertex[] paint, Vec4 words, float one)
    {
        const strip = Strip(Vec4(words.x - 38 * one, words.y - 8 * one, words.z + 10 * one, words.w + 8 * one), 6 * one, 2 * one, 2503);
        strip.draw(paint, paper, 0, 1, 2.5f * one);
        strip.draw(paint, mixed(red, black, 0.35f));
        const at = Vec2(words.x - 19 * one, (words.y + words.w) / 2);
        star(paint, at, Vec2(15, 15) * one, 9, 2504, paper);
        stroke(paint, at + Vec2(1.5f, -8) * one, at + Vec2(0, 2) * one, 5 * one, red, 0.5f);
        stroke(paint, at + Vec2(-0.5f, 4.5f) * one, at + Vec2(-0.8f, 8) * one, 4.5f * one, red, 0.9f);
    }

    private static void brushed(ref FlatVertex[] paint, Vec4 place, Vec4 colour, uint seed, float one)
    {
        const strip = Strip(Vec4(place.x, place.y + 3 * one, place.z, place.w - 3 * one), 7 * one, 1.5f * one, seed);
        strip.draw(paint, colour);
        strip.tear(paint, colour, 1, 12 * one);
    }
}

private Vec2 middleOf(Vec4 place)
{
    return Vec2((place.x + place.z) / 2, (place.y + place.w) / 2);
}

/// Of a row, by the digits at the end of its name.
private size_t numberOf(string name)
{
    import std.conv : to;

    return name["class".length .. $].to!size_t;
}

private enum strokes = 7;

/// How much of the picture this stroke of the wipe has left behind it, from 0 to 1: the lower ones go later.
private float left(uint number, float share) pure nothrow @nogc @safe
{
    const own = clamp((share - number * 0.05f) / 0.7f, 0.0f, 1.0f);
    return own * own * (3 - 2 * own);
}

/// Broad strokes of ink over the whole picture, which leave it to the right. Share goes from 0, where nothing else is seen, to 1.
private void wipe(ref FlatVertex[] paint, Vec4 window, float share)
{
    const wide = window.z - window.x, high = (window.w - window.y) / strokes;
    foreach (i; 0 .. strokes)
    {
        const gone = left(i, share);
        if (gone >= 1)
            continue;
        const strip = Strip(Vec4(window.x + (wide + high * 3) * gone - high, window.y + (i - 0.12f) * high, window.z + high * 3, window.y + (i + 1.12f) * high), high * 0.5f, 0, 2600 + i);
        strip.draw(paint, black);
        strip.tear(paint, black, 0, -high * 1.8f);
    }
}

unittest // At first the ink covers every corner, and at the end there is none. The first stroke is gone at 0.7 of the time, the last at 0.3 + 0.7
{
    FlatVertex[] first, last;
    wipe(first, Vec4(0, 0, 1600, 900), 0);
    wipe(last, Vec4(0, 0, 1600, 900), 1);
    assert(!last.length && left(0, 0.7f) == 1 && left(6, 0.7f) < 1 && left(6, 1) == 1 && left(3, 0.1f) == 0);
    bool covered(Vec2 at)
    {
        float side(Vec2 a, Vec2 b) { return (b.x - a.x) * (at.y - a.y) - (b.y - a.y) * (at.x - a.x); }
        for (size_t i; i < first.length; i += 3)
        {
            const a = side(first[i].place, first[i + 1].place), b = side(first[i + 1].place, first[i + 2].place), c = side(first[i + 2].place, first[i].place);
            if (a >= 0 && b >= 0 && c >= 0 || a <= 0 && b <= 0 && c <= 0)
                return true;
        }
        return false;
    }
    foreach (x; [1, 800, 1599])
        foreach (y; [1, 128, 450, 772, 899])
            assert(covered(Vec2(x, y)));
}

unittest // a new class strikes its name anew, and only another place behind sets the ink going
{
    Sheets all;
    all.advance(Shown(false, false, false, 0), 1);
    assert(all.gone >= wipes);
    all.advance(Shown(false, false, true, 0), 0.1f);
    assert(all.gone == 0 && all.since == 0);
    all.advance(Shown(false, false, true, 0), 1);
    all.advance(Shown(false, false, true, 3), 0.1f);
    assert(all.gone >= wipes && all.since == 0);
}
