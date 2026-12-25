/// Somebody's frame: one dark panel, and in it on the same grid the name, a bar of health that breaks, the power
/// and, for the player, what fills beside it. All edges lean alike, and numbers stand in their bars. All ours.
module engine.client.unitframe;

import engine.client.controlmarks : ControlMarks;
import engine.client.figures : figure;
import engine.client.health : Health;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : UnitView;
import std.algorithm : clamp;

package struct UnitFrame
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum fewPoints = 4;     /// a power with no more has a piece for each

    WidgetId root;
    private WidgetId name, health, healthText, power, powerText, dead, secondary, secondaryText;
    private bool mirrored, hasSecondary;
    private UnitView unit;
    private Vec4 side, healthColour;
    private Health bar;
    private ControlMarks vows;
    private Vec2 besideOne;         /// where the name is beside a single mark
    private float clock = 0;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["name", "health", "healthText", "power", "powerText"])
            mixin(part) = ui.part(root, part);
        hasSecondary = ui.has(root, "secondary");
        if (hasSecondary)
        {
            secondary = ui.part(root, "secondary");
            secondaryText = ui.part(root, "secondaryText");
        }
        mirrored = ui.has(root, "dead");
        vows = ControlMarks(ui.part(root, "vows"), 14, mirrored);
        besideOne = ui[name].offset;
        if (mirrored)
            dead = ui.part(root, "dead");
    }

    void show(Ui ui, const ref UnitView view, float seconds, Vec4 side, Vec4 healthColour)
    {
        unit = UnitView.init;
        ui[root].shown = unit.there = view.there;
        if (!view.there)
            return forget();
        static foreach (part; ["unit", "alive", "health", "maxHealth", "elsewhere", "doomed", "maxPower", "powerShare", "powerColour", "secondaryShare", "secondaryLabel", "secondaryColour", "leads", "marks", "marksOf", "marksLeft"])
            mixin("unit." ~ part ~ " = view." ~ part ~ ";");
        this.side = side;
        this.healthColour = healthColour;
        clock += seconds;
        bar.feel(unit.unit, unit.maxHealth ? clamp(float(unit.health) / unit.maxHealth, 0, 1) : 0, seconds);
        ui[name].text = view.name;
        vows.show(ui, view.vows, [paper, paper, paper]);
        const more = view.vows.length > 1 ? 17.0f * (view.vows.length - 1) : 0;        // each mark is 14 wide and 3 from the next
        ui[name].offset = Vec2(besideOne.x + (mirrored ? -more : more), besideOne.y);
        ui[healthText].text = unit.alive && !unit.elsewhere ? figure(unit.health) : "";
        ui[powerText].text = inPieces ? "" : view.powerLabel;
        if (hasSecondary)
            ui[secondaryText].text = view.secondaryLabel;
        if (mirrored)
            ui[dead].shown = !view.alive;
    }

    /// The spell of the vow that the pointer is on, or 0.
    uint vowUnder(const Ui ui, float[2] pointer) const
    {
        return unit.there ? vows.under(ui, pointer) : 0;
    }

    /// Whoever comes next, or comes back, has not been struck.
    void forget()
    {
        bar = Health.init;
    }

    /// The places are those of the last layout.
    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (!unit.there)
            return;
        auto whole = ui.placeOf(root);
        const title = ui.placeOf(name), one = (whole.w - whole.y) / ui[root].size.y;
        if (hasSecondary && !unit.secondaryLabel.length)        // nothing fills beside its power, and the panel ends there, as the target's does
            whole.w = ui.placeOf(power).w + 4 * one;
        const panel = Strip(whole, (mirrored ? -leans : leans) * (whole.w - whole.y));
        panel.draw(paint, black, 0, 1, 1.5f * one);
        panel.draw(paint, Vec4(0.10f, 0.08f, 0.13f, 1));
        const edge = 4 * one / panel.width;
        panel.draw(paint, side, mirrored ? 1 - edge : 0, mirrored ? 1 : edge);
        const box = within(whole, ui.placeOf(health));
        bar.draw(paint, box, mirrored, healthColour, one, unquiet, unit.doomed);
        drawPower(paint, within(whole, ui.placeOf(power)), one);
        drawMarks(paint, whole, (title.y + title.w) / 2, one, unquiet);
        vows.drawBehind(ui, paint, red);
        if (hasSecondary && unit.secondaryLabel.length)
            drawSecondary(paint, within(whole, ui.placeOf(secondary)), one, unquiet);
        if (unit.leads)             // on the outer corner. The colour is that of WoW's crown
        {
            const foot = Vec2(mirrored ? whole.z - 16 * one : whole.x + 16 * one, whole.y);
            crown(paint, foot + Vec2(0, 2 * one), 21 * one, black);
            crown(paint, foot, 16 * one, Vec4(1, 0.80f, 0.20f, 1));
        }
    }

    /// Few points are pieces, and need no number.
    private bool inPieces() const
    {
        return unit.maxPower > 1 && unit.maxPower <= fewPoints;
    }

    /// The place of a row, moved so that its ends lie along the edges of the panel.
    private Vec4 within(Vec4 whole, Vec4 row) const
    {
        const by = (mirrored ? -leans : leans) * ((whole.y + whole.w) - (row.y + row.w)) / 2;
        return Vec4(row.x + by, row.y, row.z + by, row.w);
    }

    private void drawPower(ref FlatVertex[] paint, Vec4 box, float one) const
    {
        const parts = inPieces ? unit.maxPower : 1, gap = parts > 1 ? 4 * one : 0;
        const wide = (box.z - box.x + gap) / parts;
        foreach (i; 0 .. parts)
        {
            const place = mirrored ? i : parts - 1 - i;
            const strip = Strip(Vec4(box.x + place * wide, box.y, box.x + (place + 1) * wide - gap, box.w), (mirrored ? -leans : leans) * (box.w - box.y));
            const full = clamp(unit.powerShare * parts - i, 0, 1);
            strip.draw(paint, mixed(unit.powerColour, black, 0.8f));
            // A point that is still on its way is darker than a whole one.
            fill(paint, strip, parts > 1 && full < 1 ? mixed(unit.powerColour, black, 0.45f) : unit.powerColour, full);
        }
    }

    /// From the end that is nearer to the middle of the screen, as health.
    private void fill(ref FlatVertex[] paint, const Strip strip, Vec4 colour, float full) const
    {
        if (full <= 0)
            return;
        const from = mirrored ? 0 : 1 - full, to = mirrored ? full : 1;
        strip.shade(paint, mixed(colour, paper, 0.12f), mixed(colour, black, 0.3f), from, to);
    }

    /// Full, it shines and does not rest until it is used.
    private void drawSecondary(ref FlatVertex[] paint, Vec4 box, float one, float unquiet) const
    {
        const share = clamp(unit.secondaryShare, 0, 1), strip = Strip(box, (mirrored ? -leans : leans) * (box.w - box.y));
        if (share >= 1)
            strip.draw(paint, mixed(unit.secondaryColour, paper, 0.45f + 0.4f * chance(drawing(11, clock, unquiet > 0))), 0, 1, 1.6f * one);
        strip.draw(paint, mixed(unit.secondaryColour, black, 0.8f));
        fill(paint, strip, mixed(unit.secondaryColour, paper, share >= 1 ? 0.2f : 0), share);
    }

    /// Small stars in the row of the name, at its inner end. While the great moment lasts all of them burn, and shrink as its time runs out.
    private void drawMarks(ref FlatVertex[] paint, Vec4 box, float high, float one, float unquiet) const
    {
        const burns = unit.marksLeft > 0;
        const reach = (burns ? 6.5f + 5 * unit.marksLeft : 6.5f) * one;
        foreach (i; 0 .. unit.marksOf)
        {
            const along = (16 + 17 * i) * one;
            const middle = Vec2(mirrored ? box.x + along : box.z - along, high);
            const moment = drawing(11, clock + i, burns && unquiet > 0);
            star(paint, middle, Vec2(reach, reach) * 1.35f, 8, moment, black);
            star(paint, middle, Vec2(reach, reach), 8, moment, i < unit.marks ? burns ? mixed(red, paper, 0.8f * chance(moment + 4)) : red : mixed(paper, black, 0.6f));
        }
    }
}
