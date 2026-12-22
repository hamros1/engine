/// The living blade beside the player's own body, one on each side: flesh with an eye for each quarter of the power. All four awake is the moment for
/// a great blow. After the sword of eyes that a demon grows out of itself. Drawn by code, and every shape and number is ours.
module engine.client.blades;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : clamp, max, min;
import std.math : cos, PI, sin, sqrt;

/// What the drawing depends on, besides its place.
package struct Blade
{
    float[4] open = 0;          /// each eye, from the hilt up
    float[4] flash = 0;         /// just after it has opened
    float bare = 0;             /// how far its teeth are out
    float clock = 0;
    Vec4 colour;
    float unquiet = 1;
}

private enum Vec4 white = Vec4(0.98f, 0.90f, 0.72f, 1), pupil = Vec4(0.05f, 0.0f, 0.02f, 1);

private Vec2 unit(Vec2 v) { return v * (1 / max(1e-3f, sqrt(v.x * v.x + v.y * v.y))); }

/// Its middle line: up from the hip, out, and back over the shoulder.
private struct Spine
{
    Vec2 root, bow, tip;

    Vec2 at(float t) const { return root * ((1 - t) * (1 - t)) + bow * (2 * t * (1 - t)) + tip * (t * t); }
    Vec2 along(float t) const { return unit((bow - root) * (2 * (1 - t)) + (tip - bow) * (2 * t)); }
}

package void drawBlade(ref FlatVertex[] paint, const ref Blade blade, Vec4 box, float one, float side)
{
    const wide = box.z - box.x, high = box.w - box.y, inner = side > 0 ? box.x : box.z;
    float awake = 0;
    foreach (o; blade.open)
        awake += o / blade.open.length;
    const wild = blade.bare > 0.02f, whole = blade.open[$ - 1] > 0.9f, trembles = (wild || whole) && blade.unquiet > 0;
    const moment = drawing(41, blade.clock, trembles);
    // It breathes, and leans further out the more it has eaten.
    const breath = blade.unquiet > 0 ? sin(blade.clock * (wild ? 9 : 2.2f)) * 3 * one : 0;
    const shiver = trembles ? (chance(moment) - 0.5f) * (wild ? 7 : 3) * one * blade.unquiet : 0;
    Vec2 spot(float x, float y) { return Vec2(inner + side * (wide * x + breath * y + shiver * y), box.w - high * y); }
    const spine = Spine(spot(0.10f, 0.02f), spot(0.62f + 0.26f * awake, 0.42f), spot(0.36f, 0.94f + 0.05f * awake));

    // Half its width: a thick belly, and a long point.
    float half(float t)
    {
        const lump = 1 + 0.09f * sin(t * 23 + 1) + 0.05f * sin(t * 41);
        return (13 + 17 * sin(PI * min(1, t * 1.25f + 0.12f))) * one * lump * sqrt(max(0.0f, 1 - t * t * t)) * (0.75f + 0.25f * awake);
    }
    // Out is the edge that faces away from the body.
    Vec2 out_(float t) { const way = spine.along(t); return Vec2(-way.y, way.x) * -side * (way.y < 0 ? -1 : 1) * -1; }
    void strip(float grow, float from, float to, Vec4 colour, float start = 0)
    {
        enum pieces = 22;
        Vec2[2] edge(float t)
        {
            const h = half(t), middle = spine.at(t), away = out_(t);
            return [middle + away * (h * from - (from < 0 ? grow : -grow)), middle + away * (h * to + grow)];
        }
        auto before = edge(start);
        foreach (i; 1 .. pieces + 1)
        {
            const now = edge(start + (1 - start) * i / pieces);
            triangle(paint, before[0], before[1], now[0], colour);
            triangle(paint, now[0], before[1], now[1], colour);
            before = now;
        }
    }

    const flesh = mixed(Vec4(0.20f, 0.03f, 0.08f, 1), Vec4(0.50f, 0.04f, 0.10f, 1), wild ? 1 : 0.6f * awake);
    if (wild)
        teeth(paint, spine, &half, &out_, blade.bare, one, moment);
    strip(5.5f * one, -1, 1, black);
    strip(2.2f * one, -1, 1, mixed(paper, blade.colour, 0.35f + 0.4f * awake));
    strip(0, -1, 1, flesh);
    strip(0, 0.45f, 1, mixed(flesh, Vec4(0.95f, 0.55f, 0.50f, 1), 0.35f + 0.2f * awake), 0.05f);     // the edge catches the light
    strip(0, -1, -0.55f, mixed(flesh, black, 0.5f));
    foreach (i; 0 .. 7)         // veins, across the flesh and up
    {
        const t = 0.06f + 0.125f * i, from = spine.at(t) - out_(t) * (half(t) * 0.8f), to = spine.at(t + 0.09f) + out_(t + 0.09f) * (half(t) * 0.35f);
        stroke(paint, from, to, 3.2f * one, mixed(flesh, black, 0.65f), 0.2f);
    }
    foreach (i, o; blade.open)
    {
        const t = 0.17f + 0.2f * i;
        eye(paint, spine.at(t), spine.along(t), half(t) * (i % 2 ? 0.96f : 1.12f), o, blade.flash[i], whole, wild, one, moment + cast(uint) i * 13, blade.colour);
    }
}

/// An almond along the blade. Shut it is a seam. When all are awake the pupils are slits and the light is in them.
private void eye(ref FlatVertex[] paint, Vec2 middle, Vec2 along, float size, float open, float flash, bool whole, bool wild, float one, uint seed, Vec4 colour)
{
    const across = Vec2(-along.y, along.x), length = size * 1.05f, tall = size * 0.52f * open;
    void almond(float grow, Vec4 paintWith, float share = 1)
    {
        enum parts = 8;
        Vec2 rim(int i, float way)
        {
            const a = PI * i / parts;
            return middle - along * (cos(a) * (length * share + grow)) + across * (way * sin(a) * (tall * share + grow));
        }
        foreach (i; 0 .. parts)
        {
            triangle(paint, rim(i, 1), rim(i + 1, 1), rim(i, -1), paintWith);
            triangle(paint, rim(i, -1), rim(i + 1, 1), rim(i + 1, -1), paintWith);
        }
    }
    if (open < 0.06f)
    {
        stroke(paint, middle - along * length, middle + along * length, 4 * one, black, 0.2f);
        return;
    }
    almond(3.4f * one, black);
    almond(0, mixed(mixed(white, colour, wild ? 0.55f : 0), paper, flash));
    // It looks about, and ahead when it is awake for good.
    const look = whole ? Vec2(0, 0) : (along * (chance(seed) - 0.5f) + across * (chance(seed + 5) - 0.5f) * open) * (size * 0.35f);
    const round = size * 0.46f * min(1, open * 1.6f);
    void disc(float radius, Vec4 paintWith, float narrow = 1)
    {
        enum parts = 12;
        Vec2 rim(int i) { const a = 2 * PI * i / parts; return middle + look + along * (cos(a) * radius) + across * (sin(a) * radius * narrow); }
        foreach (i; 1 .. parts - 1)
            triangle(paint, rim(0), rim(i), rim(i + 1), paintWith);
    }
    disc(round, black);
    disc(round * 0.84f, mixed(whole ? Vec4(1, 0.72f, 0.10f, 1) : Vec4(0.86f, 0.10f, 0.12f, 1), paper, flash));
    disc(round * 0.72f, pupil, whole || wild ? 0.28f : 0.7f);
    disc(round * 0.17f, paper);
}

/// Along the outer edge, uneven and never still.
private void teeth(ref FlatVertex[] paint, const Spine spine, scope float delegate(float) half, scope Vec2 delegate(float) out_, float bare, float one, uint seed)
{
    enum count = 13;
    foreach (grow; [3.6f, 0.0f])
        foreach (i; 0 .. count)
        {
            const t = 0.07f + 0.86f * i / count, step = 0.036f;
            const far = (12 + 15 * chance(300 + i * 7) + 5 * chance(seed + i)) * one * bare;
            const a = spine.at(t - step) + out_(t - step) * (half(t - step) * 0.8f), b = spine.at(t + step) + out_(t + step) * (half(t + step) * 0.8f);
            const tip = spine.at(t + 0.02f) + out_(t) * (half(t) + far + grow * 2 * one);
            const along = spine.along(t) * (grow * one);
            triangle(paint, a - along, b + along, tip, grow > 0 ? black : paper);
        }
}
