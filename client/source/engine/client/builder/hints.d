/// One line at the top that says what one can do now, what the button under the pointer does, or what did not work. Never two at once.
module engine.client.builder.hints;

import engine.client.builder.paper : line;
import engine.client.builder.rows : Act;
import engine.client.ink : black, paper;
import engine.core.math : Vec2;
import engine.protocol.worlds : BuildRefusal;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind;
import std.array : replace;
import std.conv : text;
import std.traits : EnumMembers;

/// What one could do next. The words are parts of the screen by the same names.
enum Advice : ubyte { pick, more, put, pull, ring, knob, choose, keep, take, things, draw, erase }

package struct Hints
{
    private enum float lasts = 4;                   /// seconds that a refusal stays. Ours, as the next
    private enum float learnt = 25;                 /// and an advice in all, for by then one knows it

    private WidgetId root, words;
    private string[Advice.max + 1] advice;
    private float[Advice.max + 1] spent = 0;
    private string wrong;
    private float left = 0;
    private bool shows;

    this(Ui ui, scope string delegate(Act) keyOf)
    {
        root = ui.create("buildHint");
        words = ui.part(root, "words");
        foreach (one; [EnumMembers!Advice])
        {
            string line = ui[ui.part(root, text(one))].text.idup;
            foreach (act; [EnumMembers!Act])
                if (line.canFind("{" ~ text(act) ~ "}"))
                    line = line.replace("{" ~ text(act) ~ "}", keyOf(act));
            advice[one] = line;
        }
    }

    /// Something that is a part of the screen, or what the server gave as its reason.
    void refuse(Ui ui, string part)
    {
        wrong = ui[ui.part(root, part)].text.idup;
        left = lasts;
    }

    void refuse(Ui ui, BuildRefusal why) { refuse(ui, text(why)); }

    /// What the button of this name does, or nothing.
    string tipOf(Ui ui, string button) const
    {
        return button.length && ui.has(root, "tip_" ~ button) ? ui[ui.part(root, "tip_" ~ button)].text.idup : null;
    }

    /// Tip is what is said about whatever lies under the pointer, or nothing.
    void show(Ui ui, Advice now, string tip, float seconds)
    {
        left -= seconds;
        string line = left > 0 ? wrong : tip;
        if (!line.length && spent[now] < learnt)
        {
            spent[now] += seconds;
            line = advice[now];
        }
        shows = line.length > 0;
        ui[root].shown = shows;
        ui[words].text = line;
        ui[words].colour = left > 0 ? paper : black;
        if (shows && ui.hasLetters)
            ui[root].size = Vec2(ui.fontOf(words).widthOf(line) / ui.unit + 44, ui[root].size.y);
    }

    /// The words that stand there now.
    const(char)[] shown(Ui ui) const { return shows ? ui[words].text : null; }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (shows)
            line(paint, ui.placeOf(root), ui.unit, left > 0);
    }
}

/// Beside the pointer while one draws: how much it is, or why there is not more.
package struct Note
{
    private WidgetId root, words;

    this(Ui ui)
    {
        root = ui.create("buildNote");
        words = ui.part(root, "words");
    }

    /// Part: the name of its words, or nothing.
    void show(Ui ui, string part, size_t things, size_t joints, float[2] pointer)
    {
        ui[root].shown = part.length > 0;
        if (!part.length)
            return;
        const line = ui[ui.part(root, part)].text.idup.replace("{things}", text(things)).replace("{joints}", text(joints));
        ui[words].text = line;
        ui[words].colour = black;
        const wide = ui.hasLetters ? ui.fontOf(words).widthOf(line) / ui.unit + 32 : ui[root].size.x;
        ui[root].size = Vec2(wide, ui[root].size.y);
        ui[root].offset = Vec2(pointer[0] / ui.unit + 14, -pointer[1] / ui.unit + ui[root].size.y + 8);     // above it, on the side of a right hand
    }

    /// The words that stand there now.
    const(char)[] shown(Ui ui) const { return ui[root].shown ? ui[words].text : null; }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (ui[root].shown)
            line(paint, ui.placeOf(root), ui.unit, false);
    }
}
