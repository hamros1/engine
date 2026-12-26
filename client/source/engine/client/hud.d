/// What lies over the world during a fight: frames, bars, buttons, errors and numbers. It knows only what it is told. The numbers and times are
/// those of WoW's interface files and WorldText.cpp, unless they say otherwise.
module engine.client.hud;

import engine.client.auras : showPlayerAuras;
import engine.client.bossbar : BossBar;
import engine.client.buttonbars : ButtonBars;
import engine.client.buttons : drawButtons;
import engine.client.castbar : CastBar;
import engine.client.chat.rows : ChatRows;
import engine.client.chat.writing : Sent;
import engine.client.errorlines : ErrorLines;
import engine.client.figures : figure;
import engine.client.flyingnumbers : FlyingNumbers;
import engine.client.frames : Frames;
import engine.client.goods.tip : ThingTip;
import engine.client.held : HeldStrip;
import engine.client.hudbuilding : drawBuilding, drawQuestion;
import engine.client.input.bindings : Bindings, Chord, Doing;
import engine.client.macros : Macros;
import engine.client.macrowindow : MacroWindow;
import engine.client.menu : Menu;
import engine.client.models : Models;
import engine.client.nametags : drawNames, nameTop;
import engine.client.titles : drawEntrances;
import engine.client.winnerwall : drawWall;
import engine.client.places : Places;
import engine.client.plates : Plates;
import engine.client.pointers : drawWay;
import engine.client.banner : Banner;
import engine.client.recapwindow : RecapWindow;
import engine.client.returnline : drawReturn;
import engine.client.rings : Rings;
import engine.client.tooltipbox : TooltipBox;
import engine.client.score : Score;
import engine.client.sides : Sides;
import engine.client.spellbook : Carried, SpellBook;
public import engine.client.spot : Spot;
import engine.client.talentwindow : TalentWindow;
import engine.client.talkwindow : TalkWindow;
import engine.client.windowink : drawWindow;
import engine.client.windowrow : Stand, WindowRow;
import engine.client.windows : BodyView, Windows;
import engine.core.input : InputEvent;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.protocol.worlds : VisitWorld;
import engine.scene.effects : Triangles;
import engine.scene.flat : DrawList, FlatVertex, Quad;
import engine.scene.font : Font;
import engine.scene.frame : AssetId;
import engine.game.talks : OptionDoes;
import engine.ui.defs;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views;
import std.algorithm : max, min;
import std.conv : text;
import std.math : abs, sqrt;

final class Hud
{
    private Ui ui;
    private TooltipBox tooltip;
    private ThingTip thingTip;
    private uint tried, triedColour;        /// the look of what the pointer is on, and its colours if it has some
    private float passed = 0;               /// seconds since the last picture
    Ui building;                            /// lies over all of this while somebody builds, instead of it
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
    private HeldStrip held;
    Carried carried;                        /// the ability on the pointer
    private Vec2 window;
    private float bottomWidth;              /// of the bar with the frames on both sides

    package Frames frames;
    Windows windows;
    private WindowRow row;
    private Sides sides;
    private ButtonBars bars;
    private WidgetId combo;
    private ErrorLines errors;
    private FlyingNumbers numbers;
    private FlatVertex[] flying;            /// used again in every picture, as the next
    private Quad[] pieces;
    float unquiet = 1;                      /// the player's setting for shaking
    private Plates plates;
    private Rings rings;
    private BossBar boss;
    private const(NameView)[] names;
    float clock = 0;                        /// seconds, for what never stands still
    private ReturnView back;
    private const(EntranceView)[] entrances;
    private float startsIn = 0;
    private TooltipView person;
    private WallView wall;
    private PointView point;

    /// The rows must have the screens that are created here.
    this(const WidgetDef[] widgets, const TextStyleDef[] styles, const ColourDef[] colours, Bindings bindings, const ColourId[string] colourNames, const ChatRows words)
    {
        this.styles = styles;
        this.colourNames = colourNames;
        this.bindings = bindings;
        ui = new Ui(widgets, styles, colours);
        tooltip = new TooltipBox(new Ui(widgets, styles, colours), colour("white"), colour("tooltipYellow"));
        thingTip = new ThingTip(new Ui(widgets, styles, colours));
        building = new Ui(widgets, styles, colours);
        frames = Frames(ui);
        numbers = FlyingNumbers(ui, frames.player.root);
        talents = new TalentWindow(ui);
        windows = Windows(ui, words, colour("levelEven"), talents);
        sides = Sides(ui, ui.create("sides"));
        boss = BossBar(ui, ui.create("bossBar"));
        score = Score(ui);
        combo = ui.create("combo", frames.target.root);
        bars = ButtonBars(ui);
        bottomWidth = 2 * abs(ui[frames.player.root].offset.x) + ui[frames.player.root].size.x;
        errors = ErrorLines(ui);
        held = HeldStrip(ui);
        book = new SpellBook(ui);
        macros = new MacroWindow(ui, new Macros);
        recap = new RecapWindow(ui);
        places = new Places(ui, ["player", "target", "focus", "castBar", "actionBar", "secondBar", "friends", "enemies", "manyEnemies", "sides", "chat", "smallButtons"],
            [frames.player.root, frames.target.root, frames.focusPlace, frames.ownCast.root, bars.first, bars.second, frames.friends.root, frames.enemies.root, frames.manyEnemies.root, sides.root, windows.chat.root, windows.small.root]);
        menu = new Menu(ui, bindings, book, macros, &toggleTalents, windows.people, windows.shows, places);
        menu.character = &toggleCharacter;
        menu.bags = &toggleBags;
        menu.enterWorld = { windows.chat.send(Sent(VisitWorld())); };       // as /home does
        windows.small.serve(menu);
        carried = Carried(ui);
    }

    /// Where a button in the window with friends, under somebody's words or in the corner lies.
    float[2] middleOf(string label)
    {
        const at = windows.talk.middleOf(ui, label);
        return at[0] >= 0 ? at : windows.people.isOpen && windows.people.middleOf(ui, label)[0] >= 0 ? windows.people.middleOf(ui, label) : windows.small.middleOf(ui, label);
    }

    Vec4 colour(string name) const
    {
        return ui.colour(colourNames[name]);
    }

    /// The pixels of a unit in such a window, as the player wants it. The bar at the bottom always fits.
    float unitIn(float width, float height) { return menu.size.unitIn(width / bottomWidth, height, styles); }

    void resize(float width, float height, const Font[] fonts, float unit = 0)
    {
        window = Vec2(width, height);
        places.settle(ui);
        ui.resize(width, height, fonts, unit);
        tooltip.ui.resize(width, height, fonts, unit);
        thingTip.ui.resize(width, height, fonts, unit);
        building.resize(width, height, fonts, unit);
        ui.draw();      // so that the first picture knows where things lie
    }

    void press(size_t slot) { bars.press(slot); }           /// the button gives way for a moment

    /// The window that belongs to what the player has answered, if there is one.
    void open(OptionDoes answer) { windows.open(ui, answer); }

    /// The player has gone away from whoever they answered.
    void farewell() { windows.farewell(ui); }

    ref inout(TalkWindow) talk() inout { return windows.talk; }

    void error(string line)
    {
        errors.add(line);
    }

    string errorShown() const { return errors.shown; }

    /// The next match reuses the loaded interface and its layout.
    void clearFeedback()
    {
        errors.clear();
        recap.close(ui);
        numbers.clear(ui);
        frames.clear();
        boss.forget();
        plates.clear();
        windows.bubbles.clear();
        rings.clear();
        bars.clear();
    }

    /// Something that flies up over a place in the world. Percent is the share of all health that it takes, 0 for a word.
    void number(Vec3 at, string what, string colourName, float percent, bool critical)
    {
        numbers.add(at, what, colour(colourName), percent, critical);
    }

    /// What the player took, over their frame.
    void struck(string what, bool critical, bool healing = false)
    {
        numbers.struck(ui, what, critical, colour(healing ? "healing" : "white"));
    }

    void castEnded(FrameOf whose, CastEnd how)
    {
        frames.castEnded(ui, whose, how, colour(how == CastEnd.launched ? "castDone" : "castStopped"));
    }

    /// Over which places numbers fly now, the oldest first.
    Vec3[] numberPlaces() const { return numbers.places; }

    string[] numberTexts() const => numbers.texts;

    /// The units have new numbers, 0 for whoever left.
    void renumber(scope uint delegate(uint unit) now)
    {
        plates.renumber(now);
        windows.bubbles.renumber(now);
        frames.renumbered();
        boss.forget();
    }

    /// On the plate, and on the small frame.
    void unitCastEnded(uint unit, CastEnd how)
    {
        if (how == CastEnd.launched)
            plates.castDone(unit);
        frames.unitCastEnded(ui, unit, how, colour(how == CastEnd.launched ? "castDone" : "castStopped"));
        boss.castEnded(ui, unit, how, colour(how == CastEnd.launched ? "castDone" : "castStopped"));
    }

    /// Health that came back, over somebody's head in WoW's green.
    void healed(Vec3 at, int amount, float percent, bool critical)
    {
        number(at, "+" ~ figure(amount), "healing", percent, critical);
    }

    /// Another target: what the old one did is forgotten.
    void targetChanged()
    {
        frames.target.cast_.state = CastBar.State.idle;
    }

    void focusChanged()
    {
        frames.focus.cast_.state = CastBar.State.idle;
    }

    bool menuTakes(const InputEvent event, Chord chord)
    {
        return places.takes(ui, event, window) || macros.takes(ui, event) || windows.takes(event) || menu.takes(ui, event, chord) 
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
        const open = book.isOpen || macros.isOpen || recap.isOpen || windows.isOpen(ui);
        windows.close(ui);
        recap.close(ui);
        book.open(ui, false);
        macros.open(ui, false);
        return open;
    }

    void togglePeople()
    {
        windows.people.open(ui, !windows.people.isOpen);
    }

    void toggleBags()
    {
        windows.goods.toggleBags(ui);
    }

    BodyView portrait() const { return windows.portrait(ui, tried, triedColour); }

    void toggleCharacter()
    {
        windows.goods.toggleCharacter(ui);
    }

    void pressWindow(Spot spot, bool right = false)
    {
        windows.press(ui, spot, right);
    }

    void toggleBook()
    {
        book.open(ui, !book.isOpen);
    }

    void showRecap(const RecapView view)
    {
        recap.open(ui, view);
    }

    void closeRecap() { recap.close(ui); }

    Vec4 sheet() const { return ui.placeOf(recap.root); }       /// for the tests: where the sheet of the last seconds lies
    Vec4 asks() const { return ui.placeOf(windows.question.root); }     /// likewise what somebody asks

    /// The parts as the player left them.
    void loadPlaces(string lines)
    {
        places.load(ui, lines);
    }

    void toggleTalents()
    {
        windows.toggle(ui);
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
        if (const spot = bars.find(root))
            return spot;
        size_t option;
        if (menu.find(root, option))
            return Spot(Spot.Kind.option, option);
        if (const spot = windows.find(root))
            return spot;
        if (book.find(root, option))
            return Spot(Spot.Kind.entry, option);
        if (macros.find(ui, root, [x, y], option))
            return Spot(Spot.Kind.macro_, option);
        const spot = frames.find(root);
        return spot ? spot : Spot(Spot.Kind.unknown);
    }

    void show(const ScreenView view, float seconds)
    {
        passed = seconds;
        const Vec4[3] controlColours = [colour("levelEven"), colour("levelHigh"), colour("error")];
        frames.show(ui, view, seconds, &colour, controlColours);
        windows.show(ui, view, seconds, pointerPosition, [colour("white"), colour("title"), colour("grey")], colour("wrong"), colour("gold"), banner.isShown || banner.held);
        if (const refused = windows.spirits.complaint(view.spirits))
            errors.add(refused);
        banner.show(seconds);
        recap.rate(ui, view.rated);
        score.show(ui, view.rounds, view.duel, seconds);
        names = view.names;
        clock += seconds;
        windows.bubbles.great = view.boss.there ? view.boss.unit : 0;
        back = view.back;
        entrances = view.entrances.dup;
        startsIn = view.startsIn;
        person = view.person;
        wall = WallView(view.wall.at, view.wall.facing, view.wall.title, view.wall.lines.dup);
        banner.aside = view.introduces;
        point = view.rounds.point;

        ui[combo].shown = view.comboPoints > 0;
        foreach (i; 1 .. 6)
            ui[ui.part(combo, text("light", i))].shown = i <= view.comboPoints;
        plates.follow(view, seconds);
        rings.show(view.rings, view.hunted, seconds);
        boss.show(ui, view.boss, seconds, colour("hostile"), colour(view.boss.cast_.shielded ? "castShielded" : "casting"));
        sides.show(view.player.sides, seconds);
        bars.show(ui, view.slots, seconds, menu.secondBar, cast(bool) carried.what, bindings, [colour("white"), colour("buttonLacksPower"), colour("buttonUnusable"),
            colour("buttonTooFar"), colour("grey"), colour("error")]);
        book.show(ui, view.book, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        macros.show(ui, view.macros, view.book, pointerPosition, seconds, [colour("grey"), colour("white"), colour("title")]);
        windows.question.makeRoom(ui, window.x / ui.unit, talents.begins(ui, window.x / ui.unit));
        carried.show(ui, view.book, pointerPosition);
        menu.show(ui, pointerPosition, [colour("white"), colour("title"), colour("grey")]);
        showPlayerAuras(ui, frames.playerAuras, view.player.auras, windows.underGoals);
        windows.showSmall(ui, view, menu, [ui.placeOf(frames.target.root), ui.placeOf(ui.part(frames.target.root, "beside")), ui.placeOf(ui.part(frames.target.root, "above")),
            menu.secondBar ? ui.placeOf(bars.second) : Vec4(0, 0, 0, 0)], window.y / 2, seconds, pointerPosition);
        places.show(ui, window);
        errors.show(ui, windows.question, windows.advance.root, seconds);
        held.show(ui, view.held, seconds);
        numbers.show(ui, seconds);
        if (window.x > 0 && row.arrange(windows.stands(ui, window.x / ui.unit) ~ [
                Stand(Stand.Side.left, book.isOpen, ui[book.root].size.x, { book.open(ui, false); }, (x) { ui[book.root].offset.x = x; }),
                Stand(Stand.Side.left, recap.isOpen, ui[recap.root].size.x, { recap.close(ui); }, (x) { ui[recap.root].offset.x = x; }),
                Stand(Stand.Side.right, macros.isOpen, ui[macros.root].size.x, { macros.open(ui, false); }, (x) { ui[macros.root].offset.x = -x; }),
            ], window.x / ui.unit))
            menu.makeWay(ui);
        windows.makeWay(ui, row.free, window.x / ui.unit);
        recap.clear(ui, window.y / ui.unit, frames.manyFriends.ends(ui));
    }

    /// The board near the player. It stands in the world, and is not a part of the interface before it.
    void hang(ref Triangles to, Vec3 from) const { drawWall(to, wall, from); }

    DrawList drawQuestion(DrawList below) { return .drawQuestion(ui, windows, below); }     /// where nothing else of the interface is drawn

    /// While somebody builds: who stands there, what they say and ask, and what went wrong. The tool lies over all of it.
    DrawList drawBuilding(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf, const DrawList tool)
    {
        return .drawBuilding(ui, windows, errors.root, names, projection, window, row.free, nameOf, tool);
    }

    /// The numbers lie under the plates, and those under everything else. Projection is the one that the world was drawn with, and nameOf gives the
    /// point over a unit's head where its name belongs.
    DrawList draw(const Mat4 projection, scope Vec3 delegate(uint unit) nameOf, Models models = null)
    {
        ui.showOnly(null);
        plates.place(ui, projection, window, nameOf, [colour("white"), colour("justHurt"), colour("casting"), colour("castDone"), colour("castShielded")]);
        windows.place(ui, projection, window, row.free, nameOf);
        const over = ui.draw;
        flying.length = 0;
        flying.assumeSafeAppend;
        pieces.length = 0;
        pieces.assumeSafeAppend;
        drawNames(flying, pieces, names, projection, window, nameOf);
        drawEntrances(flying, pieces, entrances, startsIn, window);
        sides.draw(ui, flying, unquiet);
        plates.drawPointers(flying, projection, window, nameOf);
        drawWay(flying, point, projection, window);
        rings.draw(flying, projection, window, nameOf, boss.foot(ui), unquiet);
        numbers.draw(flying, projection, window, boss.foot(ui), unquiet);
        plates.draw(ui, flying, unquiet);
        windows.bubbles.draw(ui, flying);
        windows.flame.draw(flying, projection, window, nameOf, unit => min(windows.bubbles.topOver(ui, unit), nameTop(names, unit, projection, window, nameOf)));
        const lowTriangles = flying.length, signs = pieces.length;
        pieces ~= over.quads[0 .. over.lowQuads];
        frames.draw(ui, flying, unquiet);
        boss.draw(ui, flying, unquiet);
        score.draw(ui, flying, colour("friendly"), colour("hostile"), unquiet);
        windows.draw(ui, flying, unquiet);
        held.draw(ui, flying);
        banner.draw(flying, window, held.sweptPlace(ui), unquiet);
        drawReturn(flying, back, window);
        drawButtons(ui, bars.buttons, flying, pieces, colour("gold"), colour("hostile"), unquiet);
        pieces ~= over.quads[over.lowQuads .. over.topQuads];
        const topQuads = pieces.length, topTriangles = flying.length;
        const ground = colour("panel");
        windows.drawTop(ui, flying, ground, unquiet);
        recap.draw(ui, flying);
        static foreach (i, name; ["book", "macros"])
            if (mixin(name).isOpen)
                drawWindow(ui, flying, mixin(name).root, ground, 1601 + 100 * i);
        pieces ~= over.quads[over.topQuads .. over.menuQuads];
        const menuQuads = pieces.length, menuTriangles = flying.length;
        menu.draw(ui, flying, ground);
        pieces ~= over.quads[over.menuQuads .. over.askQuads];
        const askQuads = pieces.length, askTriangles = flying.length;
        windows.question.draw(ui, flying);
        pieces ~= over.quads[over.askQuads .. $];
        auto list = DrawList(pieces, flying, signs + over.lowQuads, lowTriangles, topQuads, topTriangles, menuQuads, menuTriangles, askQuads, askTriangles);
        Vec4 place;
        const thing = windows.goods.under(ui, pointerPosition, place);
        tried = thing && thing.wears ? thing.look : 0;
        triedColour = tried ? thing.colouring : 0;
        if (thing)
            thingTip.show(list, *thing, window, place, passed);
        else
            thingTip.forget();
        tooltip.corner = windows.small.place(ui);
        const small = windows.small.tip;
        if (models && !carried.what)
            tooltip.showTooltip(list, ui, window, pointerPosition, models, small.title.length ? small : book.signUnder(ui, pointerPosition), book.under(ui, pointerPosition),
                max(talents.under(ui, pointerPosition), windows.natures.under(ui, pointerPosition), windows.goods.socketUnder(ui, pointerPosition)), frames.vowUnder(ui, pointerPosition), bars.buttons, frames.playerAuras, frames.target.auras, frames.focus.auras);
        if (person.title.length)
            tooltip.showPerson(list, person, window);
        return list;
    }
}
