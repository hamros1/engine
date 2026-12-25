/// What somebody says, drawn by code as in a comic: a paper bubble with a thick black edge, a tail that points down at the one who speaks, and the name
/// on a red strip. The words come one after the other. All ours.
module engine.client.talkwindow;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.talks : TalkDef, TalkId, TalkOptionDef;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapText;
import engine.uimodel.views : TalkView;
import std.algorithm : clamp, max, min;
import std.string : toUpper;

@Table("talk_texts") struct TalkTextDef
{
    @Key @Numbered uint id;
    @Ref!TalkDef TalkId talk;
    @MaxLength(320) string text;
    @MaxLength(48) string picture;  /// lies over the words, if there is one
}

struct TalkWindow
{
    private enum float wordsPerSecond = 16, lowest = 84, answerHigh = 34, narrowest = 300, margin = 34, pictureHigh = 118, turning = 1.5f;
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);

    WidgetId root;
    bool closed;                    /// by the player, until whoever fills the view has heard it
    ubyte answered;                 /// which answer the player has chosen, from 1, likewise
    private WidgetId words, picture, before;        /// before: the picture of the talk before, which the new one takes the place of
    private float wordsAt;                          /// from the top, as in the row
    private WidgetId[TalkOptionDef.most] places, buttons;   /// one answer below the other
    private TalkView view;
    private string title;
    private float age = 0;
    private size_t under;           /// the answer under the pointer, from 1, or 0
    private Vec2 head;              /// where the words come from, in pixels

    this(Ui ui)
    {
        root = ui.create("talk");
        words = ui.part(root, "words");
        wordsAt = ui[words].offset.y;
        picture = ui.part(root, "picture");
        before = ui.part(root, "before");
        foreach (i, name; ["answer1", "answer2", "answer3", "answer4"])
        {
            places[i] = ui.part(root, name);
            buttons[i] = ui.create("answer", places[i]);
        }
    }

    /// The number is 0 for the paper itself, and from 1 for an answer.
    bool find(WidgetId clicked, out size_t number) const
    {
        foreach (i, button; buttons)
            if (button == clicked)
                number = i + 1;
        return number || clicked == root;
    }

    package float[2] middleOf(Ui ui, string label) const
    {
        foreach (button; buttons)
            if (ui[button].shown && ui[ui.part(button, "label")].text == label)
            {
                const box = ui.placeOf(button);
                return [(box.x + box.z) / 2, (box.y + box.w) / 2];
            }
        return [-1, -1];
    }

    /// Which words it shows, or has just closed.
    package uint told() const
    {
        return view.told;
    }

    bool isOpen() const
    {
        return view.name.length > 0;
    }

    /// The first click brings the words that are missing, the next one closes it.
    void press(size_t number)
    {
        if (number)
        {
            answered = cast(ubyte) number;
            closed = true;                  // what they say to that is another page
        }
        else if (shownWords(view.text, age).length < view.text.length)
            age = float.infinity;
        else
            closed = true;
    }

    void show(Ui ui, const TalkView view, float seconds, float[2] pointer)
    {
        if (view.name != this.view.name || view.text != this.view.text || view.told != this.view.told)
        {
            age = 0;
            title = view.name.toUpper;
        }
        if (age == 0)
            ui[before].picture = AssetId.of(isOpen && this.view.picture.length ? this.view.picture : view.picture);
        this.view = TalkView(view.name, view.text, view.unit, view.told, view.answers.dup, view.picture);
        const lifts = view.picture.length ? pictureHigh : 0;
        ui[picture].shown = ui[before].shown = lifts > 0;
        ui[picture].picture = AssetId.of(view.picture);
        ui[picture].alpha = min(1.0f, age / turning);
        ui[words].offset.y = wordsAt - lifts;
        age += seconds;
        // Room for all the words from the first one on, and for the answers under them
        if (isOpen && ui.hasLetters)
        {
            const font = &ui.fontOf(words);
            const lines = wrapText(*font, view.text, ui[words].size.x * ui.unit);
            ui[words].size.y = lines.length * font.height / ui.unit;
            float wide = max(narrowest - 2 * margin, 14.5f * title.length + 40);
            foreach (line; lines)
                wide = max(wide, font.widthOf(line) / ui.unit);
            foreach (answer; view.answers)
                wide = max(wide, font.widthOf(answer) / ui.unit + 36);
            ui[root].size.x = min(wide, ui[words].size.x) + 2 * margin;
            foreach (place; places)
                ui[place].size.x = ui[root].size.x - 2 * margin;
            ui[root].size.y = max(lowest, ui[words].size.y + 36 + lifts + (view.answers.length ? 6 + answerHigh * view.answers.length : 0));
        }
        foreach (i, place; places)
            ui[place].offset.y = -(ui[words].size.y + 32 + lifts + i * answerHigh);
        ui[root].shown = isOpen;
        ui[words].text = shownWords(view.text, age);
        ui[words].colour = black;
        under = 0;
        foreach (i, button; buttons)
        {
            ui[button].shown = isOpen && i < view.answers.length && shownWords(view.text, age).length == view.text.length;
            if (ui[button].shown)
                ui[ui.part(button, "label")].text = view.answers[i];
            if (ui[button].shown && ui.contains(button, pointer))
                under = i + 1;
        }
    }

    /// Over this place on the screen, but always whole on it, between the windows and below the button at the top. It makes way to the outside, and leaves the middle free.
    void place(Ui ui, Vec2 window, float[2] free, Vec2 speaker)
    {
        head = speaker;
        const size = ui[root].size, half = size.x / 2 + 14, left = free[0] + half, right = window.x / ui.unit;
        const beside = speaker.x / ui.unit, out_ = clamp(beside - right / 2, -0.3f * size.x, 0.3f * size.x);
        ui[root].offset = Vec2(clamp(beside + out_, left, max(left, free[1] - half)),
            clamp((window.y - speaker.y) / ui.unit + 8, 60, max(60.0f, window.y / ui.unit - size.y - 100)));
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        const place = ui.placeOf(root), one = (place.w - place.y) / ui[root].size.y;
        const comes = min(1.0f, age / 0.12f), grows = (1 - comes) * 0.15f * (place.w - place.y);
        const box = Vec4(place.x + grows * 3, place.y + grows, place.z - grows * 3, place.w - grows);
        const bubble = Strip(box, 16 * one, 5 * one, 411);
        // the tail: from the lower edge towards the head, never sideways out of the bubble
        const foot = clamp(head.x + 40 * one, box.x + 60 * one, box.z - 60 * one);
        const tip = Vec2(foot + clamp(head.x - foot, -70 * one, 70 * one), box.w + 30 * one);
        const edge = 5 * one;
        triangle(paint, Vec2(foot - 17 * one - edge * 1.6f, box.w - 6 * one), Vec2(foot + 17 * one + edge * 1.6f, box.w - 6 * one),
            Vec2(tip.x, tip.y + edge * 2), black);
        bubble.draw(paint, black, 0, 1, 5 * one);
        bubble.draw(paint, paper);
        triangle(paint, Vec2(foot - 17 * one, box.w - 8 * one), Vec2(foot + 17 * one, box.w - 8 * one), tip, paper);
        const width = (46 + 14.5f * title.length) * one;
        const strip = Strip(Vec4(box.x + 22 * one, box.y - 22 * one, box.x + 22 * one + width, box.y + 14 * one), 12 * one, 3 * one, 97);
        strip.draw(paint, black, 0, 1, 4 * one);
        strip.draw(paint, red);
        strip.tear(paint, red, 1, 14 * one);
        write(paint, title, Vec2(box.x + 40 * one, box.y - 4 * one), 21 * one, -1, paper, 53);
        foreach (i, button; buttons)
            if (ui[button].shown)
            {
                const plank = Strip(ui.placeOf(button), 6 * one, 2 * one, cast(uint)(i * 13 + 5));
                plank.draw(paint, black);
                plank.draw(paint, red, 0, under == i + 1 ? 1 : 0.02f);
            }
        // a mark that more cannot come
        if (!view.answers.length && shownWords(view.text, age).length == view.text.length)
            triangle(paint, Vec2(box.z - 40 * one, box.w - 22 * one), Vec2(box.z - 22 * one, box.w - 22 * one), Vec2(box.z - 31 * one, box.w - 11 * one), red);
    }
}

/// As much of a text as is there after so many seconds, always whole words.
private string shownWords(string text, float seconds) pure nothrow @nogc @safe
{
    if (!(seconds * TalkWindow.wordsPerSecond < text.length))
        return text;
    auto left = 1 + cast(int)(seconds * TalkWindow.wordsPerSecond);
    foreach (i, char letter; text)
        if (letter == ' ' && --left == 0)
            return text[0 .. i];
    return text;
}

@safe unittest // 16 words a second: one at once, the second after 1/16 s, and all five long before a second
{
    enum text = "Small lights, but many. Look.";
    assert(shownWords(text, 0) == "Small" && shownWords(text, 0.05) == "Small" && shownWords(text, 0.07) == "Small lights,");
    assert(shownWords(text, 0.9) == text && shownWords(text, float.infinity) == text && shownWords("", 0) == "");
}
