/// What hangs in the air beside somebody: paper charms nailed to nothing that catch black fire, stones that tremble, and splinters of a mirror that fill
/// with light. After Kugisaki's nails in Jujutsu Kaisen, the rubble around Mob in Mob Psycho 100, and what comes back from Accelerator in A Certain
/// Magical Index. Drawn by code, and every shape and number is ours.
module engine.client.hanging;

import engine.client.beside;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.math : cos, PI, sin;

package void drawCharms(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    const moment = drawing(53, view.clock, view.unquiet > 0), red = Vec4(0.86f, 0.02f, 0.12f, 1), high = box.w - box.y;
    foreach (i, o; view.open)
    {
        const middle = hung(i, view.open.length, box, side, view.sways(i)), turn = side * (0.34f - 0.17f * i) + 0.05f * view.sways(i + 3);
        const down = Vec2(-sin(turn), cos(turn)), across = Vec2(down.y, -down.x), half = high * 0.125f, broad = 17.0f * one;
        Vec2 on(float x, float y) { return middle + across * (x * broad) + down * (y * half); }
        // The fire is behind the paper and before it: black, with a red edge.
        void fire(float size)
        {
            foreach (layer; 0 .. 2)
                foreach (n; 0 .. 5)
                    tongue(paint, on(-0.8f + 0.4f * n, 0.9f - 0.12f * (n % 2)), Vec2(across.x * (n - 2) * 5 * one, -half * (1.5f + chance(moment + n * 3 + cast(uint) i)) * size) , (layer ? 13 : 21) * one, moment + n * 3 + cast(uint) i, layer ? black : red);
        }
        if (o > 0.05f)
            fire(o * (view.whole ? 1.5f : 1));
        const Vec2[4] rim = [on(-1, -1), on(1, -1), on(1, 1), on(-1, 0.94f)];
        const sheet = mixed(mixed(Vec4(0.93f, 0.86f, 0.68f, 1), Vec4(0.22f, 0.05f, 0.08f, 1), 0.85f * o), paper, view.flash[i]);
        inked(paint, rim[], sheet, mixed(paper, red, o), one);
        // One brush, five words that nobody can read.
        const ink = mixed(Vec4(0.52f, 0.03f, 0.08f, 1), Vec4(1, 0.22f, 0.2f, 1), o);
        stroke(paint, on(0, -0.42f), on(0.05f, 0.82f), 5 * one, ink, 0.5f);
        foreach (n; 0 .. 4)
        {
            const y = -0.3f + 0.3f * n, tilt = 0.16f * (chance(500 + cast(uint) i * 11 + n) - 0.5f);
            stroke(paint, on(-0.62f, y + tilt), on(0.62f, y - tilt), (5.5f - n % 2 * 1.5f) * one, ink, 0.4f);
        }
        // The nail, through the head of the paper.
        const point = on(-0.9f, -0.52f), head = on(1.5f, -1.12f);
        stroke(paint, head, point, 11 * one, black, 0.2f);
        stroke(paint, head, point, 5.5f * one, mixed(Vec4(0.62f, 0.64f, 0.72f, 1), red, 0.5f * o), 0.2f);
        star(paint, head, Vec2(8, 8) * one, 7, 60, black);
        star(paint, head, Vec2(5, 5) * one, 7, 60, paper);
    }
}

package void drawStones(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    const moment = drawing(59, view.clock, view.trembles), high = box.w - box.y, force = Vec4(0.62f, 0.38f, 1, 1);
    foreach (i, o; view.open)
    {
        if (o < 0.03f)
            continue;
        const seed = 700 + cast(uint) i * 37, shaken = view.trembles ? Vec2(chance(moment + seed) - 0.5f, chance(moment + seed + 1) - 0.5f) * (7 * one * view.unquiet) : Vec2(0, 0);
        const middle = hung(i, view.open.length, box, side, view.sways(i) * 1.6f) + shaken, size = high * (0.085f + 0.035f * chance(seed)) * (0.3f + 0.7f * o);
        Vec2[8] rim;
        foreach (n, ref corner; rim)
        {
            const a = 2 * PI * n / rim.length + 0.05f * view.sways(i) + 0.3f * chance(seed + cast(uint) n);
            corner = middle + Vec2(cos(a) * 1.12f, sin(a) * 0.92f) * (size * (0.78f + 0.3f * chance(seed + 20 + cast(uint) n)));
        }
        if (view.whole || view.awake > 0.02f)
            shape(paint, rim[], force, 9 * one);
        const stone = mixed(Vec4(0.40f, 0.36f, 0.42f, 1), paper, view.flash[i]), ridge = middle + Vec2(-side * 0.1f, -0.18f) * size;
        inked(paint, rim[], stone, mixed(force, paper, 0.55f), one);
        foreach (n; 0 .. rim.length)    // faces, light above and dark below
        {
            const height = (rim[n].y + rim[(n + 1) % $].y) / 2 - middle.y;
            triangle(paint, ridge, rim[n], rim[(n + 1) % $], height < 0 ? mixed(stone, Vec4(0.86f, 0.82f, 0.86f, 1), 0.55f * chance(seed + 40 + cast(uint) n) + 0.2f) : mixed(stone, black, 0.5f * chance(seed + 40 + cast(uint) n) + 0.1f));
        }
        stroke(paint, ridge, rim[(seed + 2) % $], 3.5f * one, black, 0.2f);
        stroke(paint, ridge, rim[(seed + 5) % $], 3 * one, black, 0.2f);
        foreach (n; 0 .. 3)             // crumbs that rise with it
            star(paint, middle + Vec2((chance(seed + 50 + n) - 0.5f) * 2.6f, 1.15f + 0.35f * n + 0.1f * view.sways(i + n)) * size, Vec2(6 - n, 5 - n) * one, 5, seed + n, black);
    }
}

package void drawMirrors(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    const moment = drawing(61, view.clock, view.trembles), high = box.w - box.y, glass = Vec4(0.13f, 0.15f, 0.27f, 1), light = mixed(view.colour, Vec4(0.75f, 0.62f, 1, 1), 0.35f);
    foreach (i, o; view.open)
    {
        const seed = 900 + cast(uint) i * 41, middle = hung(i, view.open.length, box, side, view.sways(i)), turn = side * (0.5f - 0.3f * i) + 0.04f * view.sways(i + 2);
        const down = Vec2(-sin(turn), cos(turn)), across = Vec2(down.y, -down.x), tall = high * (0.155f + 0.035f * chance(seed)), broad = tall * 0.78f;
        Vec2 on(float x, float y) { return middle + across * (x * broad) + down * (y * tall); }
        const Vec2[5] rim = [on(-0.5f, -0.8f), on(0.25f, -1.1f), on(1, -0.3f), on(0.45f, 1), on(-0.95f, 0.35f)];
        if (o > 0.9f)                   // what it holds breaks out of it
            foreach (n; 0 .. 6)
            {
                const a = 2 * PI * n / 6 + chance(moment + n) * 0.5f;
                stroke(paint, middle, middle + Vec2(cos(a), sin(a)) * (tall * (1.3f + 0.5f * chance(moment + n * 3))), 9 * one, mixed(light, paper, 0.4f), 0);
            }
        inked(paint, rim[], glass, mixed(light, paper, 0.5f), one);
        // It fills from its lower end.
        if (o > 0.02f)
        {
            Vec2[5] full;
            foreach (n, ref corner; full)
                corner = rim[3] + (rim[n] - rim[3]) * o;
            shape(paint, full[], mixed(mixed(light, paper, 0.25f + 0.3f * o), paper, view.flash[i]));
        }
        // Two gleams across the glass, and the crack.
        stroke(paint, on(-0.55f, -0.1f), on(0.35f, -0.75f), 5 * one, mixed(glass, paper, 0.75f), 0.6f);
        stroke(paint, on(-0.45f, 0.18f), on(0.6f, -0.5f), 2.5f * one, mixed(glass, paper, 0.6f), 0.6f);
        const knot = on(0.1f + 0.3f * (chance(seed + 1) - 0.5f), 0.1f);
        foreach (n; [1, 3, 4])
            stroke(paint, knot, (rim[n] + rim[(n + 1) % $]) * 0.5f, 3 * one, black, 0.4f);
    }
}
