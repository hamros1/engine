/// The windows for what one does with others: the button to look for a match and what somebody says. The HUD treats them as one.
module engine.client.windows;

import engine.client.chat.bubbles : Bubbles;
import engine.client.chat.people : PeopleWindow;
import engine.client.chat.rows : ChatRows;
import engine.client.chat.window : ChatWindow;
import engine.client.chat.writing : Sent;
import engine.client.goalstrip : GoalStrip;
import engine.client.hud : Spot;
import engine.client.naturewindow : NatureWindow;
import engine.client.papermap : PaperMap;
import engine.client.questionstrip : QuestionStrip;
import engine.client.seekbutton : SeekButton;
import engine.client.seekwindow : SeekWindow;
import engine.client.talkwindow : TalkWindow;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.protocol.party : AnswerQuestion;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : ScreenView, SeekView;

package struct Windows
{
    private SeekButton seek;
    SeekWindow seeking;
    TalkWindow talk;
    ChatWindow chat;
    Bubbles bubbles;
    PeopleWindow people;
    QuestionStrip question;
    PaperMap paper;
    NatureWindow natures;
    private GoalStrip goals;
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
        natures = new NatureWindow(ui);
        goals = GoalStrip(ui);
        auto lines = chat = new ChatWindow(ui, words, plain);
        people = new PeopleWindow(ui, words);
        people.write = (text) => lines.open(text);
        people.wish = (what) => lines.send(what);
    }

    /// Which of them it is, or none.
    Spot find(WidgetId clicked) const
    {
        size_t number;
        if (people.find(clicked, number))
            return Spot(Spot.Kind.people, number);
        if (question.find(clicked, number))
            return Spot(Spot.Kind.question, number);
        if (talk.find(clicked, number))
            return Spot(Spot.Kind.talk, number);
        if (paper.find(clicked, number))
            return Spot(Spot.Kind.paper, number);
        if (seeking.find(clicked, number))
            return Spot(Spot.Kind.size, number);
        if (natures.find(clicked, number))
            return Spot(Spot.Kind.nature, number);
        return Spot(clicked == seek.root ? Spot.Kind.seek : Spot.Kind.none);
    }

    void press(Ui ui, Spot spot)
    {
        if (spot.kind == Spot.Kind.seek)
            seek.press();
        else if (spot.kind == Spot.Kind.size)
            seeking.press(spot.slot);
        else if (spot.kind == Spot.Kind.talk)
            talk.press(spot.slot);
        else if (spot.kind == Spot.Kind.paper)
            paper.press(spot.slot);
        else if (spot.kind == Spot.Kind.nature && spot.slot == NatureWindow.opener)
            natures.open(ui, !natures.isOpen);
        else if (spot.kind == Spot.Kind.nature)
            natures.press(spot.slot);
        else if (spot.kind == Spot.Kind.people)
            people.click(ui, spot.slot);
        else if (spot.kind == Spot.Kind.question && spot.slot < 2)
            chat.send(Sent(AnswerQuestion(question.answer(), spot.slot == 0)));
    }

    /// The button is no window that Escape closes.
    bool isOpen() const
    {
        return talk.isOpen || people.isOpen || paper.isOpen || seeking.isOpen || natures.isOpen;
    }

    void close(Ui ui)
    {
        people.open(ui, false);
        talk.closed = true;
        paper.close();
        seeking.isOpen = false;
        natures.open(ui, false);
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, const ref ScreenView view, float seconds, float[2] pointer, const Vec4[3] colours)
    {
        chat.show(ui, seconds);
        bubbles.show(ui, seconds);
        people.show(ui, pointer, colours);
        question.show(ui, view.question, seconds, pointer);
        seek.show(ui, view.seek, seeking.wordsFor(view.seek), seconds);
        seeking.show(ui, view.seek, pointer);
        talk.show(ui, view.talk, seconds, pointer);
        paper.show(ui, view.paper, seconds, pointer);
        natures.show(ui, view.nature, pointer, colours);
        goals.show(ui, view.goals, seconds, colours);
        speaker = view.talk.unit;
    }

    /// The words hang over whoever says them. NameOf gives the point over a unit's head.
    void place(Ui ui, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf)
    {
        bubbles.place(ui, projection, window, nameOf);
        if (!talk.isOpen)
            return;
        const at = nameOf(speaker), seen = projection * Vec4(at.x, at.y, at.z, 1);
        talk.place(ui, window, seen.w > 0 ? Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y) : window * 0.5f);
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        seek.draw(ui, paint, unquiet);
        talk.draw(ui, paint);
        goals.draw(ui, paint);
        paper.draw(ui, paint);
        seeking.draw(ui, paint);
        natures.draw(ui, paint);
        question.draw(ui, paint);
    }
}
