/// What has grown out of a living weapon stands beside it: wings of crystal, a feather for each growth, or a bud whose leaves open one by one and that
/// flowers when it is full. After the ukaku wings in Tokyo Ghoul; the bud is ours. Drawn by code, and every shape and number is ours.
module engine.client.growing;

import engine.client.beside;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.math : cos, PI, sin;

package void drawFeathers(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    const wide = box.z - box.x, high = box.w - box.y, inner = side > 0 ? box.x : box.z, moment = drawing(43, view.clock, view.trembles);
    const deep = Vec4(0.07f, 0.16f, 0.36f, 1), ice = Vec4(0.36f, 0.76f, 1, 1);
    foreach_reverse (i, o; view.open)
    {
        if (o < 0.02f)
            continue;
        const level = i / float(view.open.length - 1), shiver = view.trembles ? (chance(moment + cast(uint) i * 3) - 0.5f) * 0.05f * view.unquiet : 0;
        const root = Vec2(inner + side * wide * 0.05f, box.w - high * (0.42f + 0.16f * level));
        // Three splinters are a feather: a long one, and two that lie under it.
        foreach_reverse (n; 0 .. 3)
        {
            const angle = (80 - o * (80 - (-26 + 88 * level - 11 * n))) * PI / 180 + shiver + 0.02f * view.sways(i);
            const way = Vec2(side * cos(angle), -sin(angle)), up = Vec2(way.y, -way.x) * side;
            const length = wide * (0.62f + 0.32f * level) * (0.4f + 0.6f * o) * (1 - 0.24f * n), thick = 17 * one * (1 - 0.15f * n);
            const Vec2[5] rim = [root, root + way * (length * 0.3f) + up * thick, root + way * (length * 0.74f) + up * (thick * 0.8f), root + way * length + up * (thick * 0.9f), root + way * (length * 0.42f) - up * (thick * 0.75f)];
            const lit = mixed(mixed(deep, ice, 0.45f + 0.4f * o - 0.12f * n), paper, view.flash[i]);
            inked(paint, rim[], lit, mixed(ice, paper, 0.55f), one);
            triangle(paint, rim[0], rim[1], rim[3], mixed(lit, paper, 0.5f));               // the side that catches the light
            triangle(paint, rim[0], rim[3], rim[4], mixed(lit, deep, 0.35f));
            stroke(paint, root + way * (length * 0.1f), root + way * (length * 0.93f) + up * (thick * 0.7f), 2.6f * one, mixed(ice, paper, 0.85f), 0.2f);
        }
        if (view.trembles)              // dust off the tips
            foreach (s; 0 .. 2)
            {
                const angle = (-26 + 88 * level) * PI / 180, far = wide * (0.8f + 0.3f * chance(moment + s * 7 + cast(uint) i));
                const at = root + Vec2(side * cos(angle), -sin(angle)) * far + Vec2(0, (chance(moment + s * 5 + cast(uint) i * 9) - 0.5f) * 50 * one);
                star(paint, at, Vec2(5, 9) * one, 4, moment + s, mixed(ice, paper, 0.7f));
            }
    }
}

package void drawBud(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    const wide = box.z - box.x, high = box.w - box.y, inner = side > 0 ? box.x : box.z, moment = drawing(47, view.clock, view.trembles);
    const flesh = Vec4(0.60f, 0.10f, 0.22f, 1), pale = Vec4(1, 0.72f, 0.70f, 1), sap = Vec4(0.55f, 1, 0.66f, 1);
    float most = 0;
    foreach (o; view.open)
        most += o / view.open.length;
    const foot = Vec2(inner + side * wide * 0.04f, box.w - high * 0.1f), heart = Vec2(inner + side * wide * 0.44f, box.w - high * (0.42f + 0.01f * view.sways(0)));
    // The stalk comes from behind the hip, in three pieces.
    Vec2 before = foot;
    foreach (n; 1 .. 5)
    {
        const t = n / 4.0f, next = foot * ((1 - t) * (1 - t)) + Vec2(heart.x, foot.y) * (2 * t * (1 - t)) + heart * (t * t);
        stroke(paint, before, next, (25 - 3 * n) * one, black, 0.9f);
        stroke(paint, before, next, (16 - 2 * n) * one, mixed(flesh, black, 0.35f), 0.9f);
        before = next;
    }
    // A leaf is a bow of flesh from the heart up. Shut they all lie on each other.
    void leaf(float lean, float length, float broad, Vec4 colour, float flash)
    {
        const a = lean * PI / 180, way = Vec2(side * sin(a), -cos(a)), across = Vec2(-way.y, way.x), curl = Vec2(0, 1) * (length * 0.22f * (lean > 30 || lean < -30 ? 1 : 0));
        const Vec2[7] rim = [heart, heart + way * (length * 0.3f) + across * broad, heart + way * (length * 0.68f) + across * (broad * 0.85f), heart + way * length + curl,
            heart + way * (length * 0.68f) - across * (broad * 0.85f), heart + way * (length * 0.3f) - across * broad, heart];
        inked(paint, rim[0 .. 6], mixed(colour, paper, flash), mixed(pale, paper, 0.3f), one);
        triangle(paint, heart, rim[1], rim[2], mixed(colour, pale, 0.45f));
        foreach (vein; [-0.45f, 0, 0.45f])
            stroke(paint, heart + way * (length * 0.12f), heart + way * (length * 0.8f) + across * (broad * vein) + curl * 0.6f, 3 * one, mixed(flesh, black, 0.55f), 0.2f);
    }
    static immutable float[4] wanted = [104, -70, 58, -24];
    foreach (i, o; view.open)
        leaf(wanted[i] * o + 5 * view.sways(i) * o, high * (0.3f + 0.05f * most), (25 + 5 * o) * one, mixed(flesh, pale, 0.12f * i), view.flash[i]);
    if (!view.whole)
        return;
    // In flower: light in the middle, threads that end in drops, and pollen.
    foreach (i; 0 .. 7)
    {
        const a = (-66 + 22 * i + 6 * (chance(moment + i) - 0.5f)) * PI / 180, tip = heart + Vec2(side * sin(a), -cos(a)) * (high * (0.24f + 0.05f * (i % 2)));
        stroke(paint, heart, tip, 7 * one, black, 0.6f);
        stroke(paint, heart, tip, 3.4f * one, sap, 0.6f);
        star(paint, tip, Vec2(11, 11) * one, 6, 90 + i, black);
        star(paint, tip, Vec2(8, 8) * one, 6, 90 + i, mixed(sap, paper, 0.5f));
        if (view.trembles)
            star(paint, tip + Vec2(chance(moment + i * 7) - 0.5f, -chance(moment + i * 3)) * (60 * one), Vec2(4, 4) * one, 4, moment + i, sap);
    }
    star(paint, heart, Vec2(28, 28) * one, 9, moment, black);
    star(paint, heart, Vec2(23, 23) * one, 9, moment, sap);
    star(paint, heart, Vec2(13, 13) * one, 7, moment + 3, paper);
}
