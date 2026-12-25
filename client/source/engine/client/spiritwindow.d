/// The window of the spirits and their vow: one's own body with six sockets, the points as beads, every spirit by its kind and every vow with what it asks for. Whatever
/// the pointer is on says in two lines what it gives and what it takes. Nothing changes until it is confirmed. Ours.
module engine.client.spiritwindow;

import engine.client.goods.character : portraitName;
import engine.client.ink;
import engine.client.leaves;
import engine.client.windowink : drawEdge, drawWindow;
import engine.core.math : Vec2, Vec4;
import engine.game.spirits : SetFailure;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : SocketView;
import engine.uimodel.spirits;
import std.algorithm : canFind, countUntil, filter, map, max, min;
import std.array : array, replace;
import std.conv : text, to;

final class SpiritWindow
{
    /// What of it can be pressed besides the cards, which count from 0. Anything else of it is size_t.max.
    enum size_t leaf = 1000, ground = 1010, confirm = 1020, socket = 1100, build = 1200;
    private enum Vec2 cells = Vec2(340, 68), cell = Vec2(88, 66);           // from the upper left corner of the window. Ours, as every place here
    private enum Vec2 vowCells = Vec2(340, 404), vowCell = Vec2(176, 36);
    private enum vowsBeside = 3;
    private enum float beadsAt = 424, groundsAt = 464, groundWide = 206, minis = 14, buildHigh = 21;
    /// Head and body on the left side of the picture, hands, waist, legs and feet on the right one, as in the window of the character
    private static immutable Vec2[sockets] places = [Vec2(0.07f, 0.10f), Vec2(0.07f, 0.60f), Vec2(0.93f, 0.10f), Vec2(0.93f, 0.36f), Vec2(0.93f, 0.62f), Vec2(0.93f, 0.88f)];
    bool isOpen;
    size_t onGround;                        /// which of the two one sees
    float open_ = 0;                        /// seconds
    Standing delegate(size_t ground, const uint[] choice) check;
    uint[] delegate(const uint[] choice, uint which) toggle;
    void delegate(size_t ground, const uint[] choice) choose;
    private WidgetId root, button, portrait;
    private Leaves leaves;
    private WidgetId[2] grounds;
    private WidgetId[sockets + 1][2] held;
    private WidgetId[] cards, vows, kinds, builds;
    private WidgetId[sockets] holes;
    private const(SpiritCard)[] all;        /// the spirits, and after them the vows
    private const(ReadyMade)[] ready;
    private const(Pair)[] pairs;
    private const(uint)[][2] trial, given;
    private uint[sockets][2] put;           /// the talent in each socket, or 0
    private bool filled;
    private uint about;                     /// the talent that the lines at the foot are about
    private Standing now;
    private int own;                        /// points without a vow
    private uint refusals;                  /// of the server, as last seen
    private ubyte refusal;                  /// its last one
    private string[string] wording;
    private Vec4[CardKind.max + 1] tones;

    this(Ui ui)
    {
        root = ui.create("spirits");
        button = ui.create("spiritConfirm", root);
        leaves = Leaves(ui, root, 190, ["nature", "spirits"]);
        portrait = ui.part(root, "portrait");
        ui[portrait].picture = AssetId.of(portraitName);
        foreach (i, name; ["matches", "missions"])
        {
            grounds[i] = ui.create("spiritGround", root);
            ui[grounds[i]].offset = Vec2(groundsAt + i * groundWide, ui[grounds[i]].offset.y);
            ui[ui.part(grounds[i], "name")].text = ui[ui.part(grounds[i], name)].text;
            ui[ui.part(grounds[i], "empty")].text = ui[ui.part(grounds[i], "nothing")].text;
            foreach (k, ref mini; held[i])
            {
                mini = ui.create("spiritMini", grounds[i]);
                ui[mini].offset = Vec2(minis + k * 22, -25);
            }
        }
        foreach (part; ["open", "other"])
            wording[part] = ui[ui.part(grounds[0], part)].text.idup;
        foreach (ref hole; holes)
            hole = ui.create("spiritSocket", root);
        foreach (part; ["spent", "vowGives", "next", "yours", "same", "confirm", "inMatches", "onMissions", "onePoint", "morePoints", "cost", "pays", "left", "refused",
            "tooDear", "tooMany", "notOneKind", "tooManyBorrowed", "sameAsTechnique", "closedButton", "notEarned", "ofNoUse", "unfit"])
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
        refusal = 0;
        open_ = 0;
    }

    package WidgetId panel() const { return root; }

    /// Where the body is, in pixels of the window.
    Vec4 portraitPlace(const Ui ui) const { return ui.placeOf(portrait); }

    bool find(WidgetId clicked, out size_t number) const
    {
        size_t which;
        number = size_t.max;
        if (clicked == button)
            number = confirm;
        else if (leaves.find(clicked, which))
            number = leaf + which;
        else if (const at = grounds[].countUntil(clicked) + 1)
            number = ground + at - 1;
        else if (const at = holes[].countUntil(clicked) + 1)
            number = socket + at - 1;
        else if (const at = builds.countUntil(clicked) + 1)
            number = build + at - 1;
        else if (const at = cards.countUntil(clicked) + 1)
            number = at - 1;
        else if (const at = vows.countUntil(clicked) + 1)
            number = spirits.length + at - 1;
        return number != size_t.max || clicked == root;
    }

    void press(size_t number)
    {
        if (number == confirm)
        {
            if (!now.failure && !same(trial[onGround], given[onGround]) && choose)
                choose(onGround, trial[onGround]);
        }
        else if (number >= socket && number < socket + sockets)
        {
            if (const id = put[onGround][number - socket])
                take(toggle(trial[onGround], id));
        }
        else if (number >= build && number < build + ready.length)
        {
            // The rest of the choice stays, such as the nature
            const rest = trial[onGround].filter!(id => !cardOf(id)).array;
            take(rest ~ ready[number - build].talents);
        }
        else if (number >= ground && number < ground + 2)
            onGround = number - ground;
        else if (number < all.length)
        {
            about = all[number].talent;
            const next = toggle(trial[onGround], about);
            if (next.length < trial[onGround].length || may(all[number]))
                take(next);
        }
    }

    private void take(const uint[] next)
    {
        trial[onGround] = next;
        refusal = 0;
        settle(onGround);
    }

    /// Whatever is worn stays in its socket, and what is new goes to the first free one.
    private void settle(size_t which)
    {
        foreach (ref id; put[which])
            if (!trial[which].canFind(id))
                id = 0;
        foreach (id; trial[which])
            if (spirits.canFind!(card => card.talent == id) && !put[which][].canFind(id))
                foreach (ref place; put[which])
                    if (!place)
                    {
                        place = id;
                        break;
                    }
    }

    /// Can it go in now? A vow can even if the spirits are then too dear or do not fit: that is said, and nothing is confirmed before they do.
    private bool may(const ref SpiritCard card) const
    {
        const failure = check(onGround, toggle(trial[onGround], card.talent)).failure;
        return !failure || card.kind == CardKind.vow && failure != SetFailure.notEarned;
    }

    private const(SpiritCard)* cardOf(uint talent) const
    {
        foreach (ref card; all)
            if (card.talent == talent)
                return &card;
        return null;
    }

    private const(SpiritCard)[] spirits() const { return all.filter!(card => card.kind != CardKind.vow).array; }

    private static bool same(const uint[] one, const uint[] other)
    {
        return one.length == other.length && !one.canFind!(id => !other.canFind(id));
    }

    /// The spirits that one wears in matches, in the sockets where they were put. An empty one has no spell.
    const(SocketView)[] arranged(const SocketView[] worn) const
    {
        SocketView[sockets] places;
        const(SocketView)[] rest;
        foreach (one; worn)
        {
            const card = all.countUntil!(card => card.spell == one.spell);
            const at = card < 0 ? -1 : put[0][].countUntil(all[card].talent);
            if (at < 0)
                rest ~= one;
            else
                places[at] = SocketView(one.spell, one.picture);
        }
        foreach (ref place; places)
            if (!place.spell && rest.length)
            {
                place = SocketView(rest[0].spell, rest[0].picture);
                rest = rest[1 .. $];
            }
        return worn.length ? places.dup : null;
    }

    /// Why something was refused or would be, as one sentence.
    private string sentence(ubyte failure) const
    {
        const name = failure <= SetFailure.max ? (cast(SetFailure) failure).to!string : "";
        return wording.get(name, wording["unfit"]);
    }

    /// What to say about the last refusal of the server if this window is not open to say it, or nothing. Asked once for each picture.
    string complaint(const SpiritView view)
    {
        const isNew = view.refusals != refusals;
        refusals = view.refusals;
        if (!isNew)
            return null;
        refusal = view.refusal;
        return isOpen ? null : text(wording["refused"], " ", sentence(view.refusal));
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, const SpiritView view, float seconds, float[2] pointer, const Vec4[3] colours, Vec4 wrong)
    {
        if (isOpen && !view.there)
            open(ui, false);
        if (!isOpen)
            return;
        open_ += seconds;
        all = view.cards.filter!(card => card.kind != CardKind.vow).array ~ view.cards.filter!(card => card.kind == CardKind.vow).array;
        if (!filled)
            onGround = view.bothGrounds ? view.here : 0;
        foreach (i; 0 .. 2)
        {
            if (!filled || !same(given[i], view.kept[i]))
                trial[i] = given[i] = view.kept[i];         // the server has said what holds now
            settle(i);
        }
        filled = true;
        ready = view.ready;
        pairs = view.pairs;
        now = check(onGround, trial[onGround]);
        own = check(onGround, null).points;
        const unchanged = same(trial[onGround], given[onGround]);
        leaves.show(ui, true, Leaf.spirits, pointer, colours);
        ui[ui.part(root, "wears")].text = view.bothGrounds ? wording[onGround ? "onMissions" : "inMatches"] : "";
        ui[ui.part(root, "wears")].colour = colours[0];
        const points = ui.part(root, "points"), gives = ui.part(root, "gives"), when = ui.part(root, "when"), line = ui.part(button, "line");
        ui[points].text = wording["spent"].replace("{spent}", text(now.spent)).replace("{points}", text(now.points));
        ui[points].colour = now.spent > now.points ? wrong : colours[0];
        ui[gives].text = now.points > own ? wording["vowGives"].replace("{points}", text(now.points - own)) : "";
        const reason = refusal ? refusal : now.failure;
        ui[when].text = refusal ? text(wording["refused"], " ", sentence(refusal)) : reason ? sentence(reason) : view.inMatch && onGround == view.here ? wording["next"] : wording["yours"];
        ui[when].colour = reason ? wrong : colours[2];
        ui[line].text = unchanged ? wording["same"] : wording["confirm"];
        ui[line].colour = unchanged || now.failure ? colours[2] : colours[0];
        ui[ui.part(button, "light")].shown = !unchanged && !now.failure && ui.contains(button, pointer);
        list(ui, pointer, colours);
        while (builds.length < ready.length)
            builds ~= ui.create("spiritBuild", root);
        foreach (i, one; builds)
        {
            ui[one].shown = i < ready.length && !check(onGround, ready[i].talents).failure;
            if (i >= ready.length)
                continue;
            ui[one].offset = Vec2(ui[builds[0]].offset.x, ui[builds[0]].offset.y - i * buildHigh);
            ui[ui.part(one, "line")].text = ready[i].title;
            ui[ui.part(one, "line")].colour = same(trial[onGround].filter!(id => cardOf(id) !is null).array, ready[i].talents) ? colours[1] : ui.contains(one, pointer) ? colours[0] : colours[2];
        }
        const box = ui[portrait];
        foreach (i, hole; holes)
        {
            ui[hole].offset = Vec2(box.offset.x + places[i].x * box.size.x - ui[hole].size.x / 2, box.offset.y - places[i].y * box.size.y + ui[hole].size.y / 2);
            const one = cardOf(put[onGround][i]);
            ui[ui.part(hole, "icon")].shown = one !is null;
            ui[ui.part(hole, "edge")].colour = one ? tones[one.kind] : Vec4(paper.x, paper.y, paper.z, 0.5f);
            if (one)
                ui[ui.part(hole, "icon")].picture = AssetId.of(one.picture);
            if (one && ui.contains(hole, pointer))
                about = one.talent;
        }
        foreach (i, root; grounds)
        {
            const(uint)[] holds = put[i][].filter!(id => id != 0).array ~ trial[i].filter!(id => cardOf(id) && cardOf(id).kind == CardKind.vow).array;
            ui[root].shown = view.bothGrounds;
            ui[ui.part(root, "name")].colour = i == onGround ? colours[0] : colours[2];
            ui[ui.part(root, "state")].text = i == onGround ? wording["open"] : wording["other"];
            ui[ui.part(root, "state")].colour = i == onGround || ui.contains(root, pointer) ? colours[0] : colours[2];
            ui[ui.part(root, "empty")].shown = !holds.length;
            ui[ui.part(root, "empty")].colour = i == onGround ? colours[0] : colours[2];
            foreach (k, mini; held[i])
            {
                ui[mini].shown = k < holds.length;
                if (k < holds.length)
                    ui[ui.part(mini, "icon")].picture = AssetId.of(cardOf(holds[k]).picture);
            }
        }
        explain(ui, cardOf(about), colours, wrong);
    }

    private void list(Ui ui, float[2] pointer, const Vec4[3] colours)
    {
        const count = spirits.length;
        while (cards.length < count)
            cards ~= ui.create("spiritCard", root);
        while (vows.length < all.length - count)
            vows ~= ui.create("spiritVow", root);
        size_t[CardKind.max + 1] n;
        float[CardKind.max + 1] rowAt;
        float y = cells.y;
        foreach (kind; 0 .. kinds.length)
        {
            const has = all.canFind!(card => card.kind == kind);
            ui[kinds[kind]].shown = has;
            rowAt[kind] = kind == CardKind.vow ? vowCells.y : y;
            ui[kinds[kind]].offset = Vec2(258, -rowAt[kind] - 13);
            y += has ? cell.y : 0;
        }
        foreach (i, card; cards ~ vows)
        {
            const isVow = i >= cards.length, which = isVow ? count + i - cards.length : i;
            ui[card].shown = isVow ? which < all.length : i < count;
            if (!ui[card].shown)
                continue;
            const one = &all[which];
            const place = n[one.kind]++;
            ui[card].offset = isVow ? Vec2(vowCells.x + place % vowsBeside * vowCell.x, -vowCells.y - place / vowsBeside * vowCell.y)
                : Vec2(cells.x + place * cell.x + (cell.x - ui[card].size.x) / 2, -rowAt[one.kind]);
            const icon = ui.part(card, "icon"), title = ui.part(card, "title");
            const chosen = trial[onGround].canFind(one.talent), can = chosen || may(*one);
            ui[icon].picture = AssetId.of(one.picture);
            ui[icon].alpha = can ? 1 : 0.3f;
            ui[title].text = one.title;
            ui[title].colour = chosen ? colours[1] : can ? colours[0] : colours[2];
            ui[ui.part(card, "light")].shown = can && ui.contains(card, pointer);
            if (isVow)
            {
                const pays = check(onGround, [one.talent]).points - own;
                ui[ui.part(card, "pays")].text = pays > 0 ? text("+", pays) : "";
                ui[ui.part(card, "brief")].text = one.brief;
            }
            if (ui.contains(card, pointer))
                about = one.talent;
        }
    }

    private string counted(int points) const
    {
        return points == 1 ? wording["onePoint"] : wording["morePoints"].replace("{points}", text(points));
    }

    /// The lines at the foot.
    private void explain(Ui ui, const(SpiritCard)* one, const Vec4[3] colours, Vec4 wrong)
    {
        foreach (part; ["picture", "named", "worth", "gain", "price", "why"])
            ui[ui.part(root, part)].shown = one !is null;
        ui[ui.part(root, "hint")].shown = one is null;
        if (!one)
            return;
        ui[ui.part(root, "picture")].picture = AssetId.of(one.picture);
        ui[ui.part(root, "named")].text = one.title;
        const pays = one.kind == CardKind.vow ? check(onGround, [one.talent]).points - own : 0;
        ui[ui.part(root, "worth")].text = one.cost ? wording["cost"].replace("{points}", counted(one.cost)) : pays > 0 ? wording["pays"].replace("{points}", counted(pays)) : "";
        foreach (ref pair; pairs)
            if (pair.title.length && (pair.first == one.talent || pair.second == one.talent) && trial[onGround].canFind(pair.first) && trial[onGround].canFind(pair.second))
                ui[ui.part(root, "worth")].text = pair.title;
        ui[ui.part(root, "gain")].text = text(one.gain, ".");
        ui[ui.part(root, "price")].text = text(one.price, ".");
        const why = ui.part(root, "why");
        ui[why].text = "";
        ui[why].colour = wrong;
        if (one.noUse.length)
            ui[why].text = text(one.noUse, ".");
        else if (!trial[onGround].canFind(one.talent) && !may(*one))
        {
            const failure = check(onGround, toggle(trial[onGround], one.talent)).failure;
            ui[why].text = failure == SetFailure.tooDear ? wording["left"].replace("{left}", counted(max(0, now.points - now.spent))).replace("{cost}", text(one.cost)) : sentence(failure);
        }
    }

    /// Ground is the colour of the sheet.
    void draw(Ui ui, ref FlatVertex[] paint, Vec4 sheet) const
    {
        if (!isOpen)
            return;
        drawWindow(ui, paint, root, sheet, 1601);
        const box = ui.placeOf(root), pixel = ui.unit;
        Vec2 at(Vec2 place) { return Vec2(box.x, box.y) + place * pixel; }
        const Vec4 mark = Vec4(0.95f, 0.75f, 0.30f, 1), byVow = Vec4(0.95f, 0.45f, 0.30f, 1), faint = Vec4(paper.x, paper.y, paper.z, 0.16f);
        void bead(Vec2 middle, float size, Vec4 colour)
        {
            triangle(paint, middle + Vec2(0, -size), middle + Vec2(size, 0), middle + Vec2(-size, 0), colour);
            triangle(paint, middle + Vec2(0, size), middle + Vec2(size, 0), middle + Vec2(-size, 0), colour);
        }
        drawEdge(ui, paint, ui.placeOf(portrait), 1602);
        foreach (i, root; grounds)
            if (ui[root].shown)
            {
                const strip = Strip(ui.placeOf(root), 6 * pixel, 2 * pixel, cast(uint)(1610 + i));
                strip.draw(paint, black, 0, 1, 3 * pixel);
                strip.draw(paint, i == onGround ? Vec4(0.80f, 0.10f, 0.10f, 1) : Vec4(0.17f, 0.14f, 0.21f, 1));       // the red of the titles
                foreach (mini; held[i])
                    if (ui[mini].shown)
                        round(paint, ui.placeOf(mini), 1.5f * pixel, black);
            }
        // Two that fit together: a faint light between their sockets
        foreach (ref pair; pairs)
        {
            const a = put[onGround][].countUntil(pair.first), b = put[onGround][].countUntil(pair.second);
            if (a < 0 || b < 0)
                continue;
            foreach (which; [a, b])
            {
                const place = ui.placeOf(holes[which]);
                glow(paint, Vec2((place.x + place.z) / 2, (place.y + place.w) / 2), (place.z - place.x) / 2, 9 * pixel, mark);
            }
        }
        // The points: full is spent. Those that a vow gives stand at the end in their own colour, and what is too much goes on in red
        const count = max(now.points, now.spent), step = min(13.5f, 214 / max(1.0f, count));
        foreach (i; 0 .. count)
        {
            const middle = at(Vec2(126 + (i - (count - 1) / 2.0f) * step, beadsAt));
            const Vec4 tone = i >= now.points ? Vec4(0.95f, 0.15f, 0.12f, 1) : i >= own ? byVow : mark;
            bead(middle, 6.4f * pixel, black);
            bead(middle, 5 * pixel, i < now.spent ? tone : Vec4(tone.x, tone.y, tone.z, 0.28f));
        }
        foreach (i, card; cards ~ vows)
        {
            if (!ui[card].shown)
                continue;
            const one = &all[i < cards.length ? i : spirits.length + i - cards.length], place = ui.placeOf(ui.part(card, "icon"));
            const chosen = trial[onGround].canFind(one.talent);
            round(paint, place, 2 * pixel, chosen ? mark : black);
            if (chosen)
                round(paint, place, 1 * pixel, black);
            foreach (k; 0 .. one.cost)
                bead(Vec2(place.z + 9 * pixel, place.y + (5 + k * 9) * pixel), 3.6f * pixel, mark);
        }
        stroke(paint, at(Vec2(258, 396)), at(Vec2(864, 396)), 1.5f * pixel, faint, 1);
        stroke(paint, at(Vec2(258, 548)), at(Vec2(864, 548)), 1.5f * pixel, faint, 1);
    }

    /// A square that goes so far beyond this place.
    private static void round(ref FlatVertex[] paint, Vec4 place, float more, Vec4 colour)
    {
        const a = Vec2(place.x - more, place.y - more), b = Vec2(place.z + more, place.y - more), c = Vec2(place.x - more, place.w + more), d = Vec2(place.z + more, place.w + more);
        triangle(paint, a, b, c, colour);
        triangle(paint, b, d, c, colour);
    }

    /// Light around a square place, that fades outwards.
    private static void glow(ref FlatVertex[] paint, Vec2 middle, float half, float reach, Vec4 colour)
    {
        enum steps = 5;
        foreach (i; 0 .. steps)
        {
            const near = half + reach * i / steps, far = half + reach * (i + 1) / steps;
            const Vec4 tone = Vec4(colour.x, colour.y, colour.z, 0.42f * (steps - i) / steps);
            void bar(Vec2 a, Vec2 b)
            {
                triangle(paint, middle + a, middle + Vec2(b.x, a.y), middle + Vec2(a.x, b.y), tone);
                triangle(paint, middle + Vec2(b.x, a.y), middle + b, middle + Vec2(a.x, b.y), tone);
            }
            bar(Vec2(-far, -far), Vec2(far, -near));
            bar(Vec2(-far, near), Vec2(far, far));
            bar(Vec2(-far, -near), Vec2(-near, near));
            bar(Vec2(near, -near), Vec2(far, near));
        }
    }
}
