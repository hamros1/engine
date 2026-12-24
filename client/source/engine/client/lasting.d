/// How long what a button left on the target still lasts: a line of ink at the foot of its picture that runs out to the left, and never the
/// dark picture of a cooldown. The number stands in the corner in the same colour. How it looks is ours.
module engine.client.lasting;

import engine.client.ink : black, mixed, paper, Strip;
import engine.core.math : Vec4;
import engine.scene.flat : Quad;
import engine.uimodel.views : SlotView;
import std.algorithm : clamp, max;
import std.conv : text;
import std.math : ceil, round;

/// Of the height of the picture, with its black edge.
private enum float thick = 0.2f, edge = 0.05f;

package void drawLasting(ref Quad[] quads, const ref SlotView slot, const Strip strip)
{
    if (slot.lasts <= 0 || slot.lastsTotal <= 0)
        return;
    const lines = max(1, cast(int) round(strip.height)), left = clamp(slot.lasts / slot.lastsTotal, 0, 1);
    foreach (line; 0 .. lines)
    {
        const low = 1 - (line + 0.5f) / lines;          // from the foot
        if (low > thick)
            continue;
        const x = strip.box.x + strip.slant * (0.5f - (line + 0.5f) / lines), y = strip.box.y + line;
        void piece(float to, Vec4 colour)
        {
            Quad quad = {place: Vec4(x, y, x + to * strip.width, y + 1), colour: colour};
            quads ~= quad;
        }
        piece(1, black);
        if (low < thick - edge)
            piece(left, low > thick / 2 ? mixed(slot.lastsColour, paper, 0.45f) : slot.lastsColour);
    }
}

package string lastingText(const ref SlotView slot)
{
    return slot.lasts > 0 ? text(cast(int) ceil(slot.lasts)) : "";
}

/// Light enough to be read on any picture.
package Vec4 lastingInk(const ref SlotView slot)
{
    return mixed(slot.lastsColour, paper, 0.75f);
}

unittest // Six of nine seconds: the line covers two thirds of the foot and nothing above it. Nothing is left of what is over.
{
    SlotView slot = {there: true, lasts: 6, lastsTotal: 9, lastsColour: Vec4(1, 0, 0, 1)};
    Quad[] all;
    drawLasting(all, slot, Strip(Vec4(0, 0, 40, 40)));
    float longest = 0;
    foreach (ref quad; all)
    {
        assert(quad.place.y >= 32);
        if (quad.colour.x > 0.5f)
            longest = max(longest, quad.place.z);
    }
    assert(longest > 26.6f && longest < 26.7f && lastingText(slot) == "6");
    slot.lasts = 0;
    all = null;
    drawLasting(all, slot, Strip(Vec4(0, 0, 40, 40)));
    assert(!all.length && !lastingText(slot).length);
}
