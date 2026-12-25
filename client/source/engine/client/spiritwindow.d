/// The window of the spirits and their vow: a body with six sockets, the points as beads, and every spirit by its kind. Whatever the pointer is on says in two
/// lines what it gives and what it takes. Nothing changes until it is confirmed. Ours.
module engine.client.spiritwindow;

import engine.client.ink;
import engine.client.leaves;
import engine.core.math : Vec2, Vec4;
import engine.game.spirits : SetFailure;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.spirits;
import std.algorithm : canFind, countUntil, filter, max, min;
import std.array : array, replace;
import std.conv : text;
import std.math : cos, PI, sin;

final class SpiritWindow
{
    /// What of it can be pressed besides the cards, which count from 0. Anything else of it is size_t.max.
    enum size_t leaf = 1000, ground = 1010, confirm = 1020, socket = 1100;
    private enum Vec2 body_ = Vec2(14, 48), bodySize = Vec2(170, 306);     // from the upper left corner of the window. Ours, as every place here
    private enum Vec2 cells = Vec2(254, 48), cell = Vec2(75, 57);
    private enum float vowsAt = 338, vowWide = 41;
    private static immutable Vec2[sockets] places = [Vec2(0.5f, 0.09f), Vec2(0.5f, 0.32f), Vec2(0.86f, 0.52f), Vec2(0.5f, 0.53f), Vec2(0.33f, 0.73f), Vec2(0.70f, 0.93f)];     // head, body, hands, waist, legs, feet
    bool isOpen;
    size_t onGround;                        /// for which of the two one chooses
    Standing delegate(size_t ground, const uint[] choice) check;
    uint[] delegate(const uint[] choice, uint which) toggle;
    void delegate(size_t ground, const uint[] choice) choose;
    package WidgetId root;
    private WidgetId button;
    private Leaves leaves, grounds;
    private WidgetId[] cards, kinds;
    private WidgetId[sockets] holes;
    private const(SpiritCard)[] all;
    private const(uint)[][2] trial, given;
    private bool filled;
    private uint about;                     /// the talent that the lines at the foot are about
    private Standing now;
    private bool closed;
    private string[string] wording;
    private Vec4[4] sheets;
    private Vec4[CardKind.max + 1] tones;

    this(Ui ui)
    {
        root = ui.create("spirits");
        button = ui.create("spiritConfirm", root);
        leaves = Leaves(ui, root, 12, ["nature", "spirits"]);
        grounds = Leaves(ui, root, 516, ["matches", "missions"]);
        foreach (ref hole; holes)
            hole = ui.create("spiritSocket", root);
        sheets = sheetColours(ui, root);
        foreach (part; ["free", "one", "freeNone", "over", "next", "yours", "same", "confirm", "empty", "closed", "full", "notOneKind", "tooDear", "cost", "pays"])
            wording[part] = ui[ui.part(root, part)].text.idup;
        foreach (i, name; ["attack", "defence", "control", "movement", "borrowed", "vow"])
        {
            kinds ~= ui.create("spiritKind", root);
            const label = ui.part(kinds[i], "line"), word = ui.part(kinds[i], name);
            ui[label].text = ui[word].text;
            tones[i] = ui[label].colour = ui[word].colour;
        }
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        filled = false;
        about = 0;
    }

    bool find(WidgetId clicked, out size_t number) const
    {
        size_t which;
        number = size_t.max;
        if (clicked == button)
            number = confirm;
        else if (leaves.find(clicked, which))
            number = leaf + which;
        else if (grounds.find(clicked, which))
            number = ground + which;
        else if (const at = holes[].countUntil(clicked) + 1)
            number = socket + at - 1;
        else if (const at = cards.countUntil(clicked) + 1)
            number = at - 1;
        return number != size_t.max || clicked == root;
    }

    void press(size_t number)
    {
        if (number == confirm)
        {
            if (!closed && !now.failure && !same(trial[onGround], given[onGround]) && choose)
                choose(onGround, trial[onGround]);
        }
        else if (number >= socket && number < socket + sockets)
        {
            const worn = spirits;
            if (number - socket < worn.length)
                trial[onGround] = toggle(trial[onGround], worn[number - socket].talent);
        }
        else if (number >= ground && number < ground + 2)
            onGround = number - ground;
        else if (number < all.length)
        {
            about = all[number].talent;
            const next = toggle(trial[onGround], about);
            // A vow can be taken back even if the spirits are then too dear: the beads say so, and nothing is confirmed before they fit
            if (!closed && (next.length < trial[onGround].length || all[number].kind == CardKind.vow || !check(onGround, next).failure))
                trial[onGround] = next;
        }
    }

    /// The spell of what is under the pointer in a socket, or 0. The cards explain themselves at the foot.
    private const(SpiritCard)* under(const Ui ui, float[2] pointer) const
    {
        foreach (i, card; cards)
            if (i < all.length && ui.contains(card, pointer))
                return &all[i];
        const worn = spirits;
        foreach (i, hole; holes)
            if (i < worn.length && ui.contains(hole, pointer))
                return cardOf(worn[i].talent);
        return null;
    }

    private const(SpiritCard)* cardOf(uint talent) const
    {
        foreach (ref card; all)
            if (card.talent == talent)
                return &card;
        return null;
    }

    /// Those of the choice, in the order of the cards.
    private const(SpiritCard)[] spirits() const
    {
        return all.filter!(card => card.kind != CardKind.vow && trial[onGround].canFind(card.talent)).array;
    }

    private static bool same(const uint[] one, const uint[] other)
    {
        return one.length == other.length && !one.canFind!(id => !other.canFind(id));
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, const SpiritView view, float[2] pointer, const Vec4[3] colours, Vec4 wrong)
    {
        if (isOpen && !view.there)
            open(ui, false);
        if (!isOpen)
            return;
        if (!filled)
            onGround = view.bothGrounds ? view.here : 0;
        foreach (i; 0 .. 2)
            if (!filled || !same(given[i], view.kept[i]))
                trial[i] = given[i] = view.kept[i];         // the server has said what holds now
        filled = true;
        all = view.cards;
        closed = view.closed[onGround];
        now = check(onGround, trial[onGround]);
        const unchanged = same(trial[onGround], given[onGround]);
        leaves.show(ui, true, Leaf.spirits, pointer, colours);
        grounds.show(ui, view.bothGrounds, onGround, pointer, colours);
        const free = now.points - now.spent;
        const points = ui.part(root, "points");
        ui[points].text = free < 0 ? wording["over"].replace("{points}", text(-free)) : free == 1 ? wording["one"] : wording["free"].replace("{points}", text(free));
        ui[points].colour = free < 0 ? wrong : colours[1];
        ui[ui.part(root, "when")].text = closed ? wording["closed"] : now.failure == SetFailure.notOneKind ? wording["notOneKind"] : view.inMatch ? wording["next"] : wording["yours"];
        ui[ui.part(root, "when")].colour = now.failure == SetFailure.notOneKind && !closed ? wrong : colours[2];
        const fits = !closed && !now.failure;
        ui[ui.part(button, "line")].text = unchanged ? wording["same"] : wording["confirm"];
        ui[ui.part(button, "line")].colour = unchanged || !fits ? colours[2] : colours[0];
        ui[ui.part(button, "light")].shown = !unchanged && fits && ui.contains(button, pointer);
        list(ui, pointer, colours);
        const worn = spirits;
        foreach (i, hole; holes)
        {
            ui[hole].offset = Vec2(body_.x + places[i].x * bodySize.x - ui[hole].size.x / 2, -(body_.y + places[i].y * bodySize.y) + ui[hole].size.y / 2);
            const icon = ui.part(hole, "icon");
            ui[icon].shown = i < worn.length;
            if (i < worn.length)
                ui[icon].picture = AssetId.of(worn[i].picture);
        }
        if (const one = under(ui, pointer))
            about = one.talent;
        explain(ui, cardOf(about), colours, wrong);
    }

    private void list(Ui ui, float[2] pointer, const Vec4[3] colours)
    {
        while (cards.length < all.length)
            cards ~= ui.create("spiritCard", root);
        size_t[CardKind.max + 1] count;
        float[CardKind.max + 1] rowAt;
        float y = cells.y;
        foreach (kind; 0 .. kinds.length)
        {
            const has = all.canFind!(card => card.kind == kind);
            ui[kinds[kind]].shown = has;
            rowAt[kind] = kind == CardKind.vow ? vowsAt : y;
            ui[kinds[kind]].offset = Vec2(ui[kinds[kind]].offset.x, -rowAt[kind] - 11);
            y += has ? cell.y : 0;
        }
        foreach (i, card; cards)
        {
            ui[card].shown = i < all.length;
            if (i >= all.length)
                continue;
            const one = &all[i], isVow = one.kind == CardKind.vow;
            const n = count[one.kind]++;
            ui[card].offset = Vec2(cells.x + (isVow ? n * vowWide : n * cell.x + (cell.x - ui[card].size.x) / 2 - 4), -rowAt[one.kind]);
            const icon = ui.part(card, "icon"), title = ui.part(card, "title");
            const chosen = trial[onGround].canFind(one.talent);
            const may = chosen || !closed && (isVow || !check(onGround, toggle(trial[onGround], one.talent)).failure);
            ui[icon].picture = AssetId.of(one.picture);
            ui[icon].alpha = may ? 1 : 0.3f;
            ui[title].shown = !isVow;
            ui[title].text = one.title;
            ui[title].colour = chosen ? colours[1] : may ? colours[0] : colours[2];
            ui[ui.part(card, "light")].shown = may && ui.contains(card, pointer);
        }
    }

    /// The lines at the foot.
    private void explain(Ui ui, const(SpiritCard)* one, const Vec4[3] colours, Vec4 wrong)
    {
        foreach (part; ["picture", "title", "worth", "gain", "price", "why"])
            ui[ui.part(root, part)].shown = one !is null;
        ui[ui.part(root, "hint")].shown = one is null;
        if (!one)
            return;
        ui[ui.part(root, "picture")].picture = AssetId.of(one.picture);
        ui[ui.part(root, "title")].text = one.title;
        const pays = one.kind == CardKind.vow ? check(onGround, [one.talent]).points - check(onGround, null).points : 0;
        ui[ui.part(root, "worth")].text = one.cost ? wording["cost"].replace("{points}", text(one.cost)) : pays ? wording["pays"].replace("{points}", text(pays)) : "";
        ui[ui.part(root, "gain")].text = one.gain;
        ui[ui.part(root, "price")].text = one.price;
        string why;
        if (!closed && !trial[onGround].canFind(one.talent) && one.kind != CardKind.vow)
        {
            const failure = check(onGround, toggle(trial[onGround], one.talent)).failure;
            why = failure == SetFailure.tooDear ? wording["tooDear"].replace("{points}", text(max(0, now.points - now.spent))) : failure == SetFailure.tooMany ? wording["full"]
                : failure == SetFailure.notOneKind ? wording["notOneKind"] : "";
        }
        ui[ui.part(root, "why")].text = why;
        ui[ui.part(root, "why")].colour = wrong;
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        const box = ui.placeOf(root), pixel = (box.z - box.x) / ui[root].size.x;
        sheet(paint, box, pixel, sheets);
        Vec2 at(Vec2 place) { return Vec2(box.x, box.y) + place * pixel; }
        const Vec4 mark = Vec4(0.95f, 0.75f, 0.30f, 1), faint = Vec4(paper.x, paper.y, paper.z, 0.16f), low = Vec4(0.15f, 0.12f, 0.20f, 1);
        void bead(Vec2 middle, float size, Vec4 colour)
        {
            triangle(paint, middle + Vec2(0, -size), middle + Vec2(size, 0), middle + Vec2(-size, 0), colour);
            triangle(paint, middle + Vec2(0, size), middle + Vec2(size, 0), middle + Vec2(-size, 0), colour);
        }
        figure(paint, (share) => at(body_ + Vec2(share.x * bodySize.x, share.y * bodySize.y)), pixel, Vec4(0.40f, 0.36f, 0.46f, 1), 6);
        figure(paint, (share) => at(body_ + Vec2(share.x * bodySize.x, share.y * bodySize.y)), pixel, low, 0);
        const worn = spirits;
        foreach (i, hole; holes)
        {
            const place = ui.placeOf(hole), middle = Vec2((place.x + place.z) / 2, (place.y + place.w) / 2), wide = (place.z - place.x) / 2;
            const Vec4 rim = i < worn.length ? tones[worn[i].kind] : Vec4(paper.x, paper.y, paper.z, 0.45f);
            square(paint, middle, wide + 3 * pixel, black);
            square(paint, middle, wide + 2 * pixel, rim);
            square(paint, middle, wide, Vec4(0.06f, 0.05f, 0.09f, 1));
        }
        // The points: full is spent. Those that a vow gives stand at the end of the same line, and what is too much goes on in red
        const count = max(now.points, now.spent), step = min(13.5f, 166 / max(1.0f, count));
        foreach (i; 0 .. count)
        {
            const middle = at(Vec2(99 + (i - (count - 1) / 2.0f) * step, 370));
            bead(middle, 5.6f * pixel, black);
            bead(middle, 4.4f * pixel, i >= now.points ? Vec4(0.95f, 0.2f, 0.15f, 1) : i < now.spent ? mark : Vec4(paper.x, paper.y, paper.z, 0.3f));
        }
        foreach (i, card; cards)
        {
            if (i >= all.length)
                break;
            const place = ui.placeOf(card), one = &all[i], wide = (place.z - place.x) / 2;
            if (trial[onGround].canFind(one.talent))
            {
                const middle = Vec2((place.x + place.z) / 2, place.y + wide);
                square(paint, middle, wide + 3 * pixel, black);
                square(paint, middle, wide + 2 * pixel, mark);
            }
            foreach (k; 0 .. one.cost)
                bead(Vec2(place.z + 8 * pixel, place.y + (5 + k * 8) * pixel), 3 * pixel, mark);
        }
        const Vec2 from = at(Vec2(196, 384)), to = at(Vec2(706, 384));
        stroke(paint, from, to, 1.5f * pixel, faint, 1);
    }

    private static void square(ref FlatVertex[] paint, Vec2 middle, float half, Vec4 colour)
    {
        const a = middle + Vec2(-half, -half), b = middle + Vec2(half, -half), c = middle + Vec2(-half, half), d = middle + Vec2(half, half);
        triangle(paint, a, b, c, colour);
        triangle(paint, b, d, c, colour);
    }

    /// Somebody who stands there and waits, in shares of the place for the body. More makes every part thicker, for an edge.
    private static void figure(ref FlatVertex[] paint, scope Vec2 delegate(Vec2) at, float pixel, Vec4 colour, float more)
    {
        void limb(Vec2 a, Vec2 b, float thick, float tip)
        {
            const wide = (thick + more) * pixel;
            stroke(paint, at(a), at(b), wide, colour, (thick * tip + more) / (thick + more));
            foreach (end; [[a.x, a.y, 1], [b.x, b.y, (thick * tip + more) / (thick + more)]])
                round(paint, at(Vec2(end[0], end[1])), wide / 2 * end[2], colour);
        }
        round(paint, at(Vec2(0.5f, 0.09f)), (23 + more / 2) * pixel, colour);
        limb(Vec2(0.5f, 0.15f), Vec2(0.5f, 0.24f), 20, 1);
        limb(Vec2(0.36f, 0.26f), Vec2(0.64f, 0.26f), 30, 1);
        limb(Vec2(0.5f, 0.27f), Vec2(0.5f, 0.52f), 66, 0.78f);
        limb(Vec2(0.32f, 0.25f), Vec2(0.17f, 0.40f), 25, 0.8f);
        limb(Vec2(0.17f, 0.40f), Vec2(0.13f, 0.55f), 20, 0.8f);
        limb(Vec2(0.68f, 0.25f), Vec2(0.82f, 0.39f), 25, 0.8f);
        limb(Vec2(0.82f, 0.39f), Vec2(0.86f, 0.52f), 20, 0.8f);
        limb(Vec2(0.42f, 0.54f), Vec2(0.34f, 0.73f), 36, 0.75f);
        limb(Vec2(0.34f, 0.73f), Vec2(0.30f, 0.94f), 27, 0.65f);
        limb(Vec2(0.58f, 0.54f), Vec2(0.66f, 0.73f), 36, 0.75f);
        limb(Vec2(0.66f, 0.73f), Vec2(0.70f, 0.94f), 27, 0.65f);
        limb(Vec2(0.30f, 0.965f), Vec2(0.22f, 0.98f), 17, 0.8f);
        limb(Vec2(0.70f, 0.965f), Vec2(0.78f, 0.98f), 17, 0.8f);
    }

    private static void round(ref FlatVertex[] paint, Vec2 middle, float reach, Vec4 colour)
    {
        enum parts = 20;
        foreach (i; 0 .. parts)
        {
            const a = i * 2 * float(PI) / parts, b = (i + 1) * 2 * float(PI) / parts;
            triangle(paint, middle, middle + Vec2(cos(a), sin(a)) * reach, middle + Vec2(cos(b), sin(b)) * reach, colour);
        }
    }
}
