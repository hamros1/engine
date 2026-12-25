/// The window where the player chooses talents, and the reminder that a row is open. Any number of rows and of choices in each.
module engine.client.talentwindow;

import engine.client.choicecard : Choice, ChoiceCard;
import engine.core.math : Vec2, Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : StatView, TalentRowView, TalentView;
import std.array : replace;
import std.conv : text;
import std.math : ceil;
import std.string : capitalize;

final class TalentWindow
{
    enum size_t reminder = size_t.max - 1;  /// the number of the line over the target's frame
    enum size_t natures = size_t.max - 2;   /// and of the button for the window of the natures
    bool isOpen;
    package WidgetId root;
    private WidgetId call, nature;
    private WidgetId[] heads;               /// by row
    private ChoiceCard[] cards;             /// all choices one after the other
    private const(TalentView)[] choices;
    private string choose, opens, done, chosen, planned, yours, fromNext, technique, techniqueNext, next, swear, worn, calls, numbers;
    private bool wasOpen;                   /// whoever has seen the vows is not reminded of them any more
    private float top;                      /// of the first row, below the title

    this(Ui ui)
    {
        root = ui.create("talents");
        call = ui.create("talentCall");
        nature = ui.create("natureOpen", root);
        string wording(string part) { return ui[ui.part(root, part)].text.idup; }
        choose = wording("choose");
        opens = wording("opens");
        done = wording("done");
        chosen = wording("chosen");
        planned = wording("planned");
        yours = wording("yours");
        fromNext = wording("fromNext");
        technique = wording("technique");
        techniqueNext = wording("techniqueNext");
        next = wording("next");
        swear = wording("swear");
        worn = wording("worn");
        calls = ui[ui.part(call, "line")].text.idup;
        numbers = wording("stats");
        top = ui[root].size.y;              // the row in the table is as high as the empty window
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        wasOpen |= shown;
    }

    /// Which choice this is the root of. Of the window around them it is none.
    bool find(WidgetId widget, out size_t number) const
    {
        foreach (i, ref card; cards)
            if (card.root == widget)
            {
                number = i;
                return true;
            }
        number = widget == call ? reminder : widget == nature ? natures : size_t.max;
        return widget == root || widget == call || widget == nature;
    }

    /// 0 for the window itself, and for what cannot be chosen.
    uint at(size_t number) const
    {
        return number < choices.length && !choices[number].closed ? choices[number].talent : 0;
    }

    /// The passive spell of the one under the pointer, or 0.
    uint under(const Ui ui, float[2] pointer) const
    {
        if (isOpen)
            foreach (i, ref one; choices)
                if (ui.contains(cards[i].root, pointer))
                    return one.spell;
        return 0;
    }

    /// VowsElsewhere: the vows lie beside it with the spirits that they pay for. Colours are of what can be chosen, of what is, and of what no longer can.
    void show(Ui ui, const TalentRowView[] rows, const StatView[] stats, bool hasNatures, bool vowsElsewhere, float[2] pointer, const Vec4[3] colours)
    {
        bool waits, vowless;
        foreach (ref row; rows)
            if (row.isVow)
                vowless |= !row.inMatch && !row.decided;
            else if (!row.isKept)
                waits |= row.opensIn <= 0 && !row.decided && row.inMatch;
        ui[call].shown = !isOpen && (waits || vowless && !wasOpen);
        ui[ui.part(call, "line")].text = waits ? calls : swear;
        string line;
        foreach (ref stat; stats)
            line ~= (line.length ? "   " : "") ~ numbers.replace("{name}", stat.name.capitalize).replace("{value}", text(stat.value));
        ui[ui.part(root, "stats")].text = line;
        choices = null;
        float y = top;
        size_t r;
        foreach (ref row; rows)
        {
            if (row.isVow && vowsElsewhere)
                continue;
            if (heads.length <= r)
                heads ~= ui.create("talentHead", root);
            const head = heads[r++];
            ui[head].shown = true;
            ui[head].offset = Vec2(ui[head].offset.x, -y);
            const over = row.decided && !row.isKept;
            ui[ui.part(head, "line")].text = row.isVow ? (row.inMatch ? fromNext : yours) : row.isKept ? (row.inMatch ? techniqueNext : technique) : row.decided ? done : row.opensIn > 0 ? opens.replace("%s", text(cast(int) ceil(row.opensIn))) : choose;
            y += ui[head].size.y;
            float lowest = 0;
            foreach (i, ref one; row.options)
            {
                const number = choices.length;
                choices ~= one;
                if (cards.length <= number)
                    cards ~= ChoiceCard(ui, root);
                const size = ui[cards[number].root].size;
                lowest = (i / 2 + 1) * size.y;
                Choice what = {picture: one.picture, title: one.title, note: one.closed ? worn : one.chosen ? chosen : one.planned ? (row.isKept ? next : planned) : "",
                    titleColour: colours[one.chosen || one.planned ? 1 : over || one.closed ? 2 : 0], noteColour: colours[2], pale: (over || one.closed) && !one.chosen, lights: !over && !one.closed};
                cards[number].show(ui, Vec2(14 + i % 2 * size.x, -y - i / 2 * size.y), what, pointer);
            }
            y += lowest;
        }
        foreach (head; heads[r .. $])
            ui[head].shown = false;
        foreach (ref card; cards[choices.length .. $])
            card.hide(ui);
        ui[nature].shown = hasNatures;
        if (hasNatures)
        {
            ui[nature].offset = Vec2(ui[nature].offset.x, -y - 8);
            ui[ui.part(nature, "light")].shown = ui.contains(nature, pointer);
            y += ui[nature].size.y + 12;
        }
        ui[root].size = Vec2(ui[root].size.x, y + 10);
    }
}
