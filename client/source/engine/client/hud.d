/// What lies over the world during a fight: frames, bars, buttons, errors and numbers. It knows only what it is told. The numbers and times are
/// those of WoW's interface files and WorldText.cpp, unless they say otherwise.
module engine.client.hud;

import engine.client.auras : showPlayerAuras;
import engine.client.buttons;
import engine.client.castbar : CastBar;
import engine.client.errorlines : ErrorLines;
import engine.client.input.bindings : Bindings, Chord;
import engine.client.macros : Macros;
import engine.client.macrowindow : MacroWindow;
import engine.client.menu : Menu;
import engine.client.models : Models;
import engine.client.otherframe : OtherFrame;
import engine.client.tooltipbox : TooltipBox;
import engine.client.spellbook : Carried, SpellBook;
import engine.client.talentwindow : TalentWindow;
import engine.client.unitframe : UnitFrame;
import engine.client.worldtext : Number, NumberKind;
import engine.core.input : InputEvent;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.scene.flat : DrawList, Quad;
import engine.scene.font : Font;
import engine.scene.frame : AssetId;
import engine.ui.defs;
import engine.ui.ui : pixelsInWorld, Ui, WidgetId;
import engine.uimodel.views;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.math : abs, ceil, round, sqrt;

/// Something of the interface that takes a click.
struct Spot
{
    enum Kind : ubyte { none, button, frame, option, entry, carried, macro_, talent }

    Kind kind;
    size_t slot;            /// of a button, or the number of an option of the menu, an entry in the book or something in the window for macros
    FrameOf frame;
}

final class Hud
{
    private Ui ui;
    private TooltipBox tooltip;
    float[2] pointerPosition;
    private const(TextStyleDef)[] styles;
    private const(Font)[] fonts;
    const ColourId[string] colourNames;
    Bindings bindings;                      /// the player's keys
    Menu menu;
    SpellBook book;
    MacroWindow macros;
    TalentWindow talents;
    Carried carried;                        /// the ability on the pointer
    private uint namedKeys = uint.max;      /// the change of the keys that the buttons show
    private const TextStyleId[string] styleNames;
    private Vec2 window;
    private float barWidth;

    private enum float focusScale = 0.75f;  // TargetFrame.lua:17
    private UnitFrame player;
    private CastBar ownCast;
    private OtherFrame target, focus;
    private Button[12] buttons;
    private WidgetId combo;
    private WidgetId[2] hit;                /// plain and critical
    private Aura[] playerAuras;
    private ErrorLines errors;
    private Number[] numbers;
    private Plate[] plates;                 /// each above the one before it
    private PlateState[uint] plateStates;   /// by unit
    private const(PlateView)[] plateViews;
    private bool hasTarget;
    private float hitAge = 10;

    /// The rows must have the screens that are created here.
    this(const WidgetDef[] widgets, const TextStyleDef[] styles, const ColourDef[] colours, Bindings bindings, const ColourId[string] colourNames,
        const TextStyleId[string] styleNames)
    {
        this.styles = styles;
        this.colourNames = colourNames;
        this.styleNames = styleNames;
        this.bindings = bindings;
        ui = new Ui(widgets, styles, colours);
        tooltip = new TooltipBox(new Ui(widgets, styles, colours), colour("white"), colour("tooltipYellow"));
        player = UnitFrame(ui, ui.create("player"));
        target = OtherFrame(ui, ui.create("target"));
        const place = ui.create("focus");
        ui[place].scale = focusScale;
        focus = OtherFrame(ui, ui.create("target", place));
        ui[focus.root].offset = Vec2.init;
        hit = [ui.part(player.root, "hit"), ui.part(player.root, "hitCritical")];
        ownCast = CastBar(ui, ui.create("castBar"));
        combo = ui.create("combo", target.root);
        const bar = ui.create("actionBar");
        barWidth = ui[bar].size.x;
        foreach (i, ref button; buttons)
            button.create(ui, bar, i);
        errors = ErrorLines(ui);
        book = new SpellBook(ui);
        macros = new MacroWindow(ui, new Macros);
        talents = new TalentWindow(ui);
        menu = new Menu(ui, bindings, book, macros, talents);
        carried = Carried(ui);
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
        tooltip.ui.resize(width, height, fonts, maxScale);
    }

    /// The button gives way for a moment.
    void press(size_t slot)
    {
        buttons[slot].pressed = 0.1f;       // ours: in WoW for as long as the key is held
    }

    void error(string line)
    {
        errors.add(line);
    }

    /// The next match reuses the loaded interface and its layout.
    void clearFeedback()
    {
        errors.clear();
        numbers = null;
        foreach (part; hit)
            ui[part].text = null;
        ownCast.state = target.cast_.state = focus.cast_.state = CastBar.State.idle;
        plateStates = null;
        plateViews = null;
        foreach (ref button; buttons)
        {
            button.pressed = 0;
            button.glow(false, 0);
        }
    }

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

    void castEnded(FrameOf whose, CastEnd how)
    {
        if (whose == FrameOf.target)
            foreach (ref plate; plateViews)
                if (plate.isTarget && how == CastEnd.launched && plate.unit in plateStates)
                    plateStates[plate.unit].castDone();
        auto bar = whose == FrameOf.player ? &ownCast : whose == FrameOf.target ? &target.cast_ : &focus.cast_;
        bar.end(ui, how, how == CastEnd.launched ? colour("castDone") : colour("castStopped"));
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
        target.cast_.state = CastBar.State.idle;
    }

    void focusChanged()
    {
        focus.cast_.state = CastBar.State.idle;
    }

    bool menuTakes(const InputEvent event, Chord chord)
    {
        return macros.takes(ui, event) || menu.takes(ui, event, chord);
    }

    void openMenu()
    {
        menu.open(ui);
    }

    /// WoW begins a drag after a hundredth in its own coordinates, in which the screen is 0.6 high.
    bool isDrag(float[2] from, float[2] to) const
    {
        const x = to[0] - from[0], y = to[1] - from[1];
        return sqrt(x * x + y * y) >= window.y * 0.01f / 0.6f;
    }

    /// Says whether one was open. As in WoW all go at once.
    bool closeWindows()
    {
        const open = book.isOpen || macros.isOpen || talents.isOpen;
        talents.open(ui, false);
        book.open(ui, false);
        macros.open(ui, false);
        return open;
    }

    void toggleBook()
    {
        book.open(ui, !book.isOpen);
    }

    void toggleTalents()
    {
        talents.open(ui, !talents.isOpen);
    }

    void clickMacros(size_t number, float[2] at)
    {
        macros.click(ui, number, at);
    }

    void beginMacros(ClassId class_)
    {
        macros.begin(ui, class_);
    }

    void choose(size_t option)
    {
        menu.choose(ui, option);
    }

    /// What takes a click at this place in the window, as of the last picture.
    Spot spotAt(float x, float y) const
    {
        const root = ui.clickableAt([x, y]);
        if (!root)
            return Spot.init;
        foreach (i, ref button; buttons)
            if (button.root == root)
                return Spot(Spot.Kind.button, i);
        size_t option;
        if (menu.find(root, option))
            return Spot(Spot.Kind.option, option);
        if (book.find(root, option))
            return Spot(Spot.Kind.entry, option);
        if (talents.find(root, option))
            return Spot(Spot.Kind.talent, option);
        if (macros.find(ui, root, [x, y], option))
            return Spot(Spot.Kind.macro_, option);
        const frame = root == player.root ? FrameOf.player : root == target.root ? FrameOf.target : FrameOf.focus;
        return Spot(Spot.Kind.frame, 0, frame);
    }

    void show(const ScreenView view, float seconds)
    {
        player.show(ui, view.player, colour("hostile"), colour("friendly"));
        target.show(ui, view.target, seconds, colour("hostile"), colour("friendly"), colour("casting"));
        focus.show(ui, view.focus, seconds, colour("hostile"), colour("friendly"), colour("casting"));
        ownCast.show(ui, view.player.cast_, seconds, colour("casting"));

        ui[combo].shown = view.comboPoints > 0;
        foreach (i; 1 .. 6)
            ui[ui.part(combo, text("light", i))].shown = i <= view.comboPoints;
        followPlates(view, seconds);
        foreach (i, ref button; buttons)
            button.show(ui, view.slots[i], seconds, [colour("white"), colour("buttonLacksPower"), colour("buttonUnusable"),
                colour("buttonTooFar"), colour("grey"), colour("error")]);
        if (namedKeys != bindings.changes)
            foreach (i, ref button; buttons)
                button.name(ui, bindings.slotLabel(i));
        namedKeys = bindings.changes;
        book.show(ui, view.book, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        macros.show(ui, view.macros, view.book, pointerPosition, seconds, [colour("grey"), colour("white"), colour("title")]);
        talents.show(ui, view.talents, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        carried.show(ui, view.book, pointerPosition);
        menu.show(ui, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        showPlayerAuras(ui, playerAuras, view.player.auras);
        errors.show(ui, seconds);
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
    DrawList draw(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf, Models models = null)
    {
        placePlates(projection, nameOf);
        Quad[] quads;
        foreach (ref one; numbers)
        {
            one.find(projection, window, font("damage"), numbers);
            one.draw(window, font("damage"), quads);
        }
        auto list = drawButtons(ui, buttons, quads, colour("casting"), colour("white"));
        if (models && !carried.what)
            tooltip.showTooltip(list, ui, window, pointerPosition, models, book.under(ui, pointerPosition), talents.under(ui, pointerPosition), buttons, playerAuras, target.auras, focus.auras);
        return list;
    }

    private ref const(Font) font(string style) const
    {
        return fonts[styleNames[style].value - 1];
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
