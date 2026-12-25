/// The windows for what one does with others and for what one owns: the button to look for a match, what somebody says, the bags. The HUD treats them as one.
module engine.client.windows;

import engine.client.advance : Advance;
import engine.client.chat.bubbles : Bubbles;
import engine.client.chat.people : PeopleWindow;
import engine.client.chat.rows : ChatRows;
import engine.client.chat.window : ChatWindow;
import engine.client.chat.writing : Sent;
import engine.client.gains : Gains;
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
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.protocol.party : AnswerQuestion;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView;
import engine.uimodel.views : ScreenView, SeekView;
import std.algorithm : max;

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
    Reminder reminder;
    private Leaf last;              /// which leaf was seen last in calm
    private bool[leafCount] there;  /// which this world has
    private GoalStrip goals;
    private Gains gains;
    private LevelBar level;
    private Advance advance;
    private uint speaker;           /// whose words are shown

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
            Stand(Stand.Side.middle, paper.isOpen, ui[paper.root].size.x, { paper.close(); ui[paper.root].shown = false; }, (x) { ui[paper.root].offset.x = x; }),
            Stand(Stand.Side.middle, shows.isOpen(ui), ui[shows.root].size.x, { shows.open(ui, false); }, (x) { ui[shows.root].offset.x = x; }),
            Stand(Stand.Side.middle, seeking.isOpen, ui[seeking.root].size.x, { seeking.isOpen = false; ui[seeking.root].shown = false; }, (x) { ui[seeking.root].offset.x = x; }),
            Stand(talents.isAside ? Stand.Side.right : Stand.Side.middle, talents.isOpen, wide, { talents.open(ui, false); }, (x) { ui[talents.root].offset.x = talents.isAside ? -x : x - inMiddle; }, until),
            Stand(Stand.Side.middle, natures.isOpen, ui[natures.panel].size.x, { natures.open(ui, false); }, (x) { ui[natures.panel].offset.x = x; }, until),
            Stand(Stand.Side.middle, spirits.isOpen, ui[spirits.panel].size.x, { spirits.open(ui, false); }, (x) { ui[spirits.panel].offset.x = x; }, until),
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

    /// How far down the strip of a mission reaches in the upper right corner, and the button to look for a match while it stands there.
    float underGoals() const { return max(goals.foot, seek.foot); }

    /// The button is no window that Escape closes.
    bool isOpen(Ui ui) const
    {
        return talk.isOpen || people.isOpen || paper.isOpen || seeking.isOpen || goods.isOpen || showsLeaf || shows.isOpen(ui);
    }

    void close(Ui ui)
    {
        people.open(ui, false);
        shows.open(ui, false);
        talk.closed = true;
        paper.close();
        seeking.isOpen = false;
        goods.close(ui);
        turn(ui, size_t.max);
    }

    /// Colours are of a name, of what counts, and of what is less. Covered: something stands across the screen.
    void show(Ui ui, const ref ScreenView view, float seconds, float[2] pointer, const Vec4[3] colours, Vec4 wrong, Vec4 gold, bool covered)
    {
        chat.show(ui, seconds);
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
        reminder.show(ui, view, showsLeaf);
        GoodsView own = view.goods;
        own.sockets = spirits.arranged(view.goods.sockets);
        goods.show(ui, own, pointer, seconds, colours);
        goals.show(ui, view.goals, seconds, colours);
        const isTaken = covered || paper.isOpen || shows.isOpen(ui) || view.question.words.length > 0;
        gains.show(ui, view.gains, seconds, isTaken);
        level.show(ui, view.level);
        advance.show(ui, view.advance, seconds, isTaken || talk.isOpen || gains.isBusy);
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
        paper.place(ui, window);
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
    }
}
