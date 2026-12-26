/// The leaf where the player chooses talents. Any number of rows and of choices in each. In calm it is as wide as the other leaves, and in a match a column at the side.
module engine.client.talentwindow;

import engine.client.choicecard : Choice, ChoiceCard;
import engine.client.leaves;
import engine.core.math : Vec2, Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : StatView, TalentRowView, TalentView;
import std.algorithm : max;
import std.array : replace;
import std.conv : text;
import std.math : ceil;
import std.string : capitalize;

final class TalentWindow
{
    enum size_t leaf = 10_000;              /// the number of the first of the leaves at its head
    private enum float wide = 880;          // in calm, as the other leaves
    bool isOpen;
    bool isAside;                           /// a column at the right edge, so that it does not hide a fight
    package WidgetId root;
    private Leaves leaves;
    private WidgetId[] heads;               /// by row
    private ChoiceCard[] cards;             /// all choices one after the other
    private TalentView[] choices;           /// the same memory in every picture
    private const(StatView)[] told;         /// the numbers that its line says
    private string choose, opens, done, chosen, planned, yours, fromNext, technique, techniqueNext, next, worn, numbers, fighter, back, ahead;
    private float top;                      /// of the first row, below the title
    private float column;                   /// the width of the column. Whom one fights as has another one on the left
    private float headAt;                   /// where a head begins in it

    this(Ui ui)
    {
        root = ui.create("talents");
        leaves = Leaves(ui, root);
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
        fighter = wording("fighter");
        back = wording("returning");
        worn = wording("worn");
        ahead = wording("ahead");
        numbers = wording("stats");
        top = ui[root].size.y;              // the row in the table is as high as the empty window
        column = ui[root].size.x;
    }

    /// Where the column begins in a screen of this width, or nowhere while there is none.
    float begins(Ui ui, float width) const
    {
        return isOpen && isAside ? width + ui[root].offset.x - ui[root].size.x : float.infinity;
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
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
        if (leaves.find(widget, number))
        {
            number += leaf;
            return true;
        }
        number = size_t.max;
        return widget == root;
    }

    /// 0 for the window itself, and for what cannot be chosen.
    uint at(size_t number) const
    {
        return number < choices.length && !choices[number].closed ? choices[number].talent : 0;
    }

    /// 0 for a talent.
    uint classAt(size_t number) const
    {
        return number < choices.length ? choices[number].class_ : 0;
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

    /// There: which leaves this world has. The vows lie on the one with the spirits that they pay for, if it has that. Colours are of what can be chosen, of what is, and of what no longer can.
    void show(Ui ui, const TalentRowView[] rows, const StatView[] stats, const bool[leafCount] there, float[2] pointer, const Vec4[3] colours)
    {
        leaves.show(ui, there, Leaf.talents, pointer, colours);
        if (!told.length || told != stats)
        {
            string line;
            foreach (ref stat; stats)
                line ~= (line.length ? "   " : "") ~ numbers.replace("{name}", stat.name.capitalize).replace("{value}", text(stat.value));
            ui[ui.part(root, "stats")].text = line;
            told = stats.dup;
        }
        choices.length = 0;
        choices.assumeSafeAppend;
        enum float between = 20;
        const float beside = rows.length && rows[0].isClass ? column + between : 0;
        const blocks = isAside ? 1 : 2;         // in calm two rows lie beside each other
        const block = isAside ? column : wide / 2, cell = (block - 2 * 14) / 2;
        float under = top;                      // the lowest of those that lie beside each other
        float y = top, longest = top;
        size_t r;
        foreach (ref row; rows)
        {
            if (row.isVow && there[Leaf.spirits])
                continue;
            if (heads.length <= r)
                heads ~= ui.create("talentHead", root);
            const head = heads[r++];
            const x = row.isClass ? 0 : beside + (r - 1) % blocks * block;
            if ((r - 1) % blocks == 0)
                y = under;
            const float rowAt = y;
            if (headAt != headAt)
                headAt = ui[head].offset.x;
            ui[head].shown = true;
            ui[head].offset = Vec2(headAt + x, -y);
            const over = row.decided && !row.isKept && !row.again;
            ui[ui.part(head, "line")].text = row.isClass ? fighter : row.again && !row.isKept && row.opensIn <= 0 ? choose : row.isVow ? (row.inMatch ? fromNext : yours) : row.isKept ? (row.inMatch ? techniqueNext : technique) : row.decided ? done : row.opensIn > 0 ? opens.replace("%s", text(cast(int) ceil(row.opensIn))) : row.inMatch ? choose : ahead;
            y += ui[head].size.y;
            float lowest = 0;
            foreach (i, ref one; row.options)
            {
                const number = choices.length;
                choices ~= one;
                if (cards.length <= number)
                    cards ~= ChoiceCard(ui, root);
                ui[cards[number].root].size.x = cell;
                const high = ui[cards[number].root].size.y;
                lowest = (i / 2 + 1) * high;
                Choice what = {picture: one.picture, title: one.title, note: one.closed ? worn : one.chosen ? chosen : one.planned ? (row.again ? back : row.isKept || !row.inMatch ? next : planned) : "",
                    titleColour: colours[one.chosen || one.planned ? 1 : over || one.closed ? 2 : 0], noteColour: colours[2], pale: (over || one.closed) && !one.chosen, lights: !over && !one.closed};
                cards[number].show(ui, Vec2(x + 14 + i % 2 * cell, -y - i / 2 * high), what, pointer);
            }
            y += lowest;
            longest = max(longest, y);
            under = row.isClass ? top : max(under, y);
            y = rowAt;
        }
        foreach (head; heads[r .. $])
            ui[head].shown = false;
        foreach (ref card; cards[choices.length .. $])
            card.hide(ui);
        ui[root].size = Vec2(isAside ? column + beside : wide, longest + 10);
    }
}
