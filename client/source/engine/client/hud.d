/// What lies over the world during a fight: frames, bars, buttons, errors and numbers. It knows only what it is told. The numbers and times are
/// those of WoW's interface files and WorldText.cpp, unless they say otherwise.
module engine.client.hud;

import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : DrawList, Quad;
import engine.scene.font : Font;
import engine.scene.frame : AssetId;
import engine.ui.defs;
import engine.ui.ui : pixelsInWorld, Ui, WidgetId;
import engine.uimodel.views;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.math : abs, ceil, round, sqrt;

enum NumberKind : ubyte { damage, critical, word }

final class Hud
{
    private Ui ui;
    private const(TextStyleDef)[] styles;
    private const(Font)[] fonts;
    const ColourId[string] colourNames;
    private const TextStyleId[string] styleNames;
    private Vec2 window;
    private float barWidth;

    private UnitFrame player, target;
    private CastBar ownCast, targetCast;
    private Button[12] buttons;
    private WidgetId combo;
    private WidgetId[2] hit;                /// plain and critical
    private Aura[] playerAuras, targetAuras;
    private Error[3] errors;                /// the newest first
    private Number[] numbers;
    private Plate[] plates;                 /// each above the one before it
    private PlateState[uint] plateStates;   /// by unit
    private const(PlateView)[] plateViews;
    private bool hasTarget;
    private float hitAge = 10;

    /// Keys are what the buttons say. The rows must have the screens that are created here.
    this(const WidgetDef[] widgets, const TextStyleDef[] styles, const ColourDef[] colours, const string[12] keys, const ColourId[string] colourNames,
        const TextStyleId[string] styleNames)
    {
        this.styles = styles;
        this.colourNames = colourNames;
        this.styleNames = styleNames;
        ui = new Ui(widgets, styles, colours);
        player = UnitFrame(ui, ui.create("player"));
        target = UnitFrame(ui, ui.create("target"));
        hit = [ui.part(player.root, "hit"), ui.part(player.root, "hitCritical")];
        ownCast = CastBar(ui, ui.create("castBar"));
        targetCast = CastBar(ui, ui.create("targetCast", target.root));
        combo = ui.create("combo", target.root);
        const bar = ui.create("actionBar");
        barWidth = ui[bar].size.x;
        foreach (i, ref button; buttons)
        {
            button.root = ui.create("actionButton", bar);
            ui[button.root].offset = Vec2(i * 42, 0);
            ui[ui.part(button.root, "key")].text = keys[i];
        }
        const errorRoot = ui.create("errors");
        foreach (i, ref error; errors)
            error.line = ui.part(errorRoot, text("line", i + 1));
    }

    Vec4 colour(string name) const
    {
        return ui.colour(colourNames[name]);
    }

    float fitBar(float width) const { return width / barWidth; }

    void resize(float width, float height, const Font[] fonts, float maxScale = float.infinity)
    {
        window = Vec2(width, height);
        this.fonts = fonts;
        ui.resize(width, height, fonts, maxScale);
    }

    /// The button gives way for a moment.
    void press(size_t slot)
    {
        buttons[slot].pressed = 0.1f;       // ours: in WoW for as long as the key is held
    }

    void error(string line)
    {
        foreach (i, ref one; errors)
            if (one.text == line && one.left > 0)
            {
                one.left = errorSeconds;        // ours: the same again does not fill the screen
                return;
            }
        foreach_reverse (i; 1 .. errors.length)
        {
            errors[i].text = errors[i - 1].text;
            errors[i].left = errors[i - 1].left;
        }
        errors[0].text = line;
        errors[0].left = errorSeconds;
    }

    private enum float errorSeconds = 5;

    /// Something that flies up over a place in the world.
    void number(Vec3 at, string what, NumberKind kind, bool bySpell)
    {
        numbers ~= Number(at, what, kind != NumberKind.word && bySpell ? colour("spellDamage") : colour("white"), kind);
    }

    /// What the player took, on the portrait.
    void struck(string what, bool critical)
    {
        foreach (i, part; hit)
            ui[part].text = i == critical ? what : "";
        hitAge = 0;
    }

    void castEnded(bool ofTarget, CastEnd how)
    {
        if (ofTarget)
            foreach (ref plate; plateViews)
                if (plate.isTarget && how == CastEnd.launched && plate.unit in plateStates)
                    plateStates[plate.unit].castDone();
        (ofTarget ? targetCast : ownCast).end(ui, how, how == CastEnd.launched ? colour("castDone") : colour("castStopped"));
    }

    /// Over which places numbers fly now, the oldest first.
    Vec3[] numberPlaces() const
    {
        Vec3[] places;
        foreach (ref one; numbers)
            places ~= one.at;
        return places;
    }

    /// The units on the plates have new numbers, 0 for whoever left.
    void renumber(scope uint delegate(uint unit) now)
    {
        PlateState[uint] kept;
        foreach (unit, state; plateStates)
            if (const id = now(unit))
                kept[id] = state;
        plateStates = kept;
    }

    /// Another target: what the old one did is forgotten.
    void targetChanged()
    {
        targetCast.state = CastBar.State.idle;
    }

    void show(const ScreenView view, float seconds)
    {
        player.show(ui, view.player, colour("hostile"), colour("friendly"));
        target.show(ui, view.target, colour("hostile"), colour("friendly"));
        ownCast.show(ui, view.player.cast_, seconds, colour("casting"));
        targetCast.show(ui, view.target.cast_, seconds, colour("casting"));

        ui[combo].shown = view.comboPoints > 0;
        foreach (i; 1 .. 6)
            ui[ui.part(combo, text("light", i))].shown = i <= view.comboPoints;
        followPlates(view, seconds);
        foreach (i, ref button; buttons)
            button.show(ui, view.slots[i], seconds, [colour("white"), colour("buttonLacksPower"), colour("buttonUnusable"), colour("grey"), colour("error")]);
        showTargetAuras(view.target.auras);
        showPlayerAuras(view.player.auras);
        foreach (ref error; errors)
        {
            error.left = max(0, error.left - seconds);
            ui[error.line].shown = error.left > 0;
            ui[error.line].text = error.text;
            ui[error.line].alpha = min(1, error.left);      // ours: the last second fades
        }
        hitAge += seconds;
        ui[hit[0]].alpha = ui[hit[1]].alpha = hitAge < 0.2f ? hitAge / 0.2f : hitAge < 0.9f ? 1 : max(0, 1 - (hitAge - 0.9f) / 0.3f);
        Number[] flying;
        foreach (ref one; numbers)
        {
            one.age += seconds;
            if (one.age < Number.duration)
                flying ~= one;
        }
        numbers = flying;
    }

    /// Harmful ones first on an enemy, then the others in rows below (TargetFrame.lua).
    private void showTargetAuras(const AuraView[] auras)
    {
        enum float startX = 5, startY = 32, gapY = 3, large = 21, small = 17, rowWidth = 122;
        size_t used;
        float top = startY;
        foreach (harmful; [true, false])
        {
            const gap = harmful ? 4.0f : 3.0f;
            float x = startX, width = 0, rowTop = top, rowHeight = 0, below = gapY;
            bool any;
            foreach (ref aura; auras)
            {
                if (aura.harmful != harmful)
                    continue;
                const size = aura.own ? large : small;
                if (any && width + size + gap > rowWidth)
                {
                    rowTop -= rowHeight + below;
                    x = startX;
                    width = 0;
                    rowHeight = 0;
                }
                width += width == 0 ? size : size + gap;
                if (used == targetAuras.length)
                    targetAuras ~= Aura(ui.create("targetAura", target.root));
                const root = targetAuras[used++].show(ui, aura);
                ui[root].size = Vec2(size, size);
                ui[root].offset = Vec2(x, rowTop);
                x += size + gap;
                rowHeight = max(rowHeight, size);
                any = true;
            }
            if (any)
                top = rowTop - rowHeight - gapY;
        }
        foreach (ref rest; targetAuras[used .. $])
            ui[rest.root].shown = false;
        const under = top < startY ? top - 12 : 7;      // ours: WoW hangs it 15 under the last row's first icon
        ui[targetCast.root].offset = Vec2(25, min(7, under));
    }

    /// At the top right, eight in a row from right to left, harmful ones in rows of their own (BuffFrame.lua).
    private void showPlayerAuras(const AuraView[] auras)
    {
        size_t used;
        int row;
        foreach (harmful; [false, true])
        {
            int column;
            foreach (ref aura; auras)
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
                const root = playerAuras[used++].show(ui, aura);
                ui[root].offset = Vec2(-205 - column * 35, -13 - row * 45);     // the height of a row is ours
                ui[ui.part(root, "time")].text = aura.total == 0 ? "" : aura.left >= 60 ? text(cast(int) ceil(aura.left / 60), " m")
                    : text(cast(int) ceil(aura.left), " s");
                column++;
            }
            row += column > 0;
        }
        foreach (ref rest; playerAuras[used .. $])
            ui[rest.root].shown = false;
    }

    private void followPlates(const ref ScreenView view, float seconds)
    {
        plateViews = view.plates;
        hasTarget = view.hasTarget;
        PlateState[uint] now;
        foreach (ref plate; view.plates)
        {
            auto state = plateStates.get(plate.unit, PlateState(plate.health));
            state.pass(plate, seconds);
            now[plate.unit] = state;
        }
        plateStates = now;
    }

    /// The farthest lies undermost and the target on top.
    private void placePlates(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf)
    {
        import std.algorithm : sort;

        static struct Place
        {
            size_t number;
            float x, y, depth;
        }
        enum float above = 0.6666667f;          // yards over the name's point
        Place[] places;
        foreach (i, ref plate; plateViews)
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
            const view = &plateViews[places[i].number];
            ui[plate.root].scale = scale;
            ui[plate.root].offset = Vec2(places[i].x, places[i].y) * (1 / (scale * ui.unit));
            ui[plate.root].alpha = !hasTarget || view.isTarget ? 1 : 0.498f;
            plate.show(ui, *view, plateStates[view.unit], [colour("white"), colour("justHurt"), colour("casting"), colour("castDone")]);
        }
    }

    /// The numbers lie under the plates, and those under the frames. Projection is the one that the world was drawn with, and nameOf gives the
    /// point over a unit's head where its name belongs.
    DrawList draw(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf)
    {
        placePlates(projection, nameOf);
        Quad[] quads;
        foreach (ref one; numbers)
        {
            one.find(projection, window, font("damage"), numbers);
            one.draw(window, font("damage"), quads);
        }
        return DrawList(quads ~ ui.draw.quads);
    }

    private ref const(Font) font(string style) const
    {
        return fonts[styleNames[style].value - 1];
    }
}

private struct UnitFrame
{
    WidgetId root;
    private WidgetId portrait, health, power, name, level, healthText, powerText, nameBack, dead;
    private bool mirrored;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["portrait", "health", "power", "name", "level", "healthText", "powerText"])
            mixin(part) = ui.part(root, part);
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
        ui[power].share = unit.maxPower ? clamp(float(unit.power) / unit.maxPower, 0, 1) : 0;
        ui[power].colour = unit.powerColour;
        ui[healthText].text = mirrored && !unit.alive ? "" : text(unit.health, " / ", unit.maxHealth);
        ui[powerText].text = text(unit.power, " / ", unit.maxPower);
        if (mirrored)
        {
            ui[nameBack].colour = unit.hostile ? hostile : friendly;
            ui[dead].shown = !unit.alive;
        }
    }
}

private struct CastBar
{
    enum State : ubyte { idle, casting, over }

    WidgetId root;
    State state;
    private WidgetId bar, name, stopped, icon, spark, flash;
    private float hold = 0, shine = 0, alpha = 1;
    private bool shines;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        bar = ui.part(root, "bar");
        name = ui.part(root, "text");
        static foreach (part; ["stopped", "icon", "spark", "flash"])
            mixin(part) = ui.part(root, part);
    }

    /// Green and a flash, or red for a second. Then it fades.
    void end(Ui ui, CastEnd how, Vec4 colour)
    {
        if (state != State.casting)
            return;
        state = State.over;
        shines = how == CastEnd.launched;
        hold = shines ? 0 : 1;
        shine = 0;
        alpha = 1;
        ui[bar].share = 1;
        ui[bar].colour = colour;
        ui[spark].shown = false;
        ui[name].shown = shines;
        ui[stopped].shown = !shines;
    }

    void show(Ui ui, const ref CastView cast_, float seconds, Vec4 colour)
    {
        if (cast_.active)
        {
            state = State.casting;
            const share = cast_.total > 0 ? clamp(cast_.done / cast_.total, 0, 1) : 1;
            ui[bar].share = share;
            ui[bar].colour = colour;
            ui[name].text = cast_.name;
            ui[icon].picture = AssetId.of(cast_.picture);
            ui[spark].offset = Vec2(share * ui[root].size.x, 2);
            ui[spark].shown = ui[name].shown = true;
            ui[stopped].shown = false;
            shine = 0;
            alpha = 1;
        }
        else if (state == State.casting)
            state = State.idle;
        else if (state == State.over)
        {
            // WoW counts in frames, a fifth and a twentieth in each; this is the same at 60 a second
            if (hold > 0)
                hold -= seconds;
            else if (shines && shine < 1)
                shine = min(1, shine + 12 * seconds);
            else
                alpha -= 3 * seconds;
            if (alpha <= 0)
                state = State.idle;
        }
        ui[root].shown = state != State.idle;
        ui[root].alpha = max(0, alpha);
        ui[flash].alpha = shine;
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
        if (plate.cast_.active && plate.isTarget)
        {
            cast_ = plate.cast_;
            fades = false;
        }
        else if (fades && plate.isTarget && fade < 1)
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

/// NamePlateFrame.cpp. Only the target's plate has a cast bar.
private struct Plate
{
    WidgetId root;
    private WidgetId health, name, level, castBorder, cast_, castIcon;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        static foreach (part; ["health", "name", "level", "castBorder", "castIcon"])
            mixin(part) = ui.part(root, part);
        cast_ = ui.part(root, "cast");
    }

    /// Colours: the name, the name of somebody just hurt, a cast, and one that is done.
    void show(Ui ui, const ref PlateView view, const ref PlateState state, const Vec4[4] colours)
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
        ui[cast_].colour = colours[state.fades ? 3 : 2];
        ui[cast_].share = state.fades || state.cast_.total <= 0 ? 1 : clamp(state.cast_.done / state.cast_.total, 0, 1);
        ui[castIcon].picture = AssetId.of(state.cast_.picture);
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

private struct Button
{
    WidgetId root;
    float pressed = 0;

    /// Colours: usable, lacks power, unusable, the key, and the key of something too far away.
    void show(Ui ui, const ref SlotView slot, float seconds, const Vec4[5] colours)
    {
        pressed = max(0, pressed - seconds);
        const icon = ui.part(root, "icon"), sweep = ui.part(root, "sweep"), number = ui.part(root, "seconds");
        ui[icon].shown = slot.there;
        ui[icon].picture = AssetId.of(slot.picture);
        ui[icon].colour = colours[slot.usable ? 0 : slot.lacksPower ? 1 : 2];
        ui[ui.part(root, "border")].colour = colours[slot.there && slot.lacksPower ? 1 : 0];
        ui[ui.part(root, "key")].colour = colours[slot.tooFar ? 4 : 3];
        ui[ui.part(root, "pushed")].shown = pressed > 0;
        ui[sweep].shown = slot.cooldownLeft > 0;
        ui[sweep].share = slot.cooldownTotal > 0 ? clamp(slot.cooldownLeft / slot.cooldownTotal, 0, 1) : 0;
        ui[number].shown = slot.cooldownLeft > 0 && slot.cooldownTotal > 1.5f;      // not for the global one
        ui[number].text = slot.cooldownLeft >= 60 ? text(cast(int) ceil(slot.cooldownLeft / 60), "m") : text(cast(int) ceil(slot.cooldownLeft));
    }
}

private struct Aura
{
    WidgetId root;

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

private struct Error
{
    WidgetId line;
    string text;
    float left = 0;
}

/// WorldText.cpp. Heights are parts of the window's diagonal, as in WoW.
private struct Number
{
    enum float duration = 1.5f;

    Vec3 at;
    string text;
    Vec4 colour;
    NumberKind kind;
    float age = 0;
    private float shift = 0;            /// pixels above where it would be
    private bool placed, visible;
    private Vec2 middle, size;          /// in pixels, without the jump of a critical one

    /// Yards above where it began.
    float rise() const
    {
        return kind == NumberKind.critical ? 0 : age / duration * 2;
    }

    /// A critical one jumps to twice its size in the first tenth of its time, and back in the second.
    float height() const
    {
        const share = age / duration;
        if (kind != NumberKind.critical)
            return 0.018333333f;
        const jump = share < 0.1f ? 0.1f + share / 0.1f * 1.9f : share < 0.2f ? 2 - (share - 0.1f) / 0.1f : 1;
        return jump * 0.0275f;
    }

    float alpha() const
    {
        const fadesAt = kind == NumberKind.damage ? 0.76f : 1.0f;
        if (age < 0.15f)
            return age / duration;              // WoW divides by the whole time here, so that it jumps to full at 0.15 s
        return age < fadesAt ? 1 : 1 - (age - fadesAt) / (duration - fadesAt);
    }

    /// Where it is on the screen now. When it appears it looks for a free place above the others, and keeps that distance. WoW looks for a place
    /// too; this way of doing it is ours.
    void find(const Mat4 projection, Vec2 window, const ref Font font, const Number[] others)
    {
        const seen = projection * Vec4(at.x, at.y, at.z + rise, 1);
        visible = seen.w > 0 && font.height > 0;
        if (!visible)
            return;
        const diagonal = sqrt(window.x * window.x + window.y * window.y);
        const line = (kind == NumberKind.critical ? 0.0275f : 0.018333333f) * diagonal;
        middle = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y - shift);
        size = Vec2(font.widthOf(text) * line / font.height, line);
        if (placed)
            return;
        for (bool free = false; !free;)
        {
            free = true;
            foreach (ref other; others)
                if (other.placed && other.visible && abs(other.middle.x - middle.x) < (other.size.x + size.x) / 2
                    && abs(other.middle.y - middle.y) < (other.size.y + size.y) / 2 - 0.5f)
                {
                    const up = middle.y - (other.middle.y - (other.size.y + size.y) / 2);
                    middle.y -= up;
                    shift += up;
                    free = false;
                }
        }
        placed = true;
    }

    void draw(Vec2 window, const ref Font font, ref Quad[] quads) const
    {
        if (!visible)
            return;
        const diagonal = sqrt(window.x * window.x + window.y * window.y);
        const scale = height * diagonal / font.height, wide = font.widthOf(text) * scale, high = font.height * scale;
        const x = clamp(middle.x - wide / 2, 0, max(0, window.x - wide)), y = clamp(middle.y - high / 2, 0, max(0, window.y - high));
        const shadow = 0.002f * diagonal;
        void put(Vec2 corner, Vec4 colour)
        {
            Quad[] letters;
            font.write(text, Vec2(0, 0), colour, letters);
            foreach (ref quad; letters)
            {
                quad.place = Vec4(quad.place.x * scale + corner.x, quad.place.y * scale + corner.y, quad.place.z * scale + corner.x,
                    quad.place.w * scale + corner.y);
                quads ~= quad;
            }
        }
        put(Vec2(round(x + shadow), round(y + shadow)), Vec4(0, 0, 0, alpha / 2));
        put(Vec2(round(x), round(y)), Vec4(colour.x, colour.y, colour.z, alpha));
    }
}

unittest // three numbers at one moment stand above each other and stay so
{
    import engine.scene.font : Letter;
    import engine.scene.frame : Camera;

    Font font = {height: 20};
    font.letters['1'] = Letter(Vec4(0, 0, 1, 1), 0, 0, 10, 20, 10);
    const projection = Camera(Vec3(0, 0, 0)).projection(4 / 3.0f);
    auto numbers = new Number[3];
    foreach (ref one; numbers)
        one = Number(Vec3(10, 0, 0), "1");
    foreach (moment; 0 .. 2)
    {
        foreach (ref one; numbers)
        {
            one.age = moment;
            one.find(projection, Vec2(800, 600), font, numbers);
        }
        foreach (i; 1 .. 3)                     // a line is 0.018333 of the diagonal, 1000
            assert(abs(numbers[i - 1].middle.y - numbers[i].middle.y - 18.3333) < 0.01);
    }
}

unittest // a number: how it grows, rises and fades
{
    Number critical = {kind: NumberKind.critical};
    critical.age = 0.15;
    assert(abs(critical.height - 0.055) < 1e-6 && critical.alpha == 1 && critical.rise == 0);
    critical.age = 0.9;
    assert(abs(critical.height - 0.0275) < 1e-6);
    Number plain = {kind: NumberKind.damage};
    plain.age = 1.13;
    assert(abs(plain.alpha - 0.5) < 1e-5 && abs(plain.rise - 1.50667) < 1e-4);
}
