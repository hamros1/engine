/// Something that somebody asks, at the top of the screen: torn paper with the words, two buttons, and a line of ink that runs out with the time. All ours.
module engine.client.questionstrip;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.protocol.party : Question, QuestionKind;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapText;
import engine.uimodel.views : QuestionView;
import std.array : replace;
import std.traits : EnumMembers;

package struct QuestionStrip
{
    enum uint leaving = uint.max;   /// the number of the one question that only this side asks: whether they leave the mission
    enum Chosen : ubyte { nothing, leave, stay }
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), under = Vec4(0.72f, 0.67f, 0.58f, 1);

    WidgetId root;
    uint[] answered;                /// questions, until whoever fills the view has heard it
    Chosen chosen;                  /// what they said to that, likewise
    private WidgetId words;
    private WidgetId[2] buttons;    /// yes and no
    private string[QuestionKind.max + 1] texts;
    private string[2][QuestionKind.max + 1] labels;     /// for yes and no
    private string leaves;
    private string[2] leaveOrStay;
    private QuestionView view;
    private enum float quiet = 0.4f;                    /// seconds without an answer after another question has come. Ours
    private float age = 0;
    private float high;             /// of the paper with one line
    private uint shownNumber;

    this(Ui ui)
    {
        root = ui.create("question");
        words = ui.part(root, "words");
        high = ui[root].size.y;
        foreach (i, name; ["yes", "no"])
            buttons[i] = ui.create("option", ui.part(root, name));
        leaves = ui[ui.part(root, "leaveMission")].text.idup;
        foreach (i, name; ["Yes", "No"])
            leaveOrStay[i] = ui[ui.part(root, "leaveMission" ~ name)].text.idup;
        static foreach (kind; EnumMembers!QuestionKind)
        {
            texts[kind] = ui[ui.part(root, kind.stringof)].text.idup;
            foreach (i, name; ["Yes", "No"])
                labels[kind][i] = ui[ui.part(root, kind.stringof ~ name)].text.idup;
        }
    }

    /// About: the mission or the piece, in words.
    QuestionView viewOf(const Question question, string about, float left, bool more) const
    {
        return QuestionView(question.number, texts[question.kind].replace("{name}", question.from).replace("{mission}", about).replace("{piece}", about), left, labels[question.kind], more);
    }

    /// It waits until it is answered.
    QuestionView viewOfLeaving(bool more) const { return QuestionView(leaving, leaves, 1, leaveOrStay, more); }

    /// Which one stands there, or 0.
    uint now() const { return view.number; }

    /// Where the words belong that begin at this place: below the paper while it hangs there. In units of the interface.
    Vec2 clearOf(Ui ui, Vec2 start) const
    {
        enum float between = 14;                        // ours
        return view.words.length ? Vec2(ui[root].offset.x, ui[root].offset.y - ui[root].size.y - between) : start;
    }

    /// The number is 0 for yes, 1 for no, or none for the paper itself.
    bool find(WidgetId clicked, out size_t number) const
    {
        number = size_t.max;
        foreach (i, button; buttons)
            if (button == clicked)
            {
                if (age >= quiet)                       // the second click of a double click was meant for the one before, and goes nowhere
                    number = i;
                return true;
            }
        return clicked == root;
    }

    /// Which question it was. It is gone at once, and not first when the server says so.
    uint answer()
    {
        const number = view.number;
        view = QuestionView.init;
        answered ~= number;
        return number;
    }

    void show(Ui ui, const QuestionView view, float seconds, float[2] pointer)
    {
        age = view.number == shownNumber ? age + seconds : 0;
        shownNumber = view.number;
        this.view = view;
        ui[root].shown = view.words.length > 0;
        ui[words].text = view.words;
        ui[words].colour = black;
        if (view.words.length && ui.hasLetters)     // the paper grows downwards with its lines
        {
            const font = &ui.fontOf(words);
            const one = font.height / ui.unit, lines = wrapText(*font, view.words, ui[words].size.x * ui.unit).length;
            ui[words].size.y = lines * one;
            ui[root].size.y = high + (lines - 1) * one;
        }
        foreach (i, button; buttons)
        {
            ui[ui.part(button, "label")].text = view.answers[i];
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        }
    }

    /// In the middle, or further to the left if something else begins there. In units of the interface.
    void makeRoom(Ui ui, float width, float begins)
    {
        import std.algorithm : min;
        enum float between = 14;
        ui[root].offset.x = min(0, begins - between - (width + ui[root].size.x) / 2);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!view.words.length)
            return;
        const box = ui.placeOf(root), one = ui.unit;
        if (view.more)          // the edge of the next sheet behind it, 7 units further. Ours
        {
            const next = Strip(Vec4(box.x + 7 * one, box.y + 7 * one, box.z + 7 * one, box.w + 7 * one), 10 * one, 3 * one, 41 + view.number);
            next.draw(paint, black, 0, 1, 4 * one);
            next.draw(paint, under);
            next.tear(paint, under, 1, 10 * one);
        }
        const strip = Strip(box, 10 * one, 3 * one, 40 + view.number);
        strip.draw(paint, black, 0, 1, 4 * one);
        strip.draw(paint, paper);
        strip.tear(paint, paper, 1, 10 * one);
        const line = Strip(Vec4(box.x + 24 * one, box.w - 9 * one, box.z - 24 * one, box.w - 5 * one), 2 * one, 1 * one, 17);
        line.draw(paint, red, 0, view.left);
    }
}
