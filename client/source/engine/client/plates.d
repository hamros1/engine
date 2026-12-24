/// The plates over everybody's heads.
module engine.client.plates;

import engine.client.controlmarks : BigEffect;
import engine.client.pointers : Pointer, pointersOf, showPointers = drawPointers;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.scale : pixelsInWorld;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, CastView, PlateView, ScreenView;
import std.algorithm : clamp, max;
import std.conv : text;
import std.math : abs;

/// 0 for a level far above the viewer's to 4 for one that is no challenge. NamePlateFrame.cpp:92
package size_t levelStep(int level, int own) pure nothrow @nogc @safe
{
    static immutable ubyte[8] green = [4, 4, 5, 5, 6, 6, 7, 7];     // by five levels of one's own; 8 after that
    const above = level - own;
    if (above >= -2)
        return above >= 5 ? 0 : above >= 3 ? 1 : 2;
    return -above <= (own / 5 < green.length ? green[own / 5] : 8) ? 3 : 4;
}

@safe unittest
{
    assert(levelStep(80, 80) == 2 && levelStep(82, 80) == 2 && levelStep(83, 80) == 1 && levelStep(85, 80) == 0);
    assert(levelStep(77, 80) == 3 && levelStep(72, 80) == 3 && levelStep(71, 80) == 4 && levelStep(5, 10) == 3 && levelStep(4, 10) == 4);
}

package struct Plates
{
    private Plate[] plates;                 /// each above the one before it
    private PlateState[uint] states;        /// by unit
    private const(PlateView)[] views;
    private bool hasTarget;
    private Pointer[] pointers;

    void clear()
    {
        states = null;
        views = null;
        pointers = null;
    }

    /// A cast is done, and its bar lights up.
    void castDone(uint unit)
    {
        if (auto state = unit in states)
            state.castDone();
    }

    /// The units on the plates have new numbers, 0 for whoever left.
    void renumber(scope uint delegate(uint unit) now)
    {
        PlateState[uint] kept;
        foreach (unit, state; states)
            if (const id = now(unit))
                kept[id] = state;
        states = kept;
    }

    void follow(const ref ScreenView screen, float seconds)
    {
        views = screen.plates;
        hasTarget = screen.hasTarget;
        pointers = pointersOf(screen);
        PlateState[uint] now;
        foreach (ref plate; views)
        {
            auto state = states.get(plate.unit, PlateState(plate.health));
            state.pass(plate, seconds);
            now[plate.unit] = state;
        }
        states = now;
    }

    /// Those who are not in the picture are pointed at.
    void drawPointers(ref FlatVertex[] paint, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf) const
    {
        showPointers(paint, pointers, projection, window, nameOf);
    }

    /// The farthest lies undermost and the target on top.
    void place(Ui ui, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf, const Vec4[5] colours)
    {
        import std.algorithm : sort;

        static struct Place
        {
            size_t number;
            float x, y, depth;
        }
        enum float above = 0.6666667f;          // yards over the name's point
        Place[] places;
        foreach (i, ref plate; views)
        {
            const at = nameOf(plate.unit);
            const seen = projection * Vec4(at.x, at.y, at.z + above, 1);
            if (seen.w > 0.2f && abs(seen.x) < seen.w * 1.2f && abs(seen.y) < seen.w * 1.2f)
                places ~= Place(i, (seen.x / seen.w + 1) / 2 * window.x, (seen.y / seen.w + 1) / 2 * window.y, plate.isTarget ? 0 : seen.w);
        }
        places.sort!((a, b) => a.depth > b.depth);
        while (plates.length < places.length)
            plates ~= Plate(ui, ui.create("plate", WidgetId.init, cast(uint) plates.length * 4));
        const scale = pixelsInWorld(window.x, window.y) / ui.unit;
        foreach (i, ref plate; plates)
        {
            ui[plate.root].shown = i < places.length;
            if (i >= places.length)
                continue;
            const view = &views[places[i].number];
            ui[plate.root].scale = scale;
            ui[plate.root].offset = Vec2(places[i].x, places[i].y) * (1 / (scale * ui.unit));
            ui[plate.root].alpha = !hasTarget || view.isTarget ? 1 : 0.498f;
            plate.show(ui, *view, states[view.unit], colours);
        }
    }
}

/// What a plate remembers between frames.
private struct PlateState
{
    int health;
    float hurt = 0;             /// seconds that the name stays red
    float fade = 0;             /// seconds since the cast was done, while faded
    bool fades;
    CastView cast_;             /// the last one

    void castDone()
    {
        if (cast_.active)
        {
            fades = true;
            fade = 0;
        }
    }

    void pass(const ref PlateView plate, float seconds)
    {
        hurt = plate.health < health ? 5 : max(0, hurt - seconds);
        health = plate.health;
        if (plate.cast_.active)
        {
            cast_ = plate.cast_;
            fades = false;
        }
        else if (fades && fade < 1)
        {
            cast_.active = false;
            fade += seconds;
        }
        else
        {
            cast_ = CastView.init;
            fades = false;
        }
    }

    /// WoW takes the share that is left of a second, and in each frame multiplies what is there with it. This is the same at 60 a second.
    float castAlpha() const
    {
        import std.math : exp;

        return cast_.active ? 1 : fades ? exp(-30 * fade * fade) : 0;
    }
}

/// NamePlateFrame.cpp. WoW shows a cast on the target's plate only; ours are on all.
private struct Plate
{
    WidgetId root;
    private WidgetId health, name, level, castBorder, cast_, castIcon;
    private BigEffect effect;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["health", "name", "level", "castBorder", "castIcon"])
            mixin(part) = ui.part(root, part);
        cast_ = ui.part(root, "cast");
        effect = BigEffect(ui, ui.part(root, "effect"));
    }

    /// Colours: the name, the name of somebody just hurt, a cast, one that is done, and one that cannot be interrupted.
    void show(Ui ui, const ref PlateView view, const ref PlateState state, const Vec4[5] colours)
    {
        ui[health].share = view.maxHealth ? clamp(float(view.health) / view.maxHealth, 0, 1) : 0;
        ui[health].colour = view.healthColour;
        ui[name].text = view.name;
        ui[name].colour = colours[state.hurt > 0];
        ui[level].text = text(view.level);
        ui[level].colour = view.levelColour;
        const alpha = state.castAlpha;
        foreach (part; [castBorder, cast_, castIcon])
        {
            ui[part].shown = alpha > 0.004f;
            ui[part].alpha = alpha;
        }
        ui[cast_].colour = colours[state.fades ? 3 : state.cast_.shielded ? 4 : 2];
        ui[cast_].share = state.fades || state.cast_.total <= 0 ? 1 : clamp(state.cast_.done / state.cast_.total, 0, 1);
        ui[castIcon].picture = AssetId.of(state.cast_.picture);
        effect.show(ui, view.important);
    }
}

unittest // a plate: red for five seconds after a wound, and a cast that fades when done but goes at once when stopped
{
    PlateView view = {health: 100, maxHealth: 100, isTarget: true, cast_: CastView(true, "", "", 1, 2)};
    auto state = PlateState(100);
    state.pass(view, 0.1);
    assert(state.hurt == 0 && state.castAlpha == 1);
    view.health = 90;
    state.pass(view, 0.1);
    assert(state.hurt == 5);
    state.castDone();
    view.cast_.active = false;
    state.pass(view, 0.1);
    assert(state.fades && abs(state.castAlpha - 0.7408) < 1e-3 && abs(state.hurt - 4.9) < 1e-5);
    view.cast_.active = true;
    state.pass(view, 0.1);
    view.cast_.active = false;
    state.pass(view, 0.1);
    assert(state.castAlpha == 0);
}
