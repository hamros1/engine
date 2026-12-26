/// All that flies up over places in the world, and what the player took, over their own frame.
module engine.client.flyingnumbers;

import engine.client.worldtext : forceOf, Number;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.scale : unitsAcross;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : max;

package struct FlyingNumbers
{
    private Number[] numbers;
    private uint numbered;                  /// how many there have been
    private WidgetId[2] hit;                /// plain and critical
    private float hitAge = 10;
    private float light, heaviest;          /// how high the digits are, in parts of the window's diagonal

    /// Over the frame of the player.
    this(Ui ui, WidgetId player)
    {
        hit = [ui.part(player, "hit"), ui.part(player, "hitCritical")];
        const root = ui.create("flying");
        light = ui[root].size.y / unitsAcross;
        heaviest = ui[ui.part(root, "heaviest")].size.y / unitsAcross;
    }

    /// Percent is the share of all health that it takes, 0 for a word.
    void add(Vec3 at, string what, Vec4 colour, float percent, bool critical)
    {
        numbers ~= Number(at, what, colour, forceOf(percent), critical, ++numbered, 0, light, heaviest);
    }

    void struck(Ui ui, string what, bool critical, Vec4 colour)
    {
        foreach (i, part; hit)
        {
            ui[part].text = i == critical ? what : "";
            ui[part].colour = colour;
        }
        hitAge = 0;
    }

    void clear(Ui ui)
    {
        numbers = null;
        foreach (part; hit)
            ui[part].text = null;
    }

    /// Over which places they fly now, the oldest first.
    Vec3[] places() const
    {
        Vec3[] places;
        foreach (ref one; numbers)
            places ~= one.at;
        return places;
    }

    /// What they say, likewise.
    string[] texts() const
    {
        string[] texts;
        foreach (ref one; numbers)
            texts ~= one.text;
        return texts;
    }

    void show(Ui ui, float seconds)
    {
        hitAge += seconds;
        ui[hit[0]].alpha = ui[hit[1]].alpha = hitAge < 0.2f ? hitAge / 0.2f : hitAge < 0.9f ? 1 : max(0, 1 - (hitAge - 0.9f) / 0.3f);
        Number[] left;
        foreach (ref one; numbers)
        {
            one.age += seconds;
            if (one.age < one.duration)
                left ~= one;
        }
        numbers = left;
    }

    /// Top is how much is taken at the upper edge, in pixels.
    void draw(ref FlatVertex[] paint, const Mat4 projection, Vec2 window, float top, float unquiet)
    {
        foreach (ref one; numbers)
            one.find(projection, window, numbers, top);
        foreach (ref one; numbers)
            one.drawStar(paint, unquiet);
        foreach (ref one; numbers)
            one.draw(paint, unquiet);
    }
}
