/// How a title looks: in plain thin letters, or in broad brushed strokes with a sign beside it and a sweep of the brush under it, so that gold is known by its
/// shape also where no colour is seen. And how names and titles stand across the screen before a round. All ours.
module engine.client.titles;

import engine.client.ink;
import engine.client.lettering : brush, chance, letterOf, stepOf, Triangle;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex, Quad;
import engine.scene.frame : AssetId;
import engine.uimodel.views : EntranceView, NameView;
import std.algorithm : clamp, max, min;

enum Vec4 quiet = Vec4(0.80f, 0.77f, 0.82f, 1), gold = Vec4(1, 0.78f, 0.26f, 1);
private enum Vec4 lit = Vec4(1, 0.94f, 0.70f, 1), deep = Vec4(0.72f, 0.44f, 0.08f, 1);
private enum float signs = 1.75f;       /// how high a sign is, in letters

float widthOf(const(char)[] what) @safe
{
    float width = 0;
    foreach (dchar code; what)
        width += stepOf(code);
    return width;
}

/// Letters of one weight and one share of ink, where 1 and 0 are those of a blow, with an edge around them. Come: how much of them is there. They rise one after the
/// other and are never pale, or one would see where their strokes overlap.
private void letters(ref FlatVertex[] paint, const(char)[] what, Vec2 place, float height, float ink, float edge, float unrest, Vec4 colour, float come, uint seed)
{
    foreach (under; [true, false])
    {
        float pen = -widthOf(what) / 2;
        foreach (i, dchar code; what)
        {
            const high = clamp((come * (what.length + 3) - i) / 3, 0.0f, 1.0f);
            if (high <= 0)
                break;
            static Triangle[] shape;            // used again, as in write
            shape.length = 0;
            shape.assumeSafeAppend;
            brush(shape, letterOf(code), under ? edge : 0, ink, unrest, seed + cast(uint) i * 131);
            const tone = under ? black : colour;
            foreach (ref one; shape)
            {
                foreach (ref corner; one)
                    corner = place + Vec2(pen + 0.1f + corner.x - (corner.y - 0.5f) * 0.2f, (corner.y - 0.5f) * high) * height;
                triangle(paint, one[0], one[1], one[2], tone);
            }
            pen += stepOf(code);
        }
    }
}

/// Its middle is the place. Come is how much of the strokes is there, from the left.
void drawTitle(ref FlatVertex[] paint, ref Quad[] pictures, const(char)[] title, bool golden, const(char)[] sign, Vec2 place, float height, uint seed, float come = 1)
{
    if (!golden)
        return letters(paint, title, place, height * 0.95f, 0.78f, 0.12f, 0, quiet, come, seed);
    const width = widthOf(title) * height, side = height * signs * min(1, come * 3);
    const middle = place + Vec2(sign.length ? side * 0.45f : 0, 0);
    // the sweep under it: one broad stroke, and hairs that leave it
    const from = middle + Vec2(-width * 0.50f, height * 0.78f), to = from + Vec2(width * 1.04f * come, -height * 0.16f);
    stroke(paint, from - Vec2(height * 0.10f, 0), to + Vec2(height * 0.2f, 0), height * 0.44f, black, 0.35f);
    stroke(paint, from, to, height * 0.24f, deep, 0.12f);
    foreach (i; 0 .. 3)
        stroke(paint, from + (to - from) * (0.52f + 0.13f * i) + Vec2(0, height * (0.10f - 0.09f * i)), to + Vec2(height * (0.25f + 0.3f * chance(seed + i)), height * (0.07f - 0.09f * i)), height * 0.07f, gold, 0.1f);
    letters(paint, title, middle, height, 1.22f, 0.10f, 0.022f, gold, come, seed);
    letters(paint, title, middle - Vec2(height * 0.02f, height * 0.05f), height, 0.34f, 0, 0.022f, lit, come, seed);
    if (sign.length)
    {
        const corner = Vec2(middle.x - width / 2 - side * 1.08f, place.y - side * 0.52f);
        Quad one = {place: Vec4(corner.x, corner.y, corner.x + side, corner.y + side), colour: Vec4(1, 1, 1, 1), picture: AssetId.of(sign.idup)};
        pictures ~= one;
    }
}

/// Before a round, for 1.5 s and gone 3 s before anybody can act.
enum float entersFrom = 4.5f, entersTo = 3;

/// How much of them is there, from 0 to 1, by the seconds that are left until the round begins.
float entering(float left) pure nothrow @nogc @safe
{
    return left <= entersTo || left >= entersFrom ? 0 : clamp(min((entersFrom - left) / 0.2f, (left - entersTo) / 0.25f), 0.0f, 1.0f);
}

/// Side by side and low on the screen, between the button for a vow and the player's own bar: whoever stands opposite is seen above them.
void drawEntrances(ref FlatVertex[] paint, ref Quad[] pictures, const EntranceView[] all, float left, Vec2 window)
{
    const come = entering(left);
    if (!all.length || come <= 0)
        return;
    const each = window.x * 0.94f / all.length, foot = window.y * 0.7985f;
    float least = window.y * 0.055f;                    // all of one size
    foreach (ref view; all)
        least = min(least, each * 0.92f / max(widthOf(view.name), widthOf(view.title) * 0.62f + 1.4f));
    foreach (i, ref view; all)
    {
        const height = least * (1 + 0.35f * (1 - come) * (left > 3.7f ? 1 : 0));
        const middle = Vec2(window.x * 0.03f + each * (i + 0.5f) + (3.75f - left) * window.x * 0.008f, foot);
        const seed = cast(uint)(view.name.length * 71 + i * 17);
        letters(paint, view.name, middle, height, view.golden ? 1.1f : 0.8f, 0.09f, 0.015f, paper, come, seed);
        if (view.title.length)
            drawTitle(paint, pictures, view.title, view.golden, view.sign, middle + Vec2(0, height * 1.02f), height * 0.60f, seed + 5, come);
    }
}

unittest // 1.5 s in all, whole after 0.2 s, and nothing is left when 3 s are left. One of them stands wholly under the button for a vow, which ends at 679, and over the bar at 800
{
    import std.math : abs;

    assert(entering(4.5f) == 0 && entering(3) == 0 && entering(0) == 0 && entering(10) == 0);
    assert(abs(entering(4.4f) - 0.5f) < 1e-4 && entering(4) == 1 && abs(entering(3.125f) - 0.5f) < 1e-4);
    FlatVertex[] paint;
    Quad[] pictures;
    drawEntrances(paint, pictures, [EntranceView("Mirel", "Taught by the Sea", true, "sign")], 4, Vec2(1600, 900));
    assert(paint.length && pictures.length == 1 && pictures[0].place.y > 679 && pictures[0].place.w < 800);
    foreach (ref corner; paint)
        assert(corner.place.y > 679 && corner.place.y < 800 && corner.place.x > 0 && corner.place.x < 1600);
}

unittest // without its colour gold is still another shape: more strokes, more ink, and a sign
{
    FlatVertex[] plain, golden;
    Quad[] none, one;
    drawTitle(plain, none, "TAUGHT", false, null, Vec2(100, 100), 20, 1);
    drawTitle(golden, one, "TAUGHT", true, "sign", Vec2(100, 100), 20, 1);
    assert(golden.length > plain.length * 5 / 4 && !none.length && one.length == 1);
    assert(one[0].place.w - one[0].place.y == 35);
}
