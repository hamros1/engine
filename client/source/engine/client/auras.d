/// Layout of the player and target aura icons.
module engine.client.auras;

import engine.client.buttons : Aura;
import engine.core.math : Vec2;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : AuraView;
import std.algorithm : max, min;
import std.conv : text;
import std.math : ceil;

package:

/// Harmful ones first on an enemy, then the others in rows above (the order and sizes of TargetFrame.lua). The place, over the cast bar, is ours.
void showTargetAuras(Ui ui, WidgetId target, ref Aura[] targetAuras, const AuraView[] auras)
{
    enum float startX = 6, startY = 24, gapY = 3, large = 21, small = 17, rowWidth = 200;
    size_t used;
    float top = startY;
    foreach (harmful; [true, false])
    {
        const gap = harmful ? 4.0f : 3.0f;
        float x = startX, width = 0, rowTop = top, rowHeight = 0, below = gapY;
        bool any;
        foreach (index, ref aura; auras)
        {
            if (aura.harmful != harmful)
                continue;
            const size = aura.own ? large : small;
            if (any && width + size + gap > rowWidth)
            {
                rowTop += rowHeight + below;
                x = startX;
                width = 0;
                rowHeight = 0;
            }
            width += width == 0 ? size : size + gap;
            if (used == targetAuras.length)
                targetAuras ~= Aura(ui.create("targetAura", target));
            targetAuras[used].index = index;
            const root = targetAuras[used++].show(ui, aura);
            ui[root].size = Vec2(size, size);
            ui[root].offset = Vec2(x, rowTop);
            x += size + gap;
            rowHeight = max(rowHeight, size);
            any = true;
        }
        if (any)
            top = rowTop + rowHeight + gapY;
    }
    foreach (ref rest; targetAuras[used .. $])
        ui[rest.root].shown = false;
}

/// At the top right, eight in a row from right to left, harmful ones in rows of their own (BuffFrame.lua). Under what already stands in that corner,
/// if it reaches down so far (ours).
void showPlayerAuras(Ui ui, ref Aura[] playerAuras, const AuraView[] auras, float under = 0)
{
    const corner = under > 0 ? Vec2(-20, -under) : Vec2(-205, -13);
    size_t used;
    int row;
    foreach (harmful; [false, true])
    {
        int column;
        foreach (index, ref aura; auras)
        {
            if (aura.harmful != harmful)
                continue;
            if (column == 8)
            {
                column = 0;
                row++;
            }
            if (used == playerAuras.length)
                playerAuras ~= Aura(ui.create("playerAura"));
            playerAuras[used].index = index;
            const root = playerAuras[used++].show(ui, aura);
            ui[root].offset = corner - Vec2(column * 35, row * 45);     // the height of a row is ours
            ui[ui.part(root, "time")].text = aura.total == 0 ? "" : aura.left >= 60 ? text(cast(int) ceil(aura.left / 60), " m")
                : text(cast(int) ceil(aura.left), " s");
            column++;
        }
        row += column > 0;
    }
    foreach (ref rest; playerAuras[used .. $])
        ui[rest.root].shown = false;
}
