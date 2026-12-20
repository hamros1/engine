/// The tooltip has its own layout pass, above the already placed HUD and button glow.
module engine.client.tooltipbox;

import engine.client.buttons : Aura, Button;
import engine.client.models : Models;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : DrawList;
import engine.ui.ui : Ui, WidgetId, wrapText;
import engine.uimodel.views : TooltipView;
import std.algorithm : max, min;
import std.math : floor;

package final class TooltipBox
{
    Ui ui;
    private WidgetId root, title, kind, cost, range, cast_, cooldown, remaining, description;
    private Vec4 white, yellow;

    this(Ui ui, Vec4 white, Vec4 yellow)
    {
        this.ui = ui;
        this.white = white;
        this.yellow = yellow;
        root = ui.create("tooltip");
        title = ui.part(root, "title");
        kind = ui.part(root, "kind");
        cost = ui.part(root, "cost");
        range = ui.part(root, "range");
        cast_ = ui.part(root, "cast");
        cooldown = ui.part(root, "cooldown");
        remaining = ui.part(root, "remaining");
        description = ui.part(root, "description");
    }

    void showTooltip(ref DrawList list, Ui hud, float[2] pointer, Models models, const Button[] buttons,
        const Aura[] player, const Aura[] target)
    {
        foreach (i, ref button; buttons)
            if (hud.contains(button.root, pointer))
                return draw(list, models.buttonTooltip(i));
        foreach (ref icon; player)
            if (hud.contains(icon.root, pointer))
                return draw(list, models.auraTooltip(false, icon.index));
        foreach (ref icon; target)
            if (hud.contains(icon.root, pointer))
                return draw(list, models.auraTooltip(true, icon.index));
    }

    private void draw(ref DrawList list, const TooltipView tip)
    {
        if (!tip.title.length)
            return;
        // GameTooltipTemplate anchors, CalculateSize wrap limit. Measure in pixels.
        const unit = ui.unit;
        const inset = 10 * unit, gap = 2 * unit;
        float width = 0, top = inset;
        void pair(WidgetId left, string a, WidgetId right = WidgetId.init, string b = "")
        {
            ui[left].shown = a.length > 0;
            if (right)
                ui[right].shown = b.length > 0;
            if (!a.length && !b.length)
                return;
            ui[left].text = a;
            ui[left].offset = Vec2(inset, -top) * (1 / unit);
            float needed = ui.fontOf(left).widthOf(a);
            if (b.length)
            {
                ui[right].text = b;
                ui[right].offset = Vec2(-inset, -top) * (1 / unit);
                needed += 40 * unit + ui.fontOf(right).widthOf(b);
            }
            width = max(width, needed);
            top += ui.fontOf(left).height + gap;
        }
        ui[title].colour = ui[kind].colour = ui[remaining].colour = tip.aura ? yellow : white;
        ui[description].colour = tip.aura ? white : yellow;
        pair(title, tip.title, kind, tip.kind);
        pair(cost, tip.cost.length ? tip.cost : tip.range, range, tip.cost.length ? tip.range : "");
        pair(cast_, tip.cast_, cooldown, tip.cooldown);
        pair(remaining, tip.aura ? "" : tip.remaining);
        ui[description].shown = tip.description.length > 0;
        if (tip.description.length)
        {
            const font = &ui.fontOf(description);
            width = max(width, min(font.widthOf(tip.description), floor(230.4f * unit)));
            const lines = wrapText(*font, tip.description, width);
            const height = font.height * lines.length + gap * (lines.length - 1);
            ui[description].offset = Vec2(inset, -top) * (1 / unit);
            ui[description].size = Vec2(width, height) * (1 / unit);
            ui[description].text = tip.description;
            top += height + gap;
        }
        if (tip.aura)
            pair(remaining, tip.remaining);
        ui[root].size = Vec2(width + 2 * inset, top - gap + inset) * (1 / unit);
        list.quads ~= ui.draw.quads;
    }
}
