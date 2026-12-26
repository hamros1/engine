/// The windows for what one does with others and for what one owns: the button to look for a match, what somebody says, the bags. The HUD treats them as one.
module engine.client.windows;

import engine.client.advance : Advance;
import engine.client.announcer : Announcer;
import engine.client.chat.bubbles : Bubbles;
import engine.client.chat.people : PeopleWindow;
import engine.client.chat.rows : ChatRows;
import engine.client.chat.window : ChatWindow;
import engine.client.chat.writing : Sent;
import engine.client.forge : ForgeWindow;
import engine.client.gains : Gains;
import engine.client.goalflame : GoalFlame;
import engine.client.goalstrip : GoalStrip;
import engine.client.goods : Goods;
import engine.client.hud : Spot;
import engine.client.levelbar : LevelBar;
import engine.client.naturewindow : NatureWindow;
import engine.client.papermap : PaperMap;
import engine.client.questionstrip : QuestionStrip;
import engine.client.seekbutton : SeekButton;
import engine.client.leaves : Leaf, leafCount;
import engine.client.menu : Does, Menu;
import engine.client.reminder : Reminder;
import engine.client.seekwindow : SeekWindow;
import engine.client.spiritwindow : SpiritWindow;
import engine.client.showwindow : ShowWindow;
import engine.client.smallbuttons : SmallButtons;
import engine.client.talentwindow : TalentWindow;
import engine.client.talkwindow : TalkWindow;
import engine.client.windowink : drawEdge, drawWindow;
import engine.client.windowrow : Stand, WindowRow;
import engine.client.view.things : Things;
import engine.core.input : InputEvent;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.talks : OptionDoes;
import engine.game.itemdefs : ItemPlace;
import engine.protocol.party : AnswerQuestion;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView;
import engine.uimodel.views : ScreenView, SeekView;
import std.algorithm : max;

/// The picture of one's own body in a window, which the app draws before the interface.
struct BodyView
{
    Vec4 place = Vec4(0, 0, 0, 0);  /// in pixels. Empty while nobody looks at it
    float turn = 0;                 /// in radians, 0 from the front
    float seconds = 0;              /// that it has stood there
    float near = 0;                 /// 0: all of it, 1: the head
    uint look, colour;              /// what it has on only here, and the colours of that. Or 0
    ItemPlace rising;               /// where it is worn,
    float risen = 1;                /// and how much of it has its colours. The rest is black
}

package struct Windows
{
    private SeekButton seek;
    SmallButtons small;
    private float bagsAt;               /// how high they stand, in units
    SeekWindow seeking;
    TalkWindow talk;
    ChatWindow chat;
    Bubbles bubbles;
    PeopleWindow people;
    ShowWindow shows;
    QuestionStrip question;
    PaperMap paper;
    Goods goods;
    /// What one is: one window, of which one leaf is seen
    TalentWindow talents;
    NatureWindow natures;
    SpiritWindow spirits;
    ForgeWindow forge;
    Reminder reminder;
    private Leaf last;              /// which leaf was seen last in calm
    private bool[leafCount] there;  /// which this world has
    private GoalStrip goals;
    Announcer announcer;
    GoalFlame flame;
    private Gains gains;
    private LevelBar level;
    package Advance advance;
    private uint speaker;           /// whose words are shown
    private OptionDoes answered;    /// which window an answer has opened. Close: none that is still open

    /// Plain is the colour of what the game itself says.
    this(Ui ui, const ChatRows words, Vec4 plain, TalentWindow talents)
    {
        this.talents = talents;
        reminder = new Reminder(ui);
        there[Leaf.talents] = true;
        seek = SeekButton(ui, ui.create("seek"));
        small = SmallButtons(ui);
        seeking = SeekWindow(ui);
        talk = TalkWindow(ui);
        bubbles = Bubbles(ui);
        question = QuestionStrip(ui);
        paper = PaperMap(ui);
        goods = Goods(ui);
        bagsAt = ui[goods.bags.root].offset.y;
        natures = new NatureWindow(ui);
        spirits = new SpiritWindow(ui);
        forge = new ForgeWindow(ui);
        goals = GoalStrip(ui);
        gains = Gains(ui);
        level = LevelBar(ui, goods.character.root);
        advance = Advance(ui);
        auto lines = chat = new ChatWindow(ui, words, plain);
        people = new PeopleWindow(ui, words);
        shows = new ShowWindow(ui);
        people.write = (text) => lines.open(text);
        people.wish = (what) => lines.send(what);
    }

    /// Beside the others: see windowrow.
    Stand[] stands(Ui ui, float screen)
    {
        const wide = ui[talents.root].size.x, inMiddle = (screen - wide) / 2;       // its place is counted from the right edge
        const beside = goods.character.panel;
        // The strip of a mission in the upper right corner stays free
        const until = ui[goals.root].shown ? screen + ui[goals.root].offset.x - ui[goals.root].size.x - WindowRow.gap / 2 : float.infinity;
        const both = ui[goods.character.root].size.x + (beside ? ui[beside].offset.x + ui[beside].size.x : 0);
        return [
            Stand(Stand.Side.left, people.isOpen, ui[people.root].size.x, { people.open(ui, false); }, (x) { ui[people.root].offset.x = x; }),
            Stand(Stand.Side.left, goods.character.isOpen, both, { goods.character.open(ui, false); }, (x) { ui[goods.character.root].offset.x = x; }),
            Stand(Stand.Side.right, goods.bags.isOpen, ui[goods.bags.root].size.x, { goods.bags.open(ui, false); }, (x) { ui[goods.bags.root].offset.x = -x; }),
            Stand(Stand.Side.middle, paper.isOpen, ui[paper.root].size.x, { paper.close(); ui[paper.root].shown = false; }, (x) { ui[paper.root].offset.x = x; }, wish: paper.beside),
            Stand(Stand.Side.middle, shows.isOpen(ui), ui[shows.root].size.x, { shows.open(ui, false); }, (x) { ui[shows.root].offset.x = x; }),
            Stand(Stand.Side.middle, seeking.isOpen, ui[seeking.root].size.x, { seeking.isOpen = false; ui[seeking.root].shown = false; }, (x) { ui[seeking.root].offset.x = x; }),
            Stand(talents.isAside ? Stand.Side.right : Stand.Side.middle, talents.isOpen, wide, { talents.open(ui, false); }, (x) { ui[talents.root].offset.x = talents.isAside ? -x : x - inMiddle; }, until),
            Stand(Stand.Side.middle, natures.isOpen, ui[natures.panel].size.x, { natures.open(ui, false); }, (x) { ui[natures.panel].offset.x = x; }, until),
            Stand(Stand.Side.middle, spirits.isOpen, ui[spirits.panel].size.x, { spirits.open(ui, false); }, (x) { ui[spirits.panel].offset.x = x; }, until),
            Stand(Stand.Side.middle, forge.isOpen, ui[forge.root].size.x, { forge.open(ui, false); }, (x) { ui[forge.root].offset.x = x; }, until),
            Stand(Stand.Side.middle, talk.isOpen, ui[talk.root].size.x, { talk.closed = true; ui[talk.root].shown = false; }, (x) {}),
        ];
    }

    /// The button to look for a match stands in the middle, or beside the window of what one is while that is open: it also says how the search goes.
    /// Free is where no window stands at the sides, in units. Once the windows have their places.
    void makeWay(Ui ui, float[2] free, float screen)
    {
        const leaf = talents.isOpen ? talents.root : natures.isOpen ? natures.panel : spirits.panel;
        if (!showsLeaf || talents.isAside)
            return seek.stand(ui, 0, float.infinity);
        const middle = talents.isOpen ? ui[leaf].offset.x + (screen - ui[leaf].size.x) / 2 : ui[leaf].offset.x, half = ui[leaf].size.x / 2;
        const from = screen / 2 + middle + half + WindowRow.gap / 2;
        seek.stand(ui, (from + free[1]) / 2 - screen / 2, free[1] - from, goals.foot);
    }

    /// Which of them it is, or none.
    Spot find(WidgetId clicked) const
    {
        size_t number;
        if (people.find(clicked, number))
            return Spot(Spot.Kind.people, number);
        if (small.find(clicked, number))
            return Spot(Spot.Kind.small, number);
        if (shows.find(clicked, number))
            return Spot(Spot.Kind.shows, number);
        if (question.find(clicked, number))
            return Spot(Spot.Kind.question, number);
        if (talk.find(clicked, number))
            return Spot(Spot.Kind.talk, number);
        if (paper.find(clicked, number))
            return Spot(Spot.Kind.paper, number);
        if (seeking.find(clicked, number))
            return Spot(Spot.Kind.size, number);
        if (const spot = goods.find(clicked))
            return spot;
        if (reminder.find(clicked, number))
            return Spot(Spot.Kind.reminder, number);
        if (talents.find(clicked, number))
            return Spot(Spot.Kind.talent, number);
        if (natures.find(clicked, number))
            return Spot(Spot.Kind.nature, number);
        if (spirits.find(clicked, number))
            return Spot(Spot.Kind.spirit, number);
        if (forge.find(clicked, number))
            return Spot(Spot.Kind.forge, number);
        if (clicked == gains.root)
            return Spot(Spot.Kind.gains);
        if (clicked == advance.root)
            return Spot(Spot.Kind.gains, 1);        // the strip in the same place that comes after it
        return Spot(clicked == seek.root ? Spot.Kind.seek : Spot.Kind.none);
    }

    /// What others say and ask. It stays while one builds.
    const(WidgetId)[] heard() const { return [chat.root, question.root] ~ bubbles.roots; }

    void press(Ui ui, Spot spot, bool right)
    {
        if (spot.kind == Spot.Kind.bags || spot.kind == Spot.Kind.character)
            goods.press(ui, spot, right);
        else if (spot.kind == Spot.Kind.seek)
            seek.press();
        else if (spot.kind == Spot.Kind.small)
            small.press(ui, spot.slot);
        else if (spot.kind == Spot.Kind.size)
            seeking.press(spot.slot);
        else if (spot.kind == Spot.Kind.talk)
            talk.press(spot.slot);
        else if (spot.kind == Spot.Kind.paper)
            paper.press(spot.slot);
        else if (spot.kind == Spot.Kind.reminder)
        {
            const leaf = reminder.press(spot.slot);
            if (leaf < leafCount)
                turn(ui, there[leaf] ? leaf : Leaf.talents);
        }
        else if (const leaf = leafAt(spot))
            turn(ui, leaf - 1);
        else if (spot.kind == Spot.Kind.nature)
            natures.press(spot.slot);
        else if (spot.kind == Spot.Kind.spirit)
            spirits.press(spot.slot);
        else if (spot.kind == Spot.Kind.forge)
            forge.press(spot.slot);
        else if (spot.kind == Spot.Kind.shows)
            shows.press(spot.slot);
        else if (spot.kind == Spot.Kind.gains)
            spot.slot ? advance.press() : gains.press();
        else if (spot.kind == Spot.Kind.people)
            people.click(ui, spot.slot);
        else if (spot.kind == Spot.Kind.question && spot.slot < 2)
        {
            const number = question.answer();
            if (number == QuestionStrip.leaving)
                question.chosen = spot.slot == 0 ? QuestionStrip.Chosen.leave : QuestionStrip.Chosen.stay;
            else
                chat.send(Sent(AnswerQuestion(number, spot.slot == 0)));
        }
    }

    /// The window that belongs to an answer to whoever speaks. It stays only as long as one stands near them: see farewell.
    void open(Ui ui, OptionDoes answer)
    {
        if (answer == OptionDoes.nature)
            turn(ui, Leaf.nature);
        else if (answer == OptionDoes.forge)
            forge.open(ui, true);
        else
            return;
        answered = answer;
    }

    /// One has gone away from whoever it was. What one has opened otherwise stays.
    void farewell(Ui ui)
    {
        if (answered == OptionDoes.nature)
            turn(ui, size_t.max);
        else if (answered == OptionDoes.forge)
            forge.open(ui, false);
        answered = OptionDoes.close;
    }

    /// Elsewhere was clicked: whatever was being written no longer has the keyboard.
    void leave()
    {
        goods.leave();
        forge.leave();
    }

    /// A line that is being written has the keyboard.
    bool takes(const InputEvent event)
    {
        return goods.takes(event) || forge.takes(event);
    }

    /// Tried: the look of what the pointer is on, with its colours.
    BodyView portrait(const Ui ui, uint tried, uint colour) const
    {
        const body_ = &goods.character;
        return forge.isOpen ? BodyView(forge.portraitPlace(ui), forge.turn, forge.seconds, forge.near, forge.look, forge.colouring, forge.place, forge.colours)
            : body_.isOpen ? BodyView(body_.portraitPlace(ui), body_.turn, body_.open_, 0, tried, colour)
            : spirits.isOpen ? BodyView(spirits.portraitPlace(ui), 0, spirits.open_) : BodyView.init;
    }

    /// Which name at the head of the window of what one is, from 1, or 0.
    private size_t leafAt(Spot spot) const
    {
        const first = spot.kind == Spot.Kind.talent ? TalentWindow.leaf : spot.kind == Spot.Kind.nature ? NatureWindow.leaf : spot.kind == Spot.Kind.spirit ? SpiritWindow.leaf : size_t.max;
        return first != size_t.max && spot.slot >= first && spot.slot - first < leafCount ? spot.slot - first + 1 : 0;
    }

    /// Opens the window of what one is on the leaf used last, or closes it. In a match on the talents: nothing else counts before the next one, and they hide no fight.
    void toggle(Ui ui)
    {
        turn(ui, showsLeaf ? size_t.max : talents.isAside || !there[last] ? Leaf.talents : last);
    }

    private bool showsLeaf() const { return talents.isOpen || natures.isOpen || spirits.isOpen; }

    /// Opens it on this leaf, or closes it.
    void turn(Ui ui, size_t leaf)
    {
        if (leaf < leafCount && !talents.isAside)
            last = cast(Leaf) leaf;
        talents.open(ui, leaf == Leaf.talents);
        natures.open(ui, leaf == Leaf.nature);
        spirits.open(ui, leaf == Leaf.spirits);
    }

    /// Whether a large window in the middle lies over some of it. What is cut in half is better away.
    private bool isUnder(const Ui ui, WidgetId below) const
    {
        const one = ui.placeOf(below);
        bool over(bool open, WidgetId window)
        {
            const place = ui.placeOf(window);
            return open && place.x < one.z && one.x < place.z && place.y < one.w && one.y < place.w;
        }
        return over(forge.isOpen, forge.root) || over(natures.isOpen, natures.panel) || over(spirits.isOpen, spirits.panel)
            || over(talents.isOpen && !talents.isAside, talents.root) || over(paper.isOpen, paper.root) || over(seeking.isOpen, seeking.root);
    }

    /// How far down the strip of a mission reaches in the upper right corner, and the button to look for a match while it stands there.
    float underGoals() const { return max(goals.foot, seek.foot); }

    /// The button is no window that Escape closes.
    bool isOpen(Ui ui) const
    {
        return talk.isOpen || people.isOpen || paper.isOpen || seeking.isOpen || goods.isOpen || showsLeaf || forge.isOpen || shows.isOpen(ui);
    }

    void close(Ui ui)
    {
        people.open(ui, false);
        shows.open(ui, false);
        talk.closed = true;
        paper.close();
        seeking.isOpen = false;
        goods.close(ui);
        forge.open(ui, false);
        turn(ui, size_t.max);
    }

    /// Colours are of a name, of what counts, and of what is less. Covered: something stands across the screen.
    void show(Ui ui, const ref ScreenView view, float seconds, float[2] pointer, const Vec4[3] colours, Vec4 wrong, Vec4 gold, bool covered)
    {
        chat.show(ui, seconds, isUnder(ui, chat.root));
        bubbles.show(ui, seconds);
        people.show(ui, pointer, colours);
        question.show(ui, view.question, seconds, pointer);
        seek.show(ui, view.seek, seeking.wordsFor(view.seek), seconds);
        seeking.show(ui, view.seek, pointer);
        talk.show(ui, view.talk, seconds, pointer);
        paper.show(ui, view.paper, seconds, pointer);
        there[Leaf.nature] = view.nature.there;
        there[Leaf.spirits] = view.spirits.there;
        talents.isAside = view.nature.inMatch;
        talents.show(ui, view.talents, view.stats, there, pointer, colours);
        natures.show(ui, view.nature, there, pointer, colours);
        spirits.show(ui, view.spirits, there, seconds, pointer, colours, wrong);
        foreach (root; [talents.root, natures.panel])           // the heads of all three stand at the same height
            ui[root].offset.y = ui[spirits.panel].offset.y + (ui[spirits.panel].size.y - ui[root].size.y) / 2;
        if (talents.isAside)
            ui[talents.root].offset.y = 0;
        if (there[Leaf.spirits] ? spirits.isOpen : talents.isOpen)
            reminder.looked();
        reminder.show(ui, view, showsLeaf || isUnder(ui, reminder.root));
        forge.show(ui, seconds, pointer, colours, wrong);
        if (answered == OptionDoes.nature && !showsLeaf || answered == OptionDoes.forge && !forge.isOpen)
            answered = OptionDoes.close;
        GoodsView own = view.goods;
        own.sockets = spirits.arranged(view.goods.sockets);
        goods.show(ui, own, pointer, seconds, colours);
        const isTaken = covered || paper.isOpen || shows.isOpen(ui) || view.question.words.length > 0;
        announcer.show(view.goals, seconds, isTaken || advance.isShown || gains.isBusy, flame.place);     // they have the same place
        goals.show(ui, view.goals, seconds, colours, announcer.shown);
        flame.show(view.goals.mark, view.goals.stuck, seconds);
        gains.show(ui, view.gains, seconds, isTaken);
        level.show(ui, view.level);
        advance.show(ui, view.advance, seconds, isTaken || talk.isOpen || gains.isBusy || announcer.isShown);
        shows.show(ui, view.shows, pointer, colours, gold);
        speaker = view.talk.unit;
    }

    /// Once all windows of this picture are known.
    void showSmall(Ui ui, const ref ScreenView view, const Menu menu, scope const Vec4[] taken, float half, float seconds, float[2] pointer)
    {
        small.show(ui, view.player.there, view.fights, view.hasMatch, view.hasTarget, taken ~ ui.placeOf(reminder.root), half, seconds, pointer, (does) {
            switch (does)
            {
            case Does.character: return goods.character.isOpen;
            case Does.bags: return goods.bags.isOpen;
            case Does.spellbook: return menu.bookIsOpen;
            case Does.talents: return showsLeaf;
            case Does.people: return people.isOpen;
            case Does.shows: return shows.isOpen(ui);
            default: return false;
            }
        });
        ui[goods.bags.root].offset.y = max(bagsAt, small.top(ui) + 8);      // or they would lie on their own button
    }

    /// Free is where no window stands, in units. The words hang beside whoever says them. NameOf gives the point over a unit's head.
    void place(Ui ui, const Mat4 projection, Vec2 window, float[2] free, scope Vec3 delegate(uint unit) nameOf)
    {
        bubbles.place(ui, projection, window, nameOf);
        advance.window = window;
        if (!talk.isOpen)
            return;
        enum float person = 0.6f, thing = 1.3f;             // yards from the middle to each side. Ours
        const at = nameOf(speaker), seen = projection * Vec4(at.x, at.y, at.z, 1), below = projection * Vec4(at.x, at.y, at.z - 1, 1);
        const isSeen = seen.w > 0 && below.w > 0, yard = isSeen ? (seen.y / seen.w - below.y / below.w) / 2 * window.y : 0;
        talk.place(ui, window, free, isSeen ? Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y) : window * 0.5f,
            yard * (Things.has(speaker) ? thing : person));
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        seek.draw(ui, paint, unquiet);
        goals.draw(ui, paint);
        small.draw(ui, paint);
        announcer.draw(paint, advance.window, goals.placeOf(ui, announcer.shown), ui.unit);
    }

    /// Those that lie over all that belongs to the fight. Ground is the colour of the sheets.
    void drawTop(Ui ui, ref FlatVertex[] paint, Vec4 ground, float unquiet) const
    {
        gains.draw(ui, paint);
        advance.draw(ui, paint, unquiet);
        if (people.isOpen)
            drawWindow(ui, paint, people.root, ground, 1201);
        if (goods.bags.isOpen)
            drawWindow(ui, paint, goods.bags.root, ground, 1301);
        if (goods.character.isOpen)
        {
            drawWindow(ui, paint, goods.character.root, ground, 1401);
            drawEdge(ui, paint, goods.character.portraitPlace(ui), 1402);
            if (const beside = goods.character.panel)
                drawWindow(ui, paint, beside, ground, 1501);
        }
        if (shows.isOpen(ui))
            drawWindow(ui, paint, shows.root, ground, 2101);
        talk.draw(ui, paint);
        paper.draw(ui, paint);
        seeking.draw(ui, paint, ground);
        if (talents.isOpen)
            drawWindow(ui, paint, talents.root, ground, 1601);
        natures.draw(ui, paint, ground);
        spirits.draw(ui, paint, ground);
        forge.draw(ui, paint, ground);
    }
}
