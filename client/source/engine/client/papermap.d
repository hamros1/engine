/// The sheet of old paper that opens at a gate: hills, water, the places and the roads between them, all drawn with ink. A click on a place that is open
/// goes there. All ours.
module engine.client.papermap;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.client.seals : drawSeal, sealAt;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : PaperMark, PaperPlace, PaperView, PaperWay, SealView;
import std.algorithm : canFind, max;
import std.array : replace;
import std.math : sin;

package struct PaperMap
{
    private enum float scale = 0.68f;           /// of all that is drawn on it: it lies beside the player, who sees the gate. Ours
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), wash = Vec4(0.62f, 0.56f, 0.50f, 1), old = Vec4(0.90f, 0.83f, 0.70f, 1);

    WidgetId root;
    uint chosen;                    /// the mission of the place that was clicked, until whoever fills the view has heard it
    ubyte form;                     /// and the form of whoever waits there, from 1
    string says;                    /// the line at the foot of it
    private WidgetId line;
    private WidgetId[] places;
    private struct Wax { WidgetId root; size_t place, number; }
    private Wax[] seals;
    private string[PaperWay.max + 1] texts;
    private PaperView view;
    private bool closed;
    private size_t under = size_t.max, underSeal = size_t.max;      /// the place that the pointer is on, and the seal, by the order in which they lie there
    private float clock = 0;

    this(Ui ui)
    {
        root = ui.create("paper");
        line = ui.part(root, "line");
        static foreach (name; __traits(allMembers, PaperWay))
            texts[__traits(getMember, PaperWay, name)] = ui[ui.part(root, name)].text.idup;
    }

    bool isOpen() const
    {
        return view.places.length && !closed;
    }

    /// Until the server says something new about it.
    void close()
    {
        closed = true;
    }

    /// The number of a place, of a seal after all of those, or none for the paper itself.
    bool find(WidgetId clicked, out size_t number) const
    {
        number = size_t.max;
        foreach (i, place; places)
            if (place == clicked)
                number = i;
        foreach (i, ref seal; seals)
            if (seal.root == clicked)
                number = places.length + i;
        return number != size_t.max || clicked == root;
    }

    void press(size_t number)
    {
        ubyte wish = 1;
        if (number >= places.length && number < places.length + seals.length)
        {
            const wax = seals[number - places.length];
            const seal = sealOf(wax);
            if (!seal || !seal.open)
                return;
            wish = seal.form;
            number = wax.place;
        }
        if (number >= view.places.length || view.places[number].way != PaperWay.open)
            return;
        chosen = view.places[number].mission;
        form = wish;
        closed = true;
    }

    private const(SealView)* sealOf(Wax wax) const
    {
        if (wax.place >= view.places.length || wax.number >= view.places[wax.place].seals.length)
            return null;
        return &view.places[wax.place].seals[wax.number];
    }

    private void showSeals(Ui ui, float[2] pointer)
    {
        underSeal = size_t.max;
        foreach (i, ref place; view.places)
            foreach (k; 0 .. place.seals.length)
                if (!seals.canFind!(wax => wax.place == i && wax.number == k))
                    seals ~= Wax(ui.create("paperSeal", places[i]), i, k);
        foreach (i, wax; seals)
        {
            const seal = sealOf(wax);
            ui[wax.root].shown = isOpen && seal;
            if (!seal)
                continue;
            const at = sealAt(wax.number, view.places[wax.place].seals.length);
            ui[wax.root].offset = Vec2(at.x, -at.y) * scale;
            if (!isOpen || !ui.contains(wax.root, pointer))
                continue;
            underSeal = i;
            if (view.places[wax.place].way == PaperWay.open)
                says = seal.says;
        }
    }

    /// Of the place under the pointer. Without one: of the first to which they can go, or else of the first where they are not.
    private string lineOf(const PaperPlace[] all, size_t pointed) const
    {
        auto told = pointed;
        foreach (wanted; [true, false])
            foreach (i, ref row; all)
                if (told >= all.length && (wanted ? row.way == PaperWay.open : row.way != PaperWay.here))
                    told = i;
        return told < all.length ? texts[all[told].way].replace("{place}", all[told].title).replace("{who}", all[told].asks) : null;
    }

    void show(Ui ui, const PaperView view, float seconds, float[2] pointer)
    {
        if (view.told != this.view.told)
        {
            closed = false;
            clock = 0;
        }
        this.view = view.copy;
        clock += seconds;
        ui[root].shown = isOpen;
        while (places.length < view.places.length)
            places ~= ui.create("paperPlace", root);
        under = size_t.max;
        foreach (i, place; places)
        {
            ui[place].shown = isOpen && i < view.places.length;
            if (i >= view.places.length)
                continue;
            const row = &view.places[i];
            ui[place].offset = Vec2(row.at[0] * ui[root].size.x, -row.at[1] * ui[root].size.y);
            ui[ui.part(place, "name")].text = row.title;
            ui[ui.part(place, "name")].colour = row.way == PaperWay.open ? red : black;
            if (isOpen && ui.contains(place, pointer))
                under = i;
        }
        says = lineOf(view.places, under);
        showSeals(ui, pointer);
        ui[line].text = says;
        ui[line].colour = black;
    }

    /// At the left of the middle, and whole on the screen. Window is in pixels.
    void place(Ui ui, Vec2 window)
    {
        enum float left = -432, edge = 10;                  // units of the interface. Ours
        ui[root].offset.x = max(left, edge + ui[root].size.x / 2 - window.x / ui.unit / 2);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        const box = ui.placeOf(root), one = ui.unit * scale, wide = box.z - box.x, high = box.w - box.y;
        Vec2 at(float x, float y) { return Vec2(box.x + x * wide, box.y + y * high); }
        const sheet = Strip(box, 0, 5 * one, 311);
        sheet.draw(paint, black, 0, 1, 5 * one);
        sheet.draw(paint, old);
        sheet.tear(paint, old, 1, 14 * one);
        sheet.tear(paint, old, 0, -14 * one);
        // hills at the upper edge, and water at the lower one
        foreach (i; 0 .. 8)
        {
            const x = 0.06f + i * 0.105f, tall = 0.07f + 0.07f * chance(700 + i), foot = 0.26f + 0.03f * chance(720 + i);
            const top = at(x + 0.05f, foot - tall);
            triangle(paint, at(x, foot), top, at(x + 0.12f, foot), wash);
            stroke(paint, at(x, foot), top, 4 * one, black, 0.5f);
            stroke(paint, top, at(x + 0.12f, foot), 6 * one, black, 0.15f);
        }
        foreach (i; 0 .. 14)
        {
            const from = at(0.05f + 0.86f * chance(800 + i), 0.80f + 0.12f * chance(830 + i));
            stroke(paint, from, from + Vec2((26 + 30 * chance(850 + i)) * one, -3 * one), 3 * one, wash);
        }
        foreach (ref place; view.places)
            foreach (ref other; view.places)
                if (place.road.length && other.title == place.road)
                    road(paint, at(other.at[0], other.at[1]), at(place.at[0], place.at[1]), one, place.way == PaperWay.open ? red : black);
        foreach (i, ref place; view.places)
            mark(paint, at(place.at[0], place.at[1]), place, one * (i == under && place.way == PaperWay.open ? 1.25f : 1));
        foreach (i, wax; seals)
            if (const seal = sealOf(wax))
                drawSeal(paint, at(view.places[wax.place].at[0], view.places[wax.place].at[1]) + sealAt(wax.number, view.places[wax.place].seals.length) * one, *seal, one,
                    i == underSeal && seal.open);
    }

    /// Short strokes that sway, as a hand sets them.
    private static void road(ref FlatVertex[] paint, Vec2 from, Vec2 to, float one, Vec4 colour)
    {
        enum parts = 17;
        const way = to - from, side = Vec2(-way.y, way.x) * 0.10f;
        Vec2 on(float t) { return from + way * t + side * sin(t * 6.2831853f); }
        foreach (i; 1 .. parts - 1)
            stroke(paint, on((i + 0.15f) / parts), on((i + 0.75f) / parts), 5 * one, colour, 0.5f);
    }

    private void mark(ref FlatVertex[] paint, Vec2 middle, const ref PaperPlace place, float one) const
    {
        if (place.mark == PaperMark.village)
        {
            // a gate of red wood
            foreach (side; [-1, 1])
            {
                stroke(paint, middle + Vec2(side * 15, -20) * one, middle + Vec2(side * 18, 20) * one, 9 * one, black, 0.9f);
                stroke(paint, middle + Vec2(side * 15, -19) * one, middle + Vec2(side * 18, 18) * one, 6 * one, red, 0.9f);
            }
            stroke(paint, middle + Vec2(-29, -24) * one, middle + Vec2(29, -26) * one, 10 * one, black, 0.9f);
            stroke(paint, middle + Vec2(-20, -10) * one, middle + Vec2(20, -10) * one, 6 * one, red, 0.9f);
            return;
        }
        if (place.way == PaperWay.open)
            star(paint, middle, Vec2(34, 32) * (one * (1 + 0.08f * sin(clock * 5))), 11, 9, red);
        if (place.mark == PaperMark.wanted)
        {
            // a mask with horns
            foreach (side; [-1, 1])
            {
                stroke(paint, middle + Vec2(9 * side, -9) * one, middle + Vec2(19 * side, -29) * one, 9 * one, black, 0.1f);
                triangle(paint, middle + Vec2(0, -13) * one, middle + Vec2(17 * side, -10) * one, middle + Vec2(0, 24) * one, black);
                triangle(paint, middle + Vec2(17 * side, -10) * one, middle + Vec2(14 * side, 10) * one, middle + Vec2(0, 24) * one, black);
            }
            foreach (side; [-1, 1])
                triangle(paint, middle + Vec2(3 * side, 1) * one, middle + Vec2(13 * side, -6) * one, middle + Vec2(11 * side, 2) * one, paper);
            stroke(paint, middle + Vec2(-6, 12) * one, middle + Vec2(6, 12) * one, 3 * one, paper, 0.2f);
            return;
        }
        foreach (side; [-1, 1])
            stroke(paint, middle + Vec2(-15 * side, -15) * one, middle + Vec2(15 * side, 15) * one, 9 * one, black, 0.5f);
    }
}
