/// The buttons of the action bar as leaning panels of ink, and the icons of auras. How they look is ours.
module engine.client.buttons;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex, Quad;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : cutText;
import engine.uimodel.views : barRow, firstBar, SlotView, AuraView;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.math : ceil, round, sin;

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
    private enum float stamps = 0.3f, opens = 0.35f;      /// seconds. Ours, as everything about how a button looks

    WidgetId root;
    float pressed = 0;
    float light = 0;
    bool lit;
    private WidgetId icon;
    private SlotView slot;
    private Vec4 tint;
    private float clock = 0, step = 0;                   /// step: seconds since the last stroke
    private float stamp = 0;                            /// what is left of the moment in which it is ready again
    private uint seed;
    private bool shown = true;

    void create(Ui ui, WidgetId bar, size_t i)
    {
        root = ui.create("actionButton", bar);
        if (i < firstBar)
            ui[root].offset = Vec2(i % barRow * 46, i / barRow * 46);
        else                                // down the edge, the third row outermost, as WoW's two bars on the right
            ui[root].offset = Vec2(i / barRow == 2 ? 46 : 0, (barRow - 1 - i % barRow) * 46);
        icon = ui.part(root, "icon");
        seed = cast(uint) i * 1009 + 5;
    }

    void shows(Ui ui, bool there)
    {
        ui[root].shown = shown = there;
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
    void show(Ui ui, const ref SlotView now, float seconds, const Vec4[6] colours)
    {
        glow(now.there && now.glows, seconds);
        pressed = max(0, pressed - seconds);
        follow(now, seconds);
        tint = colours[lookOf(now)];
        const number = ui.part(root, "seconds"), count = ui.part(root, "count"), name = ui.part(root, "name");
        ui[name].text = now.name.length ? cutText(ui.fontOf(name), now.name, ui[root].size.x * ui.unit) : "";
        ui[count].shown = now.there && now.uses.length;
        ui[count].text = now.uses;
        ui[ui.part(root, "key")].colour = colours[now.tooFar ? 5 : 4];
        ui[number].shown = isLong(now);
        ui[number].text = now.cooldownLeft >= 60 ? text(cast(int) ceil(now.cooldownLeft / 60), "m") : text(cast(int) ceil(now.cooldownLeft));
    }

    private void follow(const ref SlotView now, float seconds)
    {
        clock += seconds;
        step = now.steps != slot.steps ? 0 : step + seconds;
        const ready = isLong(slot) && !isLong(now) && now.there && now.picture == slot.picture, turned = now.changed && slot.there && now.picture != slot.picture;
        stamp = ready || turned ? stamps : max(0, stamp - seconds);
        slot = now;
    }

    /// For the next match.
    void clear()
    {
        pressed = stamp = step = 0;
        slot = SlotView.init;
        glow(false, 0);
    }

    /// Not the global one.
    private static bool isLong(const ref SlotView slot)
    {
        return slot.cooldownLeft > 0 && slot.cooldownTotal > 1.5f;
    }

    private Strip panel(Ui ui, float unquiet) const
    {
        auto box = ui.placeOf(icon);
        const one = (box.w - box.y) / ui[icon].size.y;
        if (pressed > 0)                    // punched in
            box = Vec4(box.x + 3 * one, box.y + 4 * one, box.z - 3 * one, box.w - 2 * one);
        else if (lit || slot.answers)       // it comes loose from the row
            box = Vec4(box.x - 3 * one, box.y - 9 * one, box.z + 3 * one, box.w - 3 * one);
        if (slot.answers && unquiet > 0)
        {
            const moment = drawing(seed, clock * 2.4f, true);
            const by = Vec2(chance(moment) - 0.5f, chance(moment + 1) - 0.5f) * (5 * one * unquiet);
            box = Vec4(box.x + by.x, box.y + by.y, box.z + by.x, box.w + by.y);
        }
        return Strip(box, 0.24f * (box.w - box.y), 1.5f * one, seed);
    }

    /// What reaches out beyond the panel and lies under all of them: the open tear, the call to answer a cast and the splash of a press.
    package void drawBehind(Ui ui, ref FlatVertex[] paint, Vec4 gold, Vec4 alarm, float unquiet) const
    {
        const strip = panel(ui, 0);
        const middle = Vec2((strip.box.x + strip.box.z) / 2, (strip.box.y + strip.box.w) / 2), half = strip.width / 2;
        void burst(float size, int points, uint moment, Vec4 colour)
        {
            Vec2 reach(float more) { return Vec2(size + more, (size + more) * 1.25f) * half; }
            star(paint, middle, reach(0.14f), points, moment, black);
            star(paint, middle, reach(0), points, moment, colour);
            star(paint, middle, reach(-0.3f), points, moment, mixed(colour, paper, 0.7f));
        }
        if (lit)
            burst(1.9f + 0.9f * max(0, 1 - light / opens), 11, drawing(seed, clock, unquiet > 0), gold);
        if (slot.answers)
            burst(1.95f, 17, drawing(seed + 7, clock, unquiet > 0), alarm);
        if (pressed > 0)
            star(paint, middle, Vec2(1.7f, 1.6f) * half, 9, drawing(seed, clock * 0.4f, unquiet > 0), black);
    }

    package void draw(Ui ui, ref FlatVertex[] paint, ref Quad[] quads, Vec4 gold, Vec4 alarm, float unquiet) const
    {
        const strip = panel(ui, unquiet);
        const one = (strip.box.w - strip.box.y) / ui[icon].size.y;
        if (!slot.there)
        {
            strip.draw(paint, Vec4(0.03f, 0.02f, 0.05f, 0.45f), 0, 1, 1.5f * one);
            return;
        }
        strip.draw(paint, black, 0, 1, 4 * one);
        strip.draw(paint, slot.answers ? alarm : lit ? gold : slot.usable ? paper : mixed(paper, black, 0.6f), 0, 1, (lit || slot.answers ? 2.6f : 1.4f) * one);
        if (slot.steps && !lit)
            drawSteps(paint, strip, one, gold);
        picture(quads, strip, unquiet > 0);
    }

    /// Strokes close around the button, one for each step to its bonus. The newest is still being drawn.
    private void drawSteps(ref FlatVertex[] paint, const Strip strip, float one, Vec4 gold) const
    {
        const out_ = 5 * one, w = strip.width;
        const Vec2[5] corners = [strip.at(-out_, 1, out_), strip.at(-out_, 0, out_), strip.at(w + out_, 0, out_), strip.at(w + out_, 1, out_), strip.at(-out_, 1, out_)];
        foreach (i; 0 .. slot.stepsOf)
        {
            const done = i < slot.steps;
            const from = 4.0f * i / slot.stepsOf + 0.06f, whole = 4.0f * (i + 1) / slot.stepsOf - 0.06f;
            const to = done && i + 1 == slot.steps ? from + (whole - from) * min(1, step / 0.12f) : whole;
            float here = from;
            while (here < to)
            {
                const side = cast(size_t) here, next = min(to, side + 1.0f);
                const way = corners[side + 1] - corners[side];
                const a = corners[side] + way * (here - side), b = corners[side] + way * (next - side);
                if (done)
                {
                    stroke(paint, a, b, 7 * one, black, 0.7f);
                    stroke(paint, a, b, 4.5f * one, gold, 0.6f);
                }
                else
                    stroke(paint, a, b, 1.5f * one, Vec4(black.x, black.y, black.z, 0.6f), 1);
                here = next;
            }
        }
    }

    /// The picture leans with its panel. While it recovers it is dark, and bright ink rises in it.
    private void picture(ref Quad[] quads, const Strip strip, bool waves) const
    {
        const lines = max(1, cast(int) round(strip.height)), id = AssetId.of(slot.picture);
        const left = slot.cooldownTotal > 0 ? clamp(slot.cooldownLeft / slot.cooldownTotal, 0, 1) : 0;
        const shade = isLong(slot) ? 0.27f : 0.6f;          // the global one passes too often to darken the whole bar
        const dark = Vec4(tint.x * shade, tint.y * shade, tint.z * shade, tint.w);
        Vec4 place(int line, float from, float to)
        {
            const x = strip.box.x + strip.slant * (0.5f - (line + 0.5f) / lines), y = strip.box.y + line;
            return Vec4(x + from * strip.width, y, x + to * strip.width, y + 1);
        }
        enum columns = 9;
        enum float wave = 0.05f;
        foreach (line; 0 .. lines)
        {
            const high = float(line) / lines;
            void piece(float from, float to, Vec4 colour)
            {
                Quad quad = {place: place(line, from, to), part: Vec4(from, high, to, float(line + 1) / lines), colour: colour, picture: id};
                quads ~= quad;
            }
            if (high >= left + wave || !left)
                piece(0, 1, tint);
            else
                piece(0, 1, dark);
            if (left && high < left + wave && high >= left - wave)
                foreach (i; 0 .. columns)
                    if (high >= left + wave * sin(i * 1.9f + (waves ? clock * 7 : 0)))
                        piece(float(i) / columns, float(i + 1) / columns, tint);
        }
        if (stamp > 0)
            foreach (line; 0 .. lines)
            {
                Quad quad = {place: place(line, 0, 1), colour: Vec4(1, 1, 1, 0.9f * stamp / stamps), adds: true};
                quads ~= quad;
            }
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

/// The places are those of the last layout.
package void drawButtons(Ui ui, const Button[] buttons, ref FlatVertex[] paint, ref Quad[] quads, Vec4 gold, Vec4 alarm, float unquiet)
{
    foreach (ref button; buttons)
        if (button.shown)
            button.drawBehind(ui, paint, gold, alarm, unquiet);
    foreach (loose; [false, true])          // what calls lies over its neighbours
        foreach (ref button; buttons)
            if (button.shown && loose == (button.lit || button.slot.answers))
                button.draw(ui, paint, quads, gold, alarm, unquiet);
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

unittest // A picture 40 high, half recovered: far above the middle all is dark, far below all bright, and every line leans.
{
    Button button;
    button.slot = SlotView(true, "x", true);
    button.slot.cooldownLeft = 3;
    button.slot.cooldownTotal = 6;
    button.tint = Vec4(1, 1, 1, 1);
    Quad[] all;
    button.picture(all, Strip(Vec4(0, 0, 40, 40), 10), true);
    assert(all[0].colour.x < 0.3f && all[$ - 1].colour.x == 1);
    assert(all[0].place.x > 4.8f && all[$ - 1].place.x < -4.8f);
    foreach (ref quad; all)
        assert(quad.place.y >= 18 && quad.place.y < 22 || (quad.colour.x == 1) == (quad.place.y >= 20));
}

unittest // A button that becomes another flashes, and not when it goes back.
{
    Button button;
    SlotView plain = {there: true, picture: "x"}, form = {there: true, picture: "y", changed: true};
    button.follow(plain, 0.1f);
    button.follow(form, 0.1f);
    assert(button.stamp > 0);
    button.follow(form, 1);
    button.follow(plain, 0.1f);
    assert(button.stamp == 0);
}

unittest // The stamp comes when a cooldown of its own ends, not after the global one.
{
    foreach (total; [1.0f, 6.0f])
    {
        Button button;
        SlotView cooling = {there: true, picture: "x", cooldownLeft: 0.1f, cooldownTotal: total}, shared_ = {there: true, picture: "x", cooldownLeft: 0.9f, cooldownTotal: 1};
        button.follow(cooling, 0.1f);
        assert(button.stamp == 0);
        button.follow(shared_, 0.1f);           // it ends while the global one runs
        assert((button.stamp > 0) == (total == 6));
        button.follow(cooling, 0.1f);
        button.clear();
        button.follow(shared_, 0.1f);
        assert(button.stamp == 0);
    }
}
