/// What lies over the world during a fight: frames, bars, buttons, errors and numbers. It knows only what it is told. The numbers and times are
/// those of WoW's interface files and WorldText.cpp, unless they say otherwise.
module engine.client.hud;

import engine.client.auras : showPlayerAuras;
import engine.client.bossbar : BossBar;
import engine.client.buttons;
import engine.client.castbar : CastBar;
import engine.client.chat.rows : ChatRows;
import engine.client.controlmarks : BigEffect, ControlMarks;
import engine.client.errorlines : ErrorLines;
import engine.client.figures : figure;
import engine.client.input.bindings : Bindings, Chord, Doing;
import engine.client.macros : Macros;
import engine.client.macrowindow : MacroWindow;
import engine.client.members : Members;
import engine.client.menu : Menu;
import engine.client.models : Models;
import engine.client.nametags : drawNames;
import engine.client.otherframe : OtherFrame;
import engine.client.places : Places;
import engine.client.plates : Plates;
import engine.client.banner : Banner;
import engine.client.recapwindow : RecapWindow;
import engine.client.rings : Rings;
import engine.client.tooltipbox : TooltipBox;
import engine.client.score : Score;
import engine.client.sides : Sides;
import engine.client.spellbook : Carried, SpellBook;
import engine.client.talentwindow : TalentWindow;
import engine.client.talkwindow : TalkWindow;
import engine.client.unitframe : UnitFrame;
import engine.client.windows : Windows;
import engine.client.worldtext : forceOf, Number;
import engine.core.input : InputEvent;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.scene.flat : DrawList, FlatVertex, Quad;
import engine.scene.font : Font;
import engine.scene.frame : AssetId;
import engine.ui.defs;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.math : abs, ceil, round, sqrt;

/// Something of the interface that takes a click.
struct Spot
{
    enum Kind : ubyte { none, button, frame, member, option, entry, carried, macro_, talent, seek, talk, people, question, paper, unknown }     /// the last keeps the click from the world and does nothing

    Kind kind;
    size_t slot;            /// of a button, also one in the window with friends, the unit of a member's frame, or the number of an option of the menu, an entry in the book or something in the window for macros
    FrameOf frame;

    bool opCast(T : bool)() const
    {
        return kind != Kind.none;
    }
}

final class Hud
{
    private Ui ui;
    private TooltipBox tooltip;
    float[2] pointerPosition;
    private const(TextStyleDef)[] styles;
    const ColourId[string] colourNames;
    Bindings bindings;                      /// the player's keys
    Menu menu;
    SpellBook book;
    MacroWindow macros;
    TalentWindow talents;
    Places places;
    RecapWindow recap;
    Banner banner;
    private Score score;
    Carried carried;                        /// the ability on the pointer
    private uint namedKeys = uint.max;      /// the change of the keys that the buttons show
    private Vec2 window;
    private float bottomWidth;              /// of the bar with the frames on both sides

    private enum float focusScale = 0.75f;  // TargetFrame.lua:17
    private UnitFrame player;
    private CastBar ownCast;
    Windows windows;
    private Sides sides;
    private OtherFrame target, focus;
    package Members friends, enemies;
    private Button[barPlaces] buttons;
    private WidgetId secondRoot;
    private WidgetId combo;
    private WidgetId[2] hit;                /// plain and critical
    private Aura[] playerAuras;
    private ErrorLines errors;
    private Number[] numbers;
    private FlatVertex[] flying;            /// used again in every picture, as the next
    private Quad[] pieces;
    private uint numbered;                  /// how many there have been
    float unquiet = 1;                      /// the player's setting for shaking
    private Plates plates;
    private Rings rings;
    private BossBar boss;
    private ControlMarks ownControls;
    private BigEffect ownEffect;
    private float hitAge = 10;
    private const(NameView)[] names;

    /// The rows must have the screens that are created here.
    this(const WidgetDef[] widgets, const TextStyleDef[] styles, const ColourDef[] colours, Bindings bindings, const ColourId[string] colourNames, const ChatRows words)
    {
        this.styles = styles;
        this.colourNames = colourNames;
        this.bindings = bindings;
        ui = new Ui(widgets, styles, colours);
        tooltip = new TooltipBox(new Ui(widgets, styles, colours), colour("white"), colour("tooltipYellow"));
        player = UnitFrame(ui, ui.create("player"));
        target = OtherFrame(ui, ui.create("target"));
        const place = ui.create("focus");
        ui[place].scale = focusScale;
        focus = OtherFrame(ui, ui.create("target", place));
        ui[focus.root].offset = Vec2.init;
        friends = Members(ui, "friends", 320);
        enemies = Members(ui, "enemies", 500);
        hit = [ui.part(player.root, "hit"), ui.part(player.root, "hitCritical")];
        ownCast = CastBar(ui, ui.create("castBar"), false);
        windows = Windows(ui, words, colour("levelEven"));
        sides = Sides(ui, ui.create("sides"));
        boss = BossBar(ui, ui.create("bossBar"));
        score = Score(ui);
        ownEffect = BigEffect(ui, ui.part(player.root, "effect"));
        ownControls = ControlMarks(ui.part(player.root, "controls"), 24);
        combo = ui.create("combo", target.root);
        const bar = ui.create("actionBar");
        secondRoot = ui.create("secondBar");
        bottomWidth = 2 * abs(ui[player.root].offset.x) + ui[player.root].size.x;
        foreach (i, ref button; buttons)
            button.create(ui, i < firstBar ? bar : secondRoot, i);
        errors = ErrorLines(ui);
        book = new SpellBook(ui);
        macros = new MacroWindow(ui, new Macros);
        talents = new TalentWindow(ui);
        recap = new RecapWindow(ui);
        places = new Places(ui, ["player", "target", "focus", "castBar", "actionBar", "secondBar", "friends", "enemies", "sides", "chat"],
            [player.root, target.root, place, ownCast.root, bar, secondRoot, friends.root, enemies.root, sides.root, windows.chat.root]);
        menu = new Menu(ui, bindings, book, macros, talents, windows.people, places);
        carried = Carried(ui);
    }

    /// Where a button in the window with friends or under somebody's words lies.
    float[2] middleOf(string label)
    {
        const at = windows.talk.middleOf(ui, label);
        return at[0] >= 0 ? at : windows.people.middleOf(ui, label);
    }

    Vec4 colour(string name) const
    {
        return ui.colour(colourNames[name]);
    }

    float fitBar(float width) const { return width / bottomWidth; }

    void resize(float width, float height, const Font[] fonts, float maxScale = float.infinity)
    {
        window = Vec2(width, height);
        ui.resize(width, height, fonts, maxScale);
        tooltip.ui.resize(width, height, fonts, maxScale);
    }

    /// The button gives way for a moment.
    void press(size_t slot)
    {
        buttons[slot].pressed = 0.1f;       // ours: in WoW for as long as the key is held
    }

    ref inout(TalkWindow) talk() inout
    {
        return windows.talk;
    }

    void error(string line)
    {
        errors.add(line);
    }

    /// The next match reuses the loaded interface and its layout.
    void clearFeedback()
    {
        errors.clear();
        recap.close(ui);
        numbers = null;
        foreach (part; hit)
            ui[part].text = null;
        ownCast.state = target.cast_.state = focus.cast_.state = CastBar.State.idle;
        forgetHealth();
        plates.clear();
        windows.bubbles.clear();
        rings.clear();
        friends.clear();
        enemies.clear();
        foreach (ref button; buttons)
            button.clear();
    }

    /// Something that flies up over a place in the world. Percent is the share of all health that it takes, 0 for a word.
    void number(Vec3 at, string what, string colourName, float percent, bool critical)
    {
        numbers ~= Number(at, what, colour(colourName), forceOf(percent), critical, ++numbered);
    }

    /// What the player took, over their frame.
    void struck(string what, bool critical, bool healing = false)
    {
        foreach (i, part; hit)
        {
            ui[part].text = i == critical ? what : "";
            ui[part].colour = colour(healing ? "healing" : "white");
        }
        hitAge = 0;
    }

    void castEnded(FrameOf whose, CastEnd how)
    {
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

    /// The units have new numbers, 0 for whoever left.
    void renumber(scope uint delegate(uint unit) now)
    {
        plates.renumber(now);
        windows.bubbles.renumber(now);
        forgetHealth();
        friends.renumbered();
        enemies.renumbered();
    }

    private void forgetHealth()
    {
        player.forget();
        target.frame.forget();
        focus.frame.forget();
        boss.forget();
    }

    /// On the plate, and on the small frame.
    void unitCastEnded(uint unit, CastEnd how)
    {
        if (how == CastEnd.launched)
            plates.castDone(unit);
        foreach (list; [&friends, &enemies])
            list.castEnded(ui, unit, how, how == CastEnd.launched ? colour("castDone") : colour("castStopped"));
    }

    /// Health that came back, over somebody's head in WoW's green.
    void healed(Vec3 at, int amount, float percent, bool critical)
    {
        number(at, "+" ~ figure(amount), "healing", percent, critical);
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
        return places.takes(ui, event, window) || macros.takes(ui, event) || menu.takes(ui, event, chord) 
            || !places.isOpen && !menu.changesKeys(ui) && windows.chat.takes(event);     // their letters are not for the chat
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
        const open = book.isOpen || macros.isOpen || talents.isOpen || recap.isOpen || windows.isOpen;
        windows.close(ui);
        recap.close(ui);
        talents.open(ui, false);
        book.open(ui, false);
        macros.open(ui, false);
        return open;
    }

    void togglePeople()
    {
        windows.people.open(ui, !windows.people.isOpen);
    }

    void pressWindow(Spot spot)
    {
        windows.press(ui, spot);
    }

    void toggleBook()
    {
        book.open(ui, !book.isOpen);
    }

    void showRecap(const RecapView view)
    {
        recap.open(ui, view);
    }

    /// The parts as the player left them.
    void loadPlaces(string lines)
    {
        places.load(ui, lines);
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
        if (const spot = windows.find(root))
            return spot;
        if (book.find(root, option))
            return Spot(Spot.Kind.entry, option);
        if (talents.find(root, option))
            return Spot(Spot.Kind.talent, option);
        if (macros.find(ui, root, [x, y], option))
            return Spot(Spot.Kind.macro_, option);
        if (const unit = max(friends.unitAt(root), enemies.unitAt(root)))
            return Spot(Spot.Kind.member, unit);
        if (root == player.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.player);
        if (root == target.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.target);
        if (root == focus.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.focus);
        return Spot(Spot.Kind.unknown);
    }

    void show(const ScreenView view, float seconds)
    {
        player.show(ui, view.player, seconds, colour("health"), colour("health"));
        const Vec4[3] controlColours = [colour("levelEven"), colour("levelHigh"), colour("error")];
        Vec4 castColour(const ref UnitView of) { return colour(of.cast_.shielded ? "castShielded" : "casting"); }
        target.show(ui, view.target, seconds, colour("hostile"), colour("friendly"), colour("health"), castColour(view.target), controlColours);
        focus.show(ui, view.focus, seconds, colour("hostile"), colour("friendly"), colour("health"), castColour(view.focus), controlColours);
        friends.show(ui, view.friends, seconds, colour("hostile"), colour("friendly"), colour("health"), &castColour, controlColours);
        enemies.show(ui, view.enemies, seconds, colour("hostile"), colour("friendly"), colour("health"), &castColour, controlColours);
        windows.show(ui, view, seconds, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        banner.show(seconds);
        score.show(ui, view.rounds, view.duel, seconds);
        names = view.names;
        ownCast.show(ui, view.player.cast_, seconds, castColour(view.player));

        ui[combo].shown = view.comboPoints > 0;
        foreach (i; 1 .. 6)
            ui[ui.part(combo, text("light", i))].shown = i <= view.comboPoints;
        plates.follow(view, seconds);
        rings.show(view.rings, view.hunted, seconds);
        boss.show(ui, view.boss, seconds, colour("hostile"));
        ownEffect.show(ui, view.player.important);
        sides.show(view.player.sides, seconds);
        ownControls.show(ui, view.player.controls, controlColours);
        ui[secondRoot].shown = menu.secondBar;
        foreach (i, ref button; buttons)
        {
            // The second row is there for whoever has something in it, or carries something to it. The second bar is there when it is switched on.
            button.shows(ui, i < firstBar ? i < barRow || view.slots[i].there || carried.what : menu.secondBar);
            button.show(ui, view.slots[i], seconds, [colour("white"), colour("buttonLacksPower"), colour("buttonUnusable"),
                colour("buttonTooFar"), colour("grey"), colour("error")]);
        }
        if (namedKeys != bindings.changes)
            foreach (i, ref button; buttons)
                button.name(ui, bindings.slotLabel(i));
        namedKeys = bindings.changes;
        book.show(ui, view.book, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        macros.show(ui, view.macros, view.book, pointerPosition, seconds, [colour("grey"), colour("white"), colour("title")]);
        talents.show(ui, view.talents, view.stats, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        carried.show(ui, view.book, pointerPosition);
        menu.show(ui, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        showPlayerAuras(ui, playerAuras, view.player.auras);
        places.show(ui, window);
        errors.show(ui, seconds);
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

    /// The spell of the vow that the pointer is on, or 0.
    private uint vowUnder() const
    {
        foreach (frame; [&player, &target.frame, &focus.frame])
            if (const spell = frame.vowUnder(ui, pointerPosition))
                return spell;
        const spell = friends.vowUnder(ui, pointerPosition);
        return spell ? spell : enemies.vowUnder(ui, pointerPosition);
    }

    /// The numbers lie under the plates, and those under everything else. Projection is the one that the world was drawn with, and nameOf gives the
    /// point over a unit's head where its name belongs.
    DrawList draw(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf, Models models = null)
    {
        plates.place(ui, projection, window, nameOf, [colour("white"), colour("justHurt"), colour("casting"), colour("castDone"), colour("castShielded")]);
        windows.place(ui, projection, window, nameOf);
        const over = ui.draw;
        flying.length = 0;
        flying.assumeSafeAppend;
        drawNames(flying, names, projection, window, nameOf);
        sides.draw(ui, flying, unquiet);
        plates.drawPointers(flying, projection, window, nameOf);
        rings.draw(flying, projection, window, nameOf, boss.foot(ui), unquiet);
        foreach (ref one; numbers)
            one.find(projection, window, numbers, boss.foot(ui));
        foreach (ref one; numbers)
            one.drawStar(flying, unquiet);
        foreach (ref one; numbers)
            one.draw(flying, unquiet);
        plates.draw(ui, flying, unquiet);
        windows.bubbles.draw(ui, flying);
        const lowTriangles = flying.length;
        pieces.length = 0;
        pieces.assumeSafeAppend;
        pieces ~= over.quads[0 .. over.lowQuads];
        player.draw(ui, flying, unquiet);
        foreach (frame; [&target, &focus])
            frame.draw(ui, flying, unquiet);
        foreach (side; [&friends, &enemies])
            side.draw(ui, flying, unquiet);
        ownCast.draw(ui, flying);
        boss.draw(ui, flying, unquiet);
        score.draw(ui, flying, colour("friendly"), colour("hostile"), unquiet);
        windows.draw(ui, flying, unquiet);
        recap.draw(ui, flying);
        banner.draw(flying, window, unquiet);
        drawButtons(ui, buttons, flying, pieces, colour("gold"), colour("hostile"), unquiet);
        pieces ~= over.quads[over.lowQuads .. $];
        auto list = DrawList(pieces, flying, over.lowQuads, lowTriangles);
        if (models && !carried.what)
            tooltip.showTooltip(list, ui, window, pointerPosition, models, book.under(ui, pointerPosition), talents.under(ui, pointerPosition), vowUnder, buttons, playerAuras, target.auras, focus.auras);
        return list;
    }
}
