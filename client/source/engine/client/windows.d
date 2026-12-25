/// The windows for what one does with others and for what one owns: the button to look for a match, what somebody says, the bags. The HUD treats them as one.
module engine.client.windows;

import engine.client.advance : Advance;
import engine.client.chat.bubbles : Bubbles;
import engine.client.chat.people : PeopleWindow;
import engine.client.chat.rows : ChatRows;
import engine.client.chat.window : ChatWindow;
import engine.client.chat.writing : Sent;
import engine.client.forge : ForgeWindow;
import engine.client.gains : Gains;
import engine.client.goalstrip : GoalStrip;
import engine.client.goods : Goods;
import engine.client.hud : Spot;
import engine.client.levelbar : LevelBar;
import engine.client.naturewindow : NatureWindow;
import engine.client.papermap : PaperMap;
import engine.client.questionstrip : QuestionStrip;
import engine.client.seekbutton : SeekButton;
import engine.client.leaves : Leaf;
import engine.client.seekwindow : SeekWindow;
import engine.client.spiritwindow : SpiritWindow;
import engine.client.showwindow : ShowWindow;
import engine.client.talkwindow : TalkWindow;
import engine.client.windowink : drawEdge, drawWindow;
import engine.client.windowrow : Stand;
import engine.core.input : InputEvent;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.talks : OptionDoes;
import engine.protocol.party : AnswerQuestion;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView;
import engine.uimodel.views : ScreenView, SeekView;

/// The picture of one's own body in a window, which the app draws before the interface.
struct BodyView
{
    Vec4 place = Vec4(0, 0, 0, 0);  /// in pixels. Empty while nobody looks at it
    float turn = 0;                 /// in radians, 0 from the front
    float seconds = 0;              /// that it has stood there
    float near = 0;                 /// 0: all of it, 1: the head
    uint look, colour;              /// what it has on only here, and the colours of that. Or 0
}

package struct Windows
{
    private SeekButton seek;
    SeekWindow seeking;
    TalkWindow talk;
    ChatWindow chat;
    Bubbles bubbles;
    PeopleWindow people;
    ShowWindow shows;
    QuestionStrip question;
    PaperMap paper;
    Goods goods;
    NatureWindow natures;
    SpiritWindow spirits;
    ForgeWindow forge;
    private GoalStrip goals;
    private Gains gains;
    private LevelBar level;
    private Advance advance;
    private uint speaker;           /// whose words are shown

    /// Plain is the colour of what the game itself says.
    this(Ui ui, const ChatRows words, Vec4 plain)
    {
        seek = SeekButton(ui, ui.create("seek"));
        seeking = SeekWindow(ui);
        talk = TalkWindow(ui);
        bubbles = Bubbles(ui);
        question = QuestionStrip(ui);
        paper = PaperMap(ui);
        goods = Goods(ui);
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
    Stand[] stands(Ui ui)
    {
        const beside = goods.character.panel;
        const wide = ui[goods.character.root].size.x + (beside ? ui[beside].offset.x + ui[beside].size.x : 0);
        return [
            Stand(Stand.Side.left, people.isOpen, ui[people.root].size.x, { people.open(ui, false); }, (x) { ui[people.root].offset.x = x; }),
            Stand(Stand.Side.left, goods.character.isOpen, wide, { goods.character.open(ui, false); }, (x) { ui[goods.character.root].offset.x = x; }),
            Stand(Stand.Side.right, goods.bags.isOpen, ui[goods.bags.root].size.x, { goods.bags.open(ui, false); }, (x) { ui[goods.bags.root].offset.x = -x; }),
            Stand(Stand.Side.middle, paper.isOpen, ui[paper.root].size.x, { paper.close(); ui[paper.root].shown = false; }, (x) { ui[paper.root].offset.x = x; }),
            Stand(Stand.Side.middle, shows.isOpen(ui), ui[shows.root].size.x, { shows.open(ui, false); }, (x) { ui[shows.root].offset.x = x; }),
            Stand(Stand.Side.middle, seeking.isOpen, ui[seeking.root].size.x, { seeking.isOpen = false; ui[seeking.root].shown = false; }, (x) { ui[seeking.root].offset.x = x; }),
            Stand(Stand.Side.middle, natures.isOpen, ui[natures.panel].size.x, { natures.open(ui, false); }, (x) { ui[natures.panel].offset.x = x; }),
            Stand(Stand.Side.middle, spirits.isOpen, ui[spirits.panel].size.x, { spirits.open(ui, false); }, (x) { ui[spirits.panel].offset.x = x; }),
            Stand(Stand.Side.middle, forge.isOpen, ui[forge.root].size.x, { forge.open(ui, false); }, (x) { ui[forge.root].offset.x = x; }),
            Stand(Stand.Side.middle, talk.isOpen, ui[talk.root].size.x, { talk.closed = true; ui[talk.root].shown = false; }, (x) {}),
        ];
    }

    /// Which of them it is, or none.
    Spot find(WidgetId clicked) const
    {
        size_t number;
        if (people.find(clicked, number))
            return Spot(Spot.Kind.people, number);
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
        else if (spot.kind == Spot.Kind.size)
            seeking.press(spot.slot);
        else if (spot.kind == Spot.Kind.talk)
            talk.press(spot.slot);
        else if (spot.kind == Spot.Kind.paper)
            paper.press(spot.slot);
        else if (spot.kind == Spot.Kind.nature && spot.slot == NatureWindow.opener)
            natures.isOpen || spirits.isOpen ? turn(ui, size_t.max) : turn(ui, Leaf.nature);
        else if (spot.kind == Spot.Kind.nature && spot.slot == NatureWindow.leaf + Leaf.spirits)
            turn(ui, Leaf.spirits);
        else if (spot.kind == Spot.Kind.nature)
            natures.press(spot.slot);
        else if (spot.kind == Spot.Kind.spirit && spot.slot == SpiritWindow.leaf + Leaf.nature)
            turn(ui, Leaf.nature);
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
            chat.send(Sent(AnswerQuestion(question.answer(), spot.slot == 0)));
    }

    void open(Ui ui, OptionDoes answer)
    {
        if (answer == OptionDoes.nature)
            turn(ui, Leaf.nature);
        else if (answer == OptionDoes.forge)
            forge.open(ui, true);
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
        return forge.isOpen ? BodyView(forge.portraitPlace(ui), forge.turn, forge.seconds, forge.near, forge.look, forge.colouring)
            : body_.isOpen ? BodyView(body_.portraitPlace(ui), body_.turn, body_.open_, 0, tried, colour)
            : spirits.isOpen ? BodyView(spirits.portraitPlace(ui), 0, spirits.open_) : BodyView.init;
    }

    /// Opens the sheet of what one is at this leaf, or closes it. Nature and spirits have the same place.
    void turn(Ui ui, size_t leaf)
    {
        natures.open(ui, leaf == Leaf.nature);
        spirits.open(ui, leaf == Leaf.spirits);
    }

    /// The button is no window that Escape closes.
    bool isOpen(Ui ui) const
    {
        return talk.isOpen || people.isOpen || paper.isOpen || seeking.isOpen || goods.isOpen || natures.isOpen || spirits.isOpen || forge.isOpen || shows.isOpen(ui);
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
        chat.show(ui, seconds);
        bubbles.show(ui, seconds);
        people.show(ui, pointer, colours);
        question.show(ui, view.question, seconds, pointer);
        seek.show(ui, view.seek, seeking.wordsFor(view.seek), seconds);
        seeking.show(ui, view.seek, pointer);
        talk.show(ui, view.talk, seconds, pointer);
        paper.show(ui, view.paper, seconds, pointer);
        natures.show(ui, view.nature, view.spirits.there, pointer, colours);
        spirits.show(ui, view.spirits, seconds, pointer, colours, wrong);
        forge.show(ui, seconds, pointer, colours);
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

    /// Free is where no window stands, in units. The words hang over whoever says them. NameOf gives the point over a unit's head.
    void place(Ui ui, const Mat4 projection, Vec2 window, float[2] free, scope Vec3 delegate(uint unit) nameOf)
    {
        bubbles.place(ui, projection, window, nameOf);
        advance.window = window;
        if (!talk.isOpen)
            return;
        const at = nameOf(speaker), seen = projection * Vec4(at.x, at.y, at.z, 1);
        talk.place(ui, window, free, seen.w > 0 ? Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y) : window * 0.5f);
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        seek.draw(ui, paint, unquiet);
        goals.draw(ui, paint);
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
        natures.draw(ui, paint, ground);
        spirits.draw(ui, paint, ground);
        forge.draw(ui, paint, ground);
        question.draw(ui, paint);
    }
}
