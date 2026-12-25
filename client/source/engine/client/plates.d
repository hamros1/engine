/// The plates over everybody's heads. Their rules are WoW's, and the bars are drawn as those of the frames.
module engine.client.plates;

import engine.client.castbar : drawCast;
import engine.client.controlmarks : BigEffect;
import engine.client.health : Health;
import engine.client.ink : black, leans, paper, Strip;
import engine.client.platespread : overOthers, shareAt;
import engine.client.pointers : Pointer, pointersOf, showPointers = drawPointers;
import engine.client.smallframes : isLarge;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.scale : pixelsInWorld;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, CastView, PlateView, ScreenView;
import std.algorithm : any, clamp, max, min;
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
    private bool large;                     /// many fight, and all but the target's are smaller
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
        large = isLarge(screen);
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

    /// The places are those of the last layout.
    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        foreach (ref plate; plates)
            if (ui[plate.root].shown)
                plate.draw(ui, paint, unquiet);
    }

    /// The farthest lies undermost and the target on top.
    void place(Ui ui, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf, const Vec4[5] colours)
    {
        import std.algorithm : sort;

        static struct Place
        {
            size_t number;
            float x, y, depth, size;
            float yards = 0;
        }
        enum float above = 0.6666667f;          // yards over the name's point
        enum float small = 0.7f;                // ours
        const scale = pixelsInWorld(window.x, window.y) / ui.unit;
        Place[] places;
        foreach (i, ref plate; views)
        {
            const at = nameOf(plate.unit);
            const seen = projection * Vec4(at.x, at.y, at.z + above, 1);
            if (seen.w > 0.2f && abs(seen.x) < seen.w * 1.2f && abs(seen.y) < seen.w * 1.2f)
            {
                const size = large && !plate.isTarget ? small : 1;
                const head = projection * Vec4(at.x, at.y, at.z, 1);
                places ~= Place(i, (seen.x / seen.w + 1) / 2 * window.x, topOver((seen.y / seen.w + 1) / 2 * window.y,
                    head.w > 0.2f ? (head.y / head.w + 1) / 2 * window.y : 0, scale * size * ui.unit), plate.isTarget ? 0 : seen.w, size, seen.w);
            }
        }
        // The target and then the lowest keep their places, and the others go over them.
        places.sort!((a, b) => (a.depth > 0) != (b.depth > 0) ? a.depth == 0 : a.y < b.y);
        float[3][] placed;
        foreach (ref one; places)
        {
            auto state = views[one.number].unit in states;
            const across = one.x / (scale * ui.unit), up = one.y / (scale * ui.unit);
            state.wanted = overOthers(placed, across, up, one.size) * shareAt(one.yards);
            placed ~= [across, up + state.wanted, one.size];
            one.y += state.lift * scale * ui.unit;
        }
        places.sort!((a, b) => a.depth > b.depth);
        while (plates.length < places.length)
            plates ~= Plate(ui, ui.create("plate", WidgetId.init, cast(uint) plates.length * 4));
        foreach (i, ref plate; plates)
        {
            ui[plate.root].shown = i < places.length;
            if (i >= places.length)
                continue;
            const view = &views[places[i].number];
            const own = scale * places[i].size;
            ui[plate.root].scale = own;
            ui[plate.root].offset = Vec2(places[i].x, places[i].y) * (1 / (own * ui.unit));
            ui[plate.root].alpha = !hasTarget || view.isTarget ? 1 : 0.498f;
            plate.show(ui, *view, states[view.unit], colours);
            // A name that would lie across a nearer plate is not written, and no more the name and the picture of a cast.
            bool covered(float from, float to)
            {
                return places[i + 1 .. $].any!((ref near) {
                    const one = scale * ui.unit * near.size;
                    return crosses((places[i].x - near.x) / one, (near.y - places[i].y) / one, from, to, states[views[near.number].unit].castAlpha > 0,
                        places[i].size / near.size);
                });
            }
            ui[plate.name].shown = !covered(0, 13);
            if (covered(32, 43))
                ui[plate.castName].shown = ui[plate.castIcon].shown = false;
        }
    }
}

/// How far below its top a plate ends with a cast, in the units of its rows.
private enum float foot = 43;

/// How high the top of a plate is, in pixels from below. From afar the yards over the head are only a few pixels, and it would hang over the body: so it ends above the head.
private float topOver(float above, float head, float unit) pure nothrow @nogc @safe
{
    return max(above, head + foot * unit);
}

unittest // 900 high and a head in the middle: a yard is 123 pixels at 9 yards and 22 at 50, two thirds of it 82 and 15. A plate with its cast is 43 * 1.434 = 61.7
{
    assert(topOver(450 + 82, 450, 1.434f) == 532 && abs(topOver(450 + 15, 450, 1.434f) - 511.66f) < 0.01);
}

/// Whether what lies so far below the top of a plate crosses the name, the bar or the cast of a nearer one, which lies so much further to the left
/// and higher. In the units of the nearer plate, as its rows give them. The other is so many times as large.
private bool crosses(float across, float lower, float from, float to, bool casts, float size = 1) pure nothrow @nogc @safe
{
    enum wide = 120, bar = 30;
    return abs(across) < wide * (1 + size) / 2 && lower + to * size > 0 && lower + from * size < (casts ? foot : bar);
}

unittest // The name of a plate 20 units lower lies on the bar of the nearer one, 35 lower only on its cast, and beside it on nothing
{
    assert(crosses(0, 20, 0, 13, false) && !crosses(0, 35, 0, 13, false) && crosses(0, 35, 0, 13, true));
    assert(crosses(100, 20, 0, 13, false, 0.7f) && !crosses(104, 20, 0, 13, false, 0.7f) && !crosses(0, -10, 0, 13, false, 0.7f));     // half as wide as both together
    assert(!crosses(130, 20, 0, 13, true) && !crosses(0, -14, 0, 13, true) && crosses(0, -14, 32, 43, false));
}

/// What a plate remembers between frames.
private struct PlateState
{
    int health;
    float hurt = 0;             /// seconds that the name stays red
    float fade = 0;             /// seconds since the cast was done, while faded
    bool fades;
    CastView cast_;             /// the last one
    Health bar;
    float wanted = 0, lift = 0; /// how much higher it lies than its place, not to cover another, in the units of its rows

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
        enum float rises = 120;     // units a second, ours
        lift = lift < wanted ? min(lift + rises * seconds, wanted) : max(lift - rises * seconds, wanted);
        hurt = plate.health < health ? 5 : max(0, hurt - seconds);
        health = plate.health;
        bar.feel(plate.unit, plate.maxHealth ? clamp(float(health) / plate.maxHealth, 0, 1) : 0, seconds);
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
    private WidgetId health, name, level, cast_, castIcon, castName;
    private BigEffect effect;
    private Health bar;
    private Vec4 healthColour, castColour;
    private float castShare = 0, castAlpha = 0, standFrom = 0;
    private bool isTarget;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["health", "name", "level", "castIcon", "castName"])
            mixin(part) = ui.part(root, part);
        cast_ = ui.part(root, "cast");
        effect = BigEffect(ui, ui.part(root, "effect"));
    }

    /// Colours: the name, the name of somebody just hurt, a cast, one that is done, and one that cannot be interrupted.
    void show(Ui ui, const ref PlateView view, const ref PlateState state, const Vec4[5] colours)
    {
        bar = state.bar.copy;
        healthColour = view.healthColour;
        isTarget = view.isTarget;
        ui[name].text = view.name;
        ui[name].colour = colours[state.hurt > 0];
        ui[level].text = text(view.level);
        ui[level].colour = view.levelColour;
        castAlpha = state.castAlpha;
        foreach (part; [castName, castIcon])
        {
            ui[part].shown = castAlpha > 0.004f;
            ui[part].alpha = castAlpha;
        }
        ui[castName].text = state.cast_.name;
        standFrom = state.cast_.active ? state.cast_.standFrom : 0;
        castColour = colours[state.fades ? 3 : state.cast_.shielded ? 4 : 2];
        castShare = state.fades || state.cast_.total <= 0 ? 1 : clamp(state.cast_.done / state.cast_.total, 0, 1);
        ui[castIcon].picture = AssetId.of(state.cast_.picture);
        effect.show(ui, view.important);
    }

    /// The target has a pale edge around it.
    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        const first = paint.length, box = ui.placeOf(health), one = (box.w - box.y) / ui[health].size.y;
        if (isTarget)
            Strip(box, -leans * (box.w - box.y)).draw(paint, paper, 0, 1, 2.8f * one);
        bar.draw(paint, box, true, healthColour, one, unquiet);
        const casts = paint.length;
        if (castAlpha > 0.004f)
        {
            const under = ui.placeOf(cast_);
            Strip(under, -leans * (under.w - under.y)).draw(paint, black, 0, 1, 1.5f * one);
            drawCast(paint, under, true, castColour, castShare, standFrom, one);
        }
        foreach (i, ref corner; paint[first .. $])
            corner.colour.w = corner.colour.w * ui[root].alpha * (first + i >= casts ? castAlpha : 1);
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
