/// What stands on both sides of the player's own body: fins that open as a power fills, or a blade whose eyes do, and panels that warn. After the fins of a machine that runs at
/// its limit and the meter that stops it. Drawn by code like the rest of the fight interface, and every shape and number is ours.
module engine.client.sides;

import engine.client.blades : Blade, drawBlade;
import engine.client.ink;
import engine.client.lettering : chance, stepOf;
import engine.client.looks : Looks;
import engine.core.math : Vec2, Vec4;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind;
import engine.game.unit : forever, Unit;
import engine.game.world : World;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : SidesLook, SidesView, Warning;
import std.algorithm : clamp, max, min;
import std.format : sformat;
import std.math : ceil, cos, PI, sin;

/// The warning that ends last counts.
SidesView sidesOf(const World world, const ref Unit unit, const Looks looks, float share, Vec4 colour) @safe
{
    SidesView view;
    foreach (ref row; looks.classes)
        if (row.class_ == unit.class_)
            view.look = row.sides;
    if (view.look == SidesLook.none || !unit.alive)
        return SidesView.init;
    view.share = share;
    view.colour = colour;
    view.wild = hasAura(world, unit, AuraKind.burns);
    foreach (ref aura; unit.auras)
        if (const look = looks.spell(aura.spell))
            if (look.warning != Warning.none && aura.ends != forever)
            {
                const left = (aura.ends - world.now).count / float(ticksPerSecond);
                if (left <= view.left)
                    continue;
                view.warning = look.warning;
                view.title = look.title;
                view.left = left;
                view.total = max(left, aura.length.count / float(ticksPerSecond));
            }
    return view;
}

package struct Sides
{
    enum fins = 4;                          /// on each side, one for each quarter
    private enum float turns = 14;          /// how fast a fin follows, in shares of what is left a second
    private enum float slams = 0.12f, fades = 0.25f;    /// seconds in which panels come, and in which everything goes

    WidgetId root;
    private WidgetId[2] places;
    private SidesView view;
    private float[fins] open = 0, flash = 0;
    private float clock = 0, warned = 0, going = 0;     /// going: 1 while there is a warning, and then down to 0
    private float bare = 0;                             /// the teeth of a blade

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        places = [ui.part(root, "left"), ui.part(root, "right")];
    }

    void show(const SidesView now, float seconds)
    {
        if (now.look == SidesLook.none)
        {
            view = SidesView.init;
            open[] = 0;
            flash[] = 0;
            going = bare = 0;
            return;
        }
        clock += seconds;
        const warns = now.warning != Warning.none;
        warned = warns && now.warning == view.warning ? warned + seconds : 0;
        // A warning that is over keeps its words while it goes.
        const last = view;
        view = now;
        if (warns)
            going = 1;
        else
        {
            going = max(0, going - seconds / fades);
            if (going > 0)
            {
                view.warning = last.warning;
                view.title = last.title;
                view.left = last.left;
                view.total = last.total;
                warned = 1;                     // all have landed long ago
            }
        }
        bare += ((now.wild ? 1 : 0) - bare) * min(1, seconds * turns);
        foreach (i; 0 .. fins)
        {
            const wanted = clamp(now.share * fins - i, 0, 1);
            const before = open[i];
            open[i] += (wanted - before) * min(1, seconds * turns);
            flash[i] = before < 0.9f && open[i] >= 0.9f ? 1 : max(0, flash[i] - seconds * 5);
        }
    }

    /// How far each fin is open, from the lowest up.
    float[fins] opened() const { return open; }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (view.look == SidesLook.none)
            return;
        foreach (i, place; places)
        {
            const box = ui.placeOf(place), one = (box.w - box.y) / ui[place].size.y;
            const side = i ? 1.0f : -1.0f;
            const down = view.warning == Warning.down;
            if (view.look == SidesLook.blades)
            {
                const blade = Blade(open, flash, bare, clock, view.colour, unquiet);
                drawBlade(paint, blade, box, one, side);
            }
            else if (!down)
                drawFins(paint, box, one, side, unquiet);
            if (view.warning != Warning.none)
                drawPanels(paint, box, one, side, unquiet);
        }
    }

    /// Shut, a fin lies upright along the back and cannot be seen. Open, the lowest points outward and the highest steeply up.
    private void drawFins(ref FlatVertex[] paint, Vec4 box, float one, float side, float unquiet) const
    {
        const wide = box.z - box.x, high = box.w - box.y, inner = side > 0 ? box.x : box.z;
        const hot = clamp(view.share, 0, 1), trembles = hot >= 0.75f && unquiet > 0;
        const moment = drawing(31, clock, trembles);
        foreach_reverse (i; 0 .. fins)
        {
            const o = open[i];
            if (o < 0.02f)
                continue;
            const level = i / float(fins - 1);
            const angle = (88 - o * (88 - (-8 + 58 * level))) * PI / 180;
            const shiver = trembles ? (chance(moment + i * 3) - 0.5f) * 0.05f * unquiet : 0;
            const way = Vec2(side * cos(angle + shiver), -sin(angle + shiver));
            // The roots stand in a bow around the body.
            const root = Vec2(inner + side * wide * (0.06f + 0.16f * sin(level * PI)), box.w - high * (0.14f + 0.5f * level));
            const length = wide * (0.5f + 0.38f * o) * (1 - 0.1f * level), thick = 46 * one * (0.35f + 0.65f * o);
            const tip = root + way * length, up = Vec2(way.y, -way.x) * side * thick;
            const metal = mixed(Vec4(0.17f, 0.17f, 0.24f, 1), view.colour, 0.16f * o * hot);
            const glow = mixed(mixed(metal, view.colour, o), Vec4(1, 0.93f, 0.6f, 1), max(flash[i], 0.7f * max(0, hot - 0.5f) * 2));
            plate(paint, root, way * length, up, 5.5f * one, black);
            plate(paint, root, way * length, up, 2.4f * one, mixed(paper, glow, o * hot));
            plate(paint, root, way * length, up, 0, mixed(metal, paper, flash[i]));
            // The upper half catches the light.
            triangle(paint, root + up * 0.2f, root + way * (length * 0.6f) + up * 0.5f, tip + up * 0.45f, mixed(metal, Vec4(0.55f, 0.58f, 0.72f, 1), 0.4f + 0.5f * flash[i]));
            // Slits, in which the heat is seen. They fill outward from the root.
            foreach (slit; 0 .. 3)
            {
                const low = up * (0.16f - 0.19f * slit), from = root + way * (length * (0.12f + 0.05f * slit)) + low;
                const far = length * (0.66f - 0.07f * slit);
                stroke(paint, from - way * (2 * one), from + way * (far + 3 * one) + low * 0.5f, thick * 0.2f, black, 0.6f);
                stroke(paint, from, from + way * (far * o) + low * 0.5f * o, thick * 0.15f, glow, 0.5f);
            }
            // Sparks off the tips of whatever is fully open.
            if (trembles && o > 0.95f)
                foreach (s; 0 .. 3)
                {
                    const from = tip + way * ((4 + 16 * chance(moment + i * 11 + s)) * one) + Vec2(chance(moment + s * 7 + i) - 0.5f, -chance(moment + s * 5 + i)) * (18 * one);
                    stroke(paint, from, from + way * (13 * one), 3 * one, mixed(view.colour, paper, 0.5f), 0.1f);
                }
        }
    }

    /// A blade: narrow at the root, widest at six tenths, and cut to a point that sweeps up. Up is as long as it is wide, and grow makes it larger on every side.
    private static void plate(ref FlatVertex[] paint, Vec2 root, Vec2 along, Vec2 up, float grow, Vec4 colour)
    {
        import std.math : sqrt;

        Vec2 unit(Vec2 v) { return v * (1 / max(1e-3f, sqrt(v.x * v.x + v.y * v.y))); }
        const a = unit(along) * grow, u = unit(up) * grow;
        const Vec2[5] rim = [root + up * 0.24f - a + u, root + along * 0.6f + up * 0.5f + u, root + along + up * 0.5f + a * 2 + u,
            root + along * 0.72f - up * 0.5f + a - u, root - up * 0.24f - a - u];
        foreach (i; 1 .. 4)
            triangle(paint, rim[0], rim[i], rim[i + 1], colour);
    }

    /// Three panels strike in from outside: a striped one, the word, and the seconds. While the alarm lasts they pulse twice a second.
    private void drawPanels(ref FlatVertex[] paint, Vec4 box, float one, float side, float unquiet) const
    {
        const down = view.warning == Warning.down, high = box.w - box.y;
        const beat = down || unquiet <= 0 ? 0 : 0.5f + 0.5f * sin(warned * 4 * PI);
        const red = down ? Vec4(0.30f, 0.09f, 0.11f, 1) : mixed(Vec4(0.90f, 0.05f, 0.08f, 1), black, 0.35f * beat);
        const ink = down ? mixed(paper, black, 0.35f) : paper;
        char[4] digits;
        const seconds = sformat(digits[], "%d", clamp(cast(int) ceil(view.left), 0, 999));
        Vec4 seen(Vec4 colour) { colour.w *= going; return colour; }
        foreach (row; 0 .. 3)
        {
            const lands = clamp((warned - row * 0.05f) / slams, 0, 1);
            if (lands <= 0)
                continue;
            const away = side * (1 - lands) * 160 * one + side * (row == 1 ? 0 : 14) * one;
            const top = box.y + high * (row == 0 ? 0.08f : row == 1 ? 0.24f : 0.56f), tall = high * (row == 1 ? 0.27f : row == 2 ? 0.2f : 0.11f);
            const strip = Strip(Vec4(box.x + away, top, box.z + away, top + tall), -side * tall * 0.3f, 2 * one, 400 + row * 17);
            strip.draw(paint, seen(black), 0, 1, 5 * one);
            strip.draw(paint, seen(ink), 0, 1, 1.8f * one);
            strip.draw(paint, seen(red));
            const middle = strip.at(strip.width / 2, 0.5f);
            if (row == 0)
                foreach (n; 0 .. 7)
                {
                    const left = strip.width * n / 7 + 3 * one;
                    stroke(paint, strip.at(left, 1), strip.at(left + strip.width * 0.09f, 0), 9 * one, seen(black), 1);
                }
            else if (row == 1)
                writeWithin(paint, view.title, middle, tall * 0.62f, strip.width * 0.86f, seen(ink));
            else if (down)
                crack(paint, strip, 0.5f, 5 * one, 77, seen(black));
            else
                writeWithin(paint, seconds, middle, tall * 0.78f, strip.width, seen(ink));
            if (down && row == 1)
                crack(paint, strip, side > 0 ? 0.7f : 0.3f, 4 * one, 51, seen(black));
        }
    }

    private static void writeWithin(ref FlatVertex[] paint, const(char)[] what, Vec2 middle, float height, float most, Vec4 colour)
    {
        float width = 0;
        foreach (dchar code; what)
            width += stepOf(code);
        write(paint, what, middle, min(height, most / width), 0, colour, 19);
    }
}

unittest // Six tenths of four fins are two whole ones and 0.4 of the third. Another class has none
{
    import std.math : abs;

    Sides sides;
    foreach (_; 0 .. 200)
        sides.show(SidesView(SidesLook.fins, 0.6f), 0.02f);
    const open = sides.opened;
    assert(abs(open[0] - 1) < 1e-3 && abs(open[1] - 1) < 1e-3 && abs(open[2] - 0.4f) < 1e-3 && open[3] == 0);
    sides.show(SidesView.init, 0.02f);
    assert(sides.opened == [0f, 0, 0, 0]);
}

unittest // A warning that is over is gone after a quarter of a second, and keeps its word until then
{
    Sides sides;
    sides.show(SidesView(SidesLook.fins, 1, Vec4.init, false, Warning.alarm, "STOP", 2, 2), 0.02f);
    assert(sides.view.warning == Warning.alarm && sides.going == 1);
    sides.show(SidesView(SidesLook.fins, 0), 0.125f);
    assert(sides.view.title == "STOP" && sides.going == 0.5f);
    sides.show(SidesView(SidesLook.fins, 0), 0.13f);
    assert(sides.view.warning == Warning.none && sides.going == 0);
}
