/// The player's or the target's frame: portrait, health, power and what fills beside it.
module engine.client.unitframe;

import engine.client.figures : figure;
import engine.core.math : Vec2, Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : UnitView;
import std.algorithm : clamp;
import std.conv : text;

package struct UnitFrame
{
    private enum marks = 3;         /// ours, between the points of a power that has at most one more

    WidgetId root;
    private WidgetId portrait, health, power, name, level, healthText, powerText, nameBack, dead, secondary, secondaryText;
    private WidgetId[marks] mark;
    private bool mirrored, hasSecondary;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["portrait", "health", "power", "name", "level", "healthText", "powerText"])
            mixin(part) = ui.part(root, part);
        foreach (i, ref one; mark)
            one = ui.part(root, text("mark", i + 1));
        hasSecondary = ui.has(root, "secondary");
        if (hasSecondary)
        {
            secondary = ui.part(root, "secondary");
            secondaryText = ui.part(root, "secondaryText");
        }
        mirrored = ui.has(root, "nameBack");
        if (mirrored)
        {
            nameBack = ui.part(root, "nameBack");
            dead = ui.part(root, "dead");
        }
    }

    void show(Ui ui, const ref UnitView unit, Vec4 hostile, Vec4 friendly)
    {
        ui[root].shown = unit.there;
        if (!unit.there)
            return;
        ui[portrait].part = unit.portrait;
        ui[name].text = unit.name;
        ui[level].text = text(unit.level);
        ui[health].share = unit.maxHealth ? clamp(float(unit.health) / unit.maxHealth, 0, 1) : 0;
        ui[power].share = clamp(unit.powerShare, 0, 1);
        ui[power].colour = unit.powerColour;
        foreach (i, one; mark)
        {
            ui[one].shown = unit.maxPower <= marks + 1 && i + 1 < unit.maxPower;
            if (ui[one].shown)
                ui[one].offset = Vec2(ui[power].size.x * (i + 1) / unit.maxPower, 0);
        }
        ui[healthText].text = mirrored && !unit.alive ? "" : text(figure(unit.health), " / ", figure(unit.maxHealth));
        ui[powerText].text = unit.powerLabel;
        if (hasSecondary)
        {
            ui[secondary].shown = ui[secondaryText].shown = unit.secondaryLabel.length > 0;
            ui[secondary].share = clamp(unit.secondaryShare, 0, 1);
            ui[secondary].colour = unit.secondaryColour;
            ui[secondaryText].text = unit.secondaryLabel;
        }
        if (mirrored)
        {
            ui[nameBack].colour = unit.hostile ? hostile : friendly;
            ui[dead].shown = !unit.alive;
        }
    }
}
