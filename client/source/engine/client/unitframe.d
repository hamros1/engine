/// Somebody's frame: a slanted bar of health that breaks, the power under it and, for the player, the ink star of what fills beside it. All ours.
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
import std.algorithm : clamp, max, min;
import std.conv : text;

package struct UnitFrame
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum fewPoints = 4;     /// a power with no more has a piece for each

    WidgetId root;
    private WidgetId name, health, power, powerText, dead, secondary, secondaryText;
    private bool mirrored, hasSecondary;
    private UnitView unit;
    private Vec4 side, healthColour;
    private Health bar;
    private ControlMarks vows;
    private float clock = 0;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["name", "health", "power", "powerText"])
            mixin(part) = ui.part(root, part);
        hasSecondary = ui.has(root, "secondary");
        if (hasSecondary)
        {
            secondary = ui.part(root, "secondary");
            secondaryText = ui.part(root, "secondaryText");
        }
        vows = ControlMarks(ui.part(root, "vows"));
        mirrored = ui.has(root, "dead");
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
        ui[powerText].text = view.powerLabel;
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
        const box = ui.placeOf(health), one = (box.w - box.y) / ui[health].size.y;
        const title = ui.placeOf(name);
        const plate = Strip(Vec4(title.x - 6 * one, title.y - 1 * one, title.z + 6 * one, title.w + 2 * one), 6 * one, 1.5f * one, 71);
        plate.draw(paint, black);
        plate.draw(paint, side, mirrored ? 0.97f : 0, mirrored ? 1 : 0.03f);
        if (unit.leads)             // on the corner before the name, clear of the marks and the number. The colour is that of WoW's crown
        {
            const foot = Vec2(mirrored ? title.z + 6 * one : title.x - 6 * one, title.y - 1 * one);
            crown(paint, foot + Vec2(0, 2 * one), 21 * one, black);
            crown(paint, foot, 16 * one, Vec4(1, 0.80f, 0.20f, 1));
        }
        bar.draw(paint, box, mirrored, healthColour, one, unquiet, unit.doomed);
        if (unit.alive && !unit.elsewhere)
            write(paint, figure(unit.health), Vec2(mirrored ? box.x + 4 * one : box.z - 4 * one, box.y - 10 * one), 13 * one, mirrored ? -1 : 1, paper, 3);
        drawPower(paint, ui.placeOf(power), one);
        drawMarks(paint, title, one, unquiet);
        vows.drawBehind(ui, paint, red);
        if (hasSecondary && unit.secondaryLabel.length)
            drawStar(paint, ui.placeOf(secondary), one, unquiet);
    }

    private void drawPower(ref FlatVertex[] paint, Vec4 box, float one) const
    {
        const parts = unit.maxPower > 1 && unit.maxPower <= fewPoints ? unit.maxPower : 1;
        const wide = (box.z - box.x) / parts, gap = parts > 1 ? 5 * one : 0;
        foreach (i; 0 .. parts)
        {
            const place = mirrored ? i : parts - 1 - i;
            const strip = Strip(Vec4(box.x + place * wide, box.y, box.x + (place + 1) * wide - gap, box.w),
                (mirrored ? -0.6f : 0.6f) * (box.w - box.y), 1.2f * one, 90 + i * 5);
            const full = clamp(unit.powerShare * parts - i, 0, 1);
            strip.draw(paint, black, 0, 1, 2 * one);
            strip.draw(paint, mixed(unit.powerColour, black, 0.8f));
            // A point that is still on its way is darker than a whole one.
            const colour = parts > 1 && full < 1 ? mixed(unit.powerColour, black, 0.45f) : mixed(unit.powerColour, paper, 0.12f);
            if (full > 0)
                strip.draw(paint, colour, mirrored ? 0 : 1 - full, mirrored ? full : 1);
        }
    }

    /// Small stars above the name. All of them burn, and shrink as the time runs out.
    private void drawMarks(ref FlatVertex[] paint, Vec4 box, float one, float unquiet) const
    {
        const burns = unit.marksLeft > 0;
        const reach = (burns ? 9 + 7 * unit.marksLeft : 8) * one;
        foreach (i; 0 .. unit.marksOf)
        {
            const along = (10 + 20 * i) * one;
            const middle = Vec2(mirrored ? box.z - along : box.x + along, box.y - 14 * one);
            const moment = drawing(11, clock + i, burns && unquiet > 0);
            star(paint, middle, Vec2(reach, reach) * 1.35f, 8, moment, black);
            star(paint, middle, Vec2(reach, reach), 8, moment, i < unit.marks ? burns ? mixed(red, paper, 0.8f * chance(moment + 4)) : red : mixed(paper, black, 0.6f));
        }
    }

    /// Ink rises in it. Full, it bursts open and does not rest until it is used.
    private void drawStar(ref FlatVertex[] paint, Vec4 box, float one, float unquiet) const
    {
        const share = clamp(unit.secondaryShare, 0, 1), full = share >= 1;
        const moment = drawing(11, clock, full && unquiet > 0);
        const middle = Vec2((box.x + box.z) / 2, (box.y + box.w) / 2), reach = (box.z - box.x) / 2;
        const bright = mixed(unit.secondaryColour, paper, 0.3f);
        Vec2 far(float size) { return Vec2(size, size) * reach; }
        if (full)
        {
            star(paint, middle, far(1.55f), 13, moment, black);
            star(paint, middle, far(1.4f), 13, moment, bright);
        }
        star(paint, middle, far(1.12f), 9, 11, black);
        star(paint, middle, far(1), 9, 11, paper);
        star(paint, middle, far(0.88f), 9, 11, mixed(unit.secondaryColour, black, 0.85f));
        const level = middle.y + reach * 0.7f * (1 - 2 * share);
        star(paint, middle, far(0.88f), 9, 11, full ? mixed(bright, paper, 0.5f * chance(moment + 4)) : unit.secondaryColour, level);
    }
}
