module engine.client.buttons;

import engine.core.math : Vec2, Vec4;
import engine.scene.flat : DrawList, Quad;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : cutText;
import engine.uimodel.views : SlotView, AuraView;
import std.algorithm : max, clamp;
import std.conv : text;
import std.math : ceil;

private enum Look { usable, lacksPower, unusable, tooFar }

/// Too far away counts only for what could be used from nearer.
private Look lookOf(const ref SlotView slot) pure nothrow @nogc @safe
{
    if (!slot.usable)
        return slot.lacksPower ? Look.lacksPower : Look.unusable;
    return slot.tooFar ? Look.tooFar : slot.tooNear ? Look.unusable : Look.usable;
}

unittest // Going nearer does not help whoever cannot pay.
{
    foreach (far; [false, true])
    {
        SlotView ready = {usable: true, tooFar: far}, dear = {lacksPower: true, tooFar: far}, stunned = {tooFar: far};
        assert(lookOf(ready) == (far ? Look.tooFar : Look.usable));
        SlotView close = {usable: true, tooNear: true};
        assert(lookOf(close) == Look.unusable);
        assert(lookOf(dear) == Look.lacksPower && lookOf(stunned) == Look.unusable);
    }
}

package struct Button
{
    WidgetId root;
    float pressed = 0;
    float light = 0;
    bool lit;

    void create(Ui ui, WidgetId bar, size_t i)
    {
        root = ui.create("actionButton", bar);
        ui[root].offset = Vec2(i * 42, 0);
    }

    void name(Ui ui, string key)
    {
        ui[ui.part(root, "key")].text = key;
    }

    /// The state belongs to the button. A refresh at maximum stacks keeps the same phase.
    void glow(bool active, float seconds)
    {
        light = lit && active ? light + seconds : 0;
        lit = active;
    }

    /// Colours of the icon in the order of Look, then of the key, near and too far away.
    void show(Ui ui, const ref SlotView slot, float seconds, const Vec4[6] colours)
    {
        glow(slot.there && slot.glows, seconds);
        pressed = max(0, pressed - seconds);
        const icon = ui.part(root, "icon"), sweep = ui.part(root, "sweep"), number = ui.part(root, "seconds");
        const count = ui.part(root, "count"), name = ui.part(root, "name");
        ui[name].text = slot.name.length ? cutText(ui.fontOf(name), slot.name, ui[root].size.x * ui.unit) : "";
        ui[count].shown = slot.there && slot.uses.length;
        ui[count].text = slot.uses;
        ui[icon].shown = slot.there && slot.picture.length;
        ui[icon].picture = AssetId.of(slot.picture);
        ui[icon].colour = colours[lookOf(slot)];
        ui[ui.part(root, "border")].colour = colours[slot.there && slot.lacksPower ? Look.lacksPower : Look.usable];
        ui[ui.part(root, "key")].colour = colours[slot.tooFar ? 5 : 4];
        ui[ui.part(root, "pushed")].shown = pressed > 0;
        ui[sweep].shown = slot.cooldownLeft > 0;
        ui[sweep].share = slot.cooldownTotal > 0 ? clamp(slot.cooldownLeft / slot.cooldownTotal, 0, 1) : 0;
        ui[number].shown = slot.cooldownLeft > 0 && slot.cooldownTotal > 1.5f;      // not for the global one
        ui[number].text = slot.cooldownLeft >= 60 ? text(cast(int) ceil(slot.cooldownLeft / 60), "m") : text(cast(int) ceil(slot.cooldownLeft));
    }
}

package struct Aura
{
    WidgetId root;
    size_t index;

    WidgetId show(Ui ui, const ref AuraView aura)
    {
        const border = ui.part(root, "border"), count = ui.part(root, "count");
        ui[root].shown = true;
        ui[ui.part(root, "icon")].picture = AssetId.of(aura.picture);
        ui[border].shown = aura.harmful;
        ui[border].colour = aura.border;
        ui[count].shown = aura.stacks > 1;
        ui[count].text = text(aura.stacks);
        if (ui.has(root, "sweep"))
        {
            const sweep = ui.part(root, "sweep");
            ui[sweep].shown = aura.total > 0 && aura.left > 0;
            ui[sweep].share = aura.total > 0 ? clamp(aura.left / aura.total, 0, 1) : 0;
        }
        return root;
    }
}

/// Use the final button rectangles after UI layout. The icon and all its text stay inside the edge.
package DrawList drawButtons(Ui ui, const Button[] buttons, Quad[] quads, Vec4 gold, Vec4 white)
{
    quads ~= ui.draw.quads;
    foreach (ref button; buttons)
        if (button.lit)
            border(quads, ui.placeOf(button.root), button.light, gold, white);
    return DrawList(quads);
}

/// Audit 21 supplies the start and loop durations. Shape, falloff and samples are ours.
/// Trace a square, starting at its upper left. At birth project it onto a larger circle.
private void border(ref Quad[] quads, Vec4 box, float seconds, Vec4 gold, Vec4 white)
{
    import std.math : abs, sqrt;

    enum start = 0.7f, loop = 1.0f;
    const half = (box.z - box.x) / 2;
    const x = box.x + half, y = (box.y + box.w) / 2;
    const birth = max(0, 1 - seconds / start);
    const phase = max(0, (seconds - start) / loop) % 1;
    const steps = max(1, cast(int) ceil(half * 2));
    const thickness = max(1.0f, half / 12);
    // Paint the gold edge once, then add its soft light in one batch.
    // More samples overlap at larger UI scales. Keep their combined light steady.
    foreach (layer; 0 .. 3)
        foreach (side; 0 .. 4)
            foreach (i; 0 .. steps)
            {
                const u = float(i) / steps;
                const along = u * 2 - 1;
                const radius = half + thickness + half * birth * (1.7f / sqrt(1 + along * along) - 1);
                const dx = side == 0 ? along : side == 1 ? 1 : side == 2 ? -along : -1;
                const dy = side == 0 ? -1 : side == 1 ? along : side == 2 ? 1 : -along;
                const px = x + radius * dx, py = y + radius * dy;

                // Two bright heads travel at the same speed, half a lap apart.
                const distance = abs(((side + u) / 4 - phase + 1.25f) % 0.5f - 0.25f);
                const shine = birth + (1 - birth) * max(0, 1 - distance * 16);
                const colour = gold * (1 - shine) + white * shine;
                const r = thickness * (layer + 1) * (1 + shine * 0.5f);
                const alpha = layer == 0 ? 0.96f : (0.18f + shine * 0.12f) / (thickness * (layer + 1) * (layer + 1));
                Quad dot = {place: Vec4(px - r, py - r, px + r, py + r),
                    colour: Vec4(colour.x, colour.y, colour.z, alpha), adds: layer != 0};
                quads ~= dot;
            }
}

unittest // A refresh in the loop keeps its phase. Removal has no fade.
{
    Button button;
    button.glow(true, 0);
    button.glow(true, 0.7f);
    button.glow(true, 0.25f);
    assert(button.lit && button.light == 0.95f);
    button.glow(true, 1);
    assert(button.lit && button.light == 1.95f);
    button.glow(false, 0);
    assert(!button.lit && button.light == 0);
    button.glow(true, 0.25f);
    assert(button.lit && button.light == 0);
}

unittest // A 36 pixel button. After the start the two highlights travel one side per quarter second.
{
    const box = Vec4(0, 0, 36, 36);
    const gold = Vec4(1, 0.7f, 0, 1), white = Vec4(1, 1, 1, 1);
    Quad[] start, edge, quarter, lap;
    border(start, box, 0, gold, white);
    border(edge, box, 0.7f, gold, white);
    border(quarter, box, 0.95f, gold, white);
    border(lap, box, 1.7f, gold, white);
    assert(start[18].place.y < edge[18].place.y);
    assert(edge[0].colour.z == 1 && edge[36].colour.z == 0);
    assert(quarter[0].colour.z == 0 && quarter[36].colour.z == 1);
    assert(edge == lap);
}
