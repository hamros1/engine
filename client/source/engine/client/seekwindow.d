/// The sheet that opens from the button to look for a match: how many on a side, and for practice or for a rating. The look is ours.
module engine.client.seekwindow;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : RatingView, SeekView;
import std.array : replace;
import std.conv : text;

/// What was chosen. Size 0: nothing.
package struct SeekChoice
{
    ubyte size;
    bool rated;
}

package struct SeekWindow
{
    private enum mostPeople = 10;   /// on a side

    WidgetId root;
    bool isOpen;
    SeekChoice chosen;              /// until whoever asks the server has heard it
    private SeekChoice[] choices;
    private WidgetId[] buttons;     /// one for each of them
    private string practice, unrated, rated;

    /// Which sizes there are the rows say, by the words that they have for them, and also which have no matches for a rating.
    this(Ui ui)
    {
        root = ui.create("seekWindow");
        string wordsOf(string name) { return ui[ui.part(root, name)].text.idup; }
        practice = wordsOf("practice");
        unrated = wordsOf("unrated");
        rated = wordsOf("rated");
        float down = 0;
        foreach (ubyte size; 1 .. mostPeople + 1)
        {
            const name = text("size", size);
            if (!ui.has(root, name))
                continue;
            const row = ui.create("seekRow", root);
            ui[row].offset = Vec2(ui[row].offset.x, ui[row].offset.y - down);
            down += ui[row].size.y;
            ui[ui.part(row, "words")].text = wordsOf(name);
            ui[ui.part(row, "words")].colour = black;
            const reason = text("practiceOnly", size), hasRated = !ui.has(root, reason);
            if (!hasRated)
            {
                ui[ui.part(row, "why")].text = wordsOf(reason);
                ui[ui.part(row, "why")].colour = black;
                ui[ui.part(row, "why")].shown = true;
            }
            foreach (isRated; hasRated ? [false, true] : [false])
            {
                choices ~= SeekChoice(size, isRated);
                buttons ~= ui.create("option", ui.part(row, isRated ? "rated" : "practice"));
            }
        }
        ui[root].size = Vec2(ui[root].size.x, ui[root].size.y + down);      // the row in the table is as high as the empty window
    }

    /// The number of a choice, or none for the sheet itself.
    bool find(WidgetId clicked, out size_t number) const
    {
        number = size_t.max;
        foreach (i, button; buttons)
            if (button == clicked)
                number = i;
        return number != size_t.max || clicked == root;
    }

    void press(size_t number)
    {
        if (number >= choices.length)
            return;
        chosen = choices[number];
        isOpen = false;
    }

    void show(Ui ui, const ref SeekView view, float[2] pointer)
    {
        isOpen = isOpen && view.there && !view.on;
        ui[root].shown = isOpen;
        if (!isOpen)
            return;
        foreach (i, button; buttons)
        {
            ui[ui.part(button, "label")].text = choices[i].rated ? ratedWords(view.ratings, choices[i].size) : practice;
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        }
    }

    private string ratedWords(const RatingView[] all, ubyte size) const
    {
        foreach (one; all)
            if (one.size == size)
                return rated.replace("{rating}", text(one.rating));
        return unrated;
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        const box = ui.placeOf(root), one = ui.unit;
        const sheet = Strip(box, 0, 5 * one, 419);
        sheet.draw(paint, black, 0, 1, 5 * one);
        sheet.draw(paint, paper);
        sheet.tear(paint, paper, 1, 12 * one);
    }
}
