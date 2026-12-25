/// The window of the natures: a hexagon with one point to drag, and beside it one's own buttons with the numbers of now and of afterwards. Nothing changes until
/// it is confirmed. The look is ours: dark and quiet, drawn by code.
module engine.client.naturewindow;

import engine.client.hexagon;
import engine.client.ink;
import engine.client.naturepage : ChangedButton, Difference;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.natures : NatureView;
import std.algorithm : min;
import std.array : join, replace;
import std.math : isNaN;

final class NatureWindow
{
    enum size_t field = 0, confirm = 1, opener = 2;     /// what of it can be pressed. The last is in the window of the talents. Anything else of it is size_t.max
    private enum float reaching = 0.32f, signsAt = 0.446f;     // ours: from the middle to a corner and to a sign, as shares of the field. The point must not cover a name
    bool isOpen;
    /// What would change on the buttons, and what to do once it is confirmed. Both are set by whoever knows the game.
    ChangedButton[] delegate(Stand) compare;
    void delegate(Stand) choose;
    private WidgetId root, plane, button;
    private WidgetId[corners] signs;
    private WidgetId[] rows;
    private Stand trial, given;             /// where the point is, and where it was when the window was filled
    private bool held, filled;
    private ChangedButton[] changes;
    private uint[corners] spells;
    private string[string] wording;
    private Vec4[4] sheets;                 /// the colours of the edge, the back, the head and the line under it

    this(Ui ui)
    {
        root = ui.create("natures");
        plane = ui.create("natureField", root);
        button = ui.create("natureConfirm", root);
        foreach (ref sign; signs)
            sign = ui.create("natureSign", root);
        foreach (i, part; ["edge", "back", "head", "rule"])
            sheets[i] = ui[ui.part(root, part)].colour;
        foreach (part; ["none", "one", "leans", "same", "confirm", "next", "yours", "change",
            "strength", "cast", "globalCooldown", "use", "cooldown", "reach"])
            wording[part] = ui[ui.part(root, part)].text.idup;
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        held = filled = false;
    }

    bool find(WidgetId clicked, out size_t number) const
    {
        number = clicked == plane ? field : clicked == button ? confirm : size_t.max;
        if (clicked == root || clicked == plane || clicked == button)
            return true;
        foreach (sign; signs)
            if (clicked == sign)
            {
                number = field;
                return true;
            }
        return false;
    }

    /// From the press on the hexagon to the release the point goes with the pointer.
    void hold(size_t number, bool down)
    {
        held = down && number == field;
    }

    void press(size_t number)
    {
        if (number == confirm && trial != given && choose)
            choose(trial);
    }

    /// The nature whose sign is under the pointer, or 0.
    uint under(const Ui ui, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, sign; signs)
                if (ui.contains(sign, pointer))
                    return spells[i];
        return 0;
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, const NatureView view, float[2] pointer, const Vec4[3] colours)
    {
        if (isOpen && !view.there)
            open(ui, false);
        if (!isOpen)
            return;
        spells = view.spells;
        const old = trial;
        if (!filled || given != view.chosen)
            trial = view.chosen;                // the server has said what holds now
        if (held && !isNaN(pointer[0]))         // before the first movement it has no place
            trial = standAt(within(ui, pointer));
        if (!filled || given != view.chosen || old != trial)
            changes = compare ? compare(trial) : null;
        given = view.chosen;
        filled = true;
        const whole = trial.whole, leaning = trial.leaning;
        ui[ui.part(root, "chosen")].text = whole < 0 ? wording["none"] : leaning < 0 ? wording["one"].replace("{nature}", view.titles[whole])
            : wording["leans"].replace("{nature}", view.titles[whole]).replace("{other}", view.titles[leaning]);
        ui[ui.part(root, "when")].text = view.inMatch ? wording["next"] : wording["yours"];
        foreach (i, sign; signs)
        {
            const at = cornerAt(cast(int) i);
            ui[sign].shown = true;
            ui[sign].offset = ui[plane].offset + Vec2(ui[plane].size.x / 2 + at.x * ui[plane].size.x * signsAt, -ui[plane].size.y / 2 - at.y * ui[plane].size.x * signsAt)
                + Vec2(-ui[sign].size.x / 2, ui[sign].size.y / 2);
            const icon = ui.part(sign, "icon"), title = ui.part(sign, "title");
            ui[icon].picture = AssetId.of(view.pictures[i]);
            ui[icon].alpha = i == whole ? 1 : i == leaning ? 0.8f : 0.45f;
            ui[title].text = view.titles[i];
            ui[title].colour = i == whole ? colours[1] : i == leaning ? colours[0] : colours[2];
        }
        foreach (part; ["gain", "gainAlso", "price", "priceAlso", "gains", "prices"])
            ui[ui.part(root, part)].shown = whole >= 0;
        if (whole >= 0)
        {
            ui[ui.part(root, "gain")].text = view.gains[whole][0];
            ui[ui.part(root, "price")].text = view.prices[whole][0];
            ui[ui.part(root, "gainAlso")].text = leaning < 0 ? "" : view.gains[leaning][1];
            ui[ui.part(root, "priceAlso")].text = leaning < 0 ? "" : view.prices[leaning][1];
        }
        ui[ui.part(root, "nothing")].shown = whole < 0;
        const same = trial == given;
        ui[ui.part(button, "line")].text = same ? wording["same"] : wording["confirm"];
        ui[ui.part(button, "line")].colour = same ? colours[2] : colours[0];
        ui[ui.part(button, "light")].shown = !same && ui.contains(button, pointer);
        list(ui, colours);
    }

    private void list(Ui ui, const Vec4[3] colours)
    {
        const first = ui[ui.part(root, "first")].offset;
        while (rows.length < changes.length)
            rows ~= ui.create("natureRow", root);
        foreach (i, row; rows)
        {
            ui[row].shown = i < changes.length;
            if (i >= changes.length)
                continue;
            const one = &changes[i];
            ui[row].offset = first + Vec2(0, -(ui[row].size.y * i));
            ui[ui.part(row, "icon")].picture = AssetId.of(one.picture);
            ui[ui.part(row, "title")].text = one.title;
            string[] lines;
            foreach (ref change; one.all)
                lines ~= wording["change"].replace("{what}", wording[named(change.kind)]).replace("{before}", change.before).replace("{after}", change.after);
            // two beside each other, and never more than two lines
            foreach (l, part; ["upper", "lower"])
            {
                ui[ui.part(row, part)].text = lines[min($, l * 2) .. min($, l * 2 + 2)].join("     ");
                ui[ui.part(row, part)].colour = colours[2];
            }
        }
    }

    private static string named(Difference.Kind kind)
    {
        final switch (kind)
        {
            case Difference.Kind.strength: return "strength";
            case Difference.Kind.cast_: return "cast";
            case Difference.Kind.globalCooldown: return "globalCooldown";
            case Difference.Kind.use: return "use";
            case Difference.Kind.cooldown: return "cooldown";
            case Difference.Kind.reach: return "reach";
        }
    }

    private Vec2 within(const Ui ui, float[2] pointer) const
    {
        const place = ui.placeOf(plane), reach = (place.z - place.x) * reaching;
        return Vec2((pointer[0] - (place.x + place.z) / 2) / reach, (pointer[1] - (place.y + place.w) / 2) / reach);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        // The sheet is drawn here too: pictures lie over whatever is drawn, so one of them would cover the hexagon.
        const box = ui.placeOf(root), pixel = (box.z - box.x) / ui[root].size.x;
        void sheet(float left, float top, float right, float foot, Vec4 colour)
        {
            triangle(paint, Vec2(left, top), Vec2(right, top), Vec2(left, foot), colour);
            triangle(paint, Vec2(right, top), Vec2(right, foot), Vec2(left, foot), colour);
        }
        const low = 2 * pixel;
        sheet(box.x, box.y, box.z, box.w, sheets[0]);
        sheet(box.x + low, box.y + low, box.z - low, box.w - low, sheets[1]);
        sheet(box.x + low, box.y + low, box.z - low, box.y + 36 * pixel, sheets[2]);
        sheet(box.x + low, box.y + 36 * pixel, box.z - low, box.y + 38 * pixel, sheets[3]);
        const place = ui.placeOf(plane), reach = (place.z - place.x) * reaching, one = reach / 100;
        const middle = Vec2((place.x + place.z) / 2, (place.y + place.w) / 2);
        Vec2 at(Vec2 point) { return middle + point * reach; }
        const faint = Vec4(paper.x, paper.y, paper.z, 0.16f), line = Vec4(paper.x, paper.y, paper.z, 0.5f), deep = Vec4(0.15f, 0.12f, 0.20f, 1);
        foreach (i; 0 .. corners)
            triangle(paint, middle, at(cornerAt(i)), at(cornerAt((i + 1) % corners)), deep);
        foreach (i; 0 .. corners)
        {
            stroke(paint, at(cornerAt(i)), at(cornerAt((i + 1) % corners)), 3 * one, line, 1);
            stroke(paint, at(cornerAt(i) * 0.5f), at(cornerAt((i + 1) % corners) * 0.5f), 1.5f * one, faint, 1);
            if (i < corners / 2)                    // what lies opposite
                stroke(paint, at(cornerAt(i)), at(cornerAt(i + corners / 2)), 1.5f * one, faint, 1);
        }
        const Vec4 mark = Vec4(0.95f, 0.75f, 0.30f, 1), old = Vec4(paper.x, paper.y, paper.z, 0.45f);
        void point(Stand stand, float size, Vec4 colour)
        {
            const p = at(placeOf(stand));
            triangle(paint, p + Vec2(0, -size), p + Vec2(size, 0), p + Vec2(-size, 0), colour);
            triangle(paint, p + Vec2(0, size), p + Vec2(size, 0), p + Vec2(-size, 0), colour);
        }
        if (trial != given)
            point(given, 5 * one, old);
        if (trial.whole >= 0)
            stroke(paint, middle, at(placeOf(trial)), 5 * one, mark, 0.4f);
        point(trial, 13 * one, black);
        point(trial, 9 * one, mark);
    }
}
