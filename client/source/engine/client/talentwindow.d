/// The window where the player chooses talents, and the reminder that a row is open. Any number of rows and of choices in each.
module engine.client.talentwindow;

import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : StatView, TalentRowView, TalentView;
import std.array : replace;
import std.conv : text;
import std.math : ceil;
import std.string : capitalize;

final class TalentWindow
{
    enum size_t reminder = size_t.max - 1;  /// the number of the line over the bar
    bool isOpen;
    private WidgetId root, call;
    private WidgetId[] heads, entries;      /// by row, and all choices one after the other
    private const(TalentView)[] choices;
    private string choose, opens, done, chosen, planned, perhaps, missed, numbers;
    private float top;                      /// of the first row, below the title

    this(Ui ui)
    {
        root = ui.create("talents");
        call = ui.create("talentCall");
        string wording(string part) { return ui[ui.part(root, part)].text.idup; }
        choose = wording("choose");
        opens = wording("opens");
        done = wording("done");
        chosen = wording("chosen");
        planned = wording("planned");
        perhaps = wording("perhaps");
        missed = wording("missed");
        numbers = wording("stats");
        top = ui[root].size.y;              // the row in the table is as high as the empty window
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
    }

    /// Which choice this is the root of. Of the window around them it is none.
    bool find(WidgetId widget, out size_t number) const
    {
        foreach (i, entry; entries)
            if (entry == widget)
            {
                number = i;
                return true;
            }
        number = widget == call ? reminder : size_t.max;
        return widget == root || widget == call;
    }

    /// 0 for the window itself.
    uint at(size_t number) const
    {
        return number < choices.length ? choices[number].talent : 0;
    }

    /// The passive spell of the one under the pointer, or 0.
    uint under(const Ui ui, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, ref one; choices)
                if (ui.contains(entries[i], pointer))
                    return one.spell;
        return 0;
    }

    /// Colours are of what can be chosen, of what is, and of what no longer can.
    void show(Ui ui, const TalentRowView[] rows, const StatView[] stats, float[2] pointer, const Vec4[3] colours)
    {
        bool waits;
        foreach (ref row; rows)
            waits |= row.opensIn <= 0 && !row.decided && !row.mayStayEmpty;
        ui[call].shown = waits && !isOpen;
        string line;
        foreach (ref stat; stats)
            line ~= (line.length ? "   " : "") ~ numbers.replace("{name}", stat.name.capitalize).replace("{value}", text(stat.value));
        ui[ui.part(root, "stats")].text = line;
        choices = null;
        float y = top;
        foreach (r, ref row; rows)
        {
            if (heads.length <= r)
                heads ~= ui.create("talentHead", root);
            const head = heads[r];
            ui[head].shown = true;
            ui[head].offset = Vec2(ui[head].offset.x, -y);
            const over = row.decided || row.closed;
            ui[ui.part(head, "line")].text = row.decided ? done : row.closed ? missed : row.mayStayEmpty ? perhaps : row.opensIn > 0 ? opens.replace("%s", text(cast(int) ceil(row.opensIn))) : choose;
            y += ui[head].size.y;
            float lowest = 0;
            foreach (i, ref one; row.options)
            {
                const number = choices.length;
                choices ~= one;
                if (entries.length <= number)
                    entries ~= ui.create("bookEntry", root);
                const entry = entries[number];
                const size = ui[entry].size;
                ui[entry].shown = true;
                ui[entry].offset = Vec2(14 + i % 2 * size.x, -y - i / 2 * size.y);
                lowest = (i / 2 + 1) * size.y;
                const title = ui.part(entry, "title"), note = ui.part(entry, "note");
                ui[ui.part(entry, "icon")].picture = AssetId.of(one.picture);
                ui[ui.part(entry, "icon")].alpha = over && !one.chosen ? 0.35f : 1;
                ui[title].text = one.title;
                ui[title].colour = colours[one.chosen || one.planned ? 1 : over ? 2 : 0];
                ui[note].text = one.chosen ? chosen : one.planned ? planned : "";
                ui[note].colour = colours[2];
                ui[ui.part(entry, "light")].shown = !over && ui.contains(entry, pointer);
            }
            y += lowest;
        }
        foreach (head; heads[rows.length .. $])
            ui[head].shown = false;
        foreach (entry; entries[choices.length .. $])
            ui[entry].shown = false;
        ui[root].size = Vec2(ui[root].size.x, y + 10);
    }
}
