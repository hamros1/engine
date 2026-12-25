/// The frames of a side in a large fight: name, health, a cast and at most two marks each, so that the fight is seen between them. As WoW shows a raid
/// smaller than a party. Sizes and looks are ours.
module engine.client.smallframes;

import engine.client.castbar : CastBar;
import engine.client.controlmarks : BigEffect, ControlMarks;
import engine.client.health : Health;
import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, ScreenView, UnitView;
import std.algorithm : clamp, max, min;

/// With more than three on one side both are small. The player has a frame of their own and is not among the friends.
package bool isLarge(const ref ScreenView view)
{
    enum most = 3;
    return max(view.friends.length + 1, view.enemies.length) > most;
}

package struct SmallFrames
{
    private enum float apart = 42;              /// from the top of one to that of the next
    WidgetId root;
    private bool mirrored;                      /// it stands on the right, and its marks on its left
    private SmallFrame[] frames;
    private uint[] units;                       /// whom each of them shows
    private uint target;

    /// As large as the interface, whatever it hangs on.
    this(Ui ui, WidgetId root, bool mirrored, float scale = 1)
    {
        this.root = root;
        this.mirrored = mirrored;
        ui[root].scale = scale;
    }

    void show(Ui ui, const UnitView[] views, uint target, float seconds, Vec4 side, scope Vec4 delegate(const ref UnitView) castColour,
        const Vec4[3] controlColours)
    {
        this.target = target;
        units.length = 0;
        while (frames.length < views.length)
        {
            frames ~= SmallFrame(ui, ui.create("smallFrame", root), mirrored);
            ui[frames[$ - 1].root].offset = Vec2(0, -apart * (frames.length - 1.0f));
        }
        foreach (i, ref frame; frames)
        {
            const view = i < views.length ? views[i] : UnitView.init;
            if (view.there)
                units ~= view.unit;
            frame.show(ui, view, seconds, side, castColour(view), controlColours);
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        foreach (i, ref frame; frames)
            frame.draw(ui, paint, i < units.length && units[i] == target, unquiet);
    }

    /// Counted from 0. 0 for nobody, or somebody who is not in sight.
    uint unitOf(size_t place) const
    {
        return place < units.length ? units[place] : 0;
    }

    /// How far down they reach, in units from the top of the screen, or 0 when there are none. The places are those of the last layout.
    float ends(const Ui ui) const
    {
        return units.length ? ui.placeOf(frames[units.length - 1].root).y / ui.unit + apart : 0;
    }

    /// 0 when the click was on none of them.
    uint unitAt(WidgetId clicked) const
    {
        foreach (i, unit; units)
            if (frames[i].root == clicked)
                return unit;
        return 0;
    }

    void castEnded(Ui ui, uint unit, CastEnd how, Vec4 colour)
    {
        foreach (i, known; units)
            if (known == unit)
                frames[i].cast_.end(ui, how, colour);
    }

    /// The units have other numbers, or others come.
    void forget(bool casts)
    {
        foreach (ref frame; frames)
        {
            frame.bar = Health.init;
            if (casts)
                frame.cast_.state = CastBar.State.idle;
        }
    }
}

private struct SmallFrame
{
    WidgetId root;
    CastBar cast_;
    Health bar;
    private WidgetId name, health, dead;
    private BigEffect effect;
    private ControlMarks control;
    private bool mirrored, there, alive;
    private Vec4 side, healthColour;
    private float doomed = 0;

    this(Ui ui, WidgetId root, bool mirrored)
    {
        this.root = root;
        this.mirrored = mirrored;
        static foreach (part; ["name", "health", "dead"])
            mixin(part) = ui.part(root, part);
        cast_ = CastBar(ui, ui.create("smallCast", root), mirrored);
        const marks = [ui.part(root, "effect"), ui.part(root, "control")];
        float beside = 5;                       // the more important one stands nearer
        foreach (mark; marks)
        {
            const wide = ui[mark].size.x;
            ui[mark].offset.x = mirrored ? -beside - wide : ui[root].size.x + beside;
            beside += wide + 4;
        }
        effect = BigEffect(ui, marks[0]);
        control = ControlMarks(marks[1], ui[marks[1]].size.x);
    }

    void show(Ui ui, const ref UnitView view, float seconds, Vec4 side, Vec4 casting, const Vec4[3] controlColours)
    {
        ui[root].shown = there = view.there;
        if (!there)
        {
            bar = Health.init;
            cast_.state = CastBar.State.idle;
            return;
        }
        alive = view.alive;
        doomed = view.doomed;
        this.side = side;
        healthColour = view.healthColour;
        bar.feel(view.unit, view.maxHealth ? clamp(float(view.health) / view.maxHealth, 0, 1) : 0, seconds);
        ui[name].text = view.name;
        ui[name].alpha = alive ? 1 : 0.5f;
        ui[dead].shown = !alive;
        cast_.show(ui, view.cast_, seconds, casting);
        effect.show(ui, view.important);
        control.show(ui, view.controls[0 .. min(1, $)], controlColours);
    }

    /// The places are those of the last layout. The target has a pale edge around it, as on its plate.
    void draw(Ui ui, ref FlatVertex[] paint, bool isTarget, float unquiet) const
    {
        if (!there)
            return;
        const box = ui.placeOf(health), one = (box.w - box.y) / ui[health].size.y;
        const slant = (mirrored ? -leans : leans) * (box.w - box.y);
        if (isTarget)
            Strip(box, slant).draw(paint, paper, 0, 1, 3.4f * one);
        bar.draw(paint, box, mirrored, healthColour, one, unquiet, doomed);
        const edge = 4 * one / (box.z - box.x);
        Strip(box, slant).draw(paint, side, mirrored ? 1 - edge : 0, mirrored ? 1 : edge);
        cast_.draw(ui, paint);
    }
}

unittest // Three against three have large frames, four on either side small ones
{
    ScreenView view;
    view.friends.length = 2;
    view.enemies.length = 3;
    assert(!isLarge(view));
    view.enemies.length = 4;
    assert(isLarge(view));
    view.enemies.length = 1;                    // the others hide, and the frames stay as they are
    view.friends.length = 3;
    assert(isLarge(view));
}
