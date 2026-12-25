/// The strip over the target's frame that says that something can be chosen. Only in calm, and it goes away for the rest of the day once somebody has clicked it away. Ours.
module engine.client.reminder;

import engine.client.leaves : Leaf;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.spirits : CardKind;
import engine.uimodel.views : ScreenView;
import std.algorithm : any, canFind;
import std.array : split;
import std.conv : text;
import std.string : lineSplitter;

package final class Reminder
{
    enum size_t opens = 0, away = 1;            /// what of it can be pressed
    private enum What : size_t { talent, vow }
    private static immutable string[What.max + 1] names = ["talent", "vow"];    // in the player's own file
    package WidgetId root;
    private WidgetId cross;
    private string[What.max + 1] lines, days;   /// the day on which each was clicked away
    private What what;
    string delegate() today;
    void delegate(string) store;

    this(Ui ui)
    {
        root = ui.create("talentCall");
        cross = ui.create("talentCallAway", root);
        foreach (i, name; names)
            lines[i] = ui[ui.part(root, name)].text.idup;
        today = () => "today";
        store = (text) {};
    }

    /// A line for each that was clicked away, with the day. What is not understood counts for nothing.
    void load(string kept)
    {
        foreach (line; kept.lineSplitter)
        {
            const words = line.split;
            foreach (i, name; names)
                if (words.length == 2 && words[0] == name)
                    days[i] = words[1];
        }
    }

    bool find(WidgetId clicked, out size_t number) const
    {
        number = clicked == cross ? away : opens;
        return clicked == root || clicked == cross;
    }

    /// The leaf where one chooses it, or none if it only goes away. A vow is asked for once a day.
    size_t press(size_t number)
    {
        const leaf = number == away ? size_t.max : what == What.vow ? Leaf.spirits : Leaf.talents;
        if (number == away || what == What.vow)
            forToday(what);
        return leaf;
    }

    /// Whoever looks at the vows, however they came there, knows that they are there.
    void looked()
    {
        if (days[What.vow] != today())
            forToday(What.vow);
    }

    private void forToday(What what)
    {
        days[what] = today();
        string kept;
        foreach (i, name; names)
            if (days[i].length)
                kept ~= text(name, " ", days[i], "\n");
        store(kept);
    }

    /// IsOpen: the window where one chooses. A talent is for this match, and a vow is sworn where there is none.
    void show(Ui ui, const ref ScreenView view, bool isOpen)
    {
        const mayDo = view.calm && !isOpen;
        bool lacks(What one)
        {
            if (days[one] == today())
                return false;
            if (one == What.vow && view.spirits.there)
                return !view.hasMatch && !view.spirits.cards.any!(card => card.kind == CardKind.vow && view.spirits.kept[0].canFind(card.talent));
            return view.talents.any!((ref row) => (one == What.vow ? row.isVow && !row.inMatch : !row.isKept && !row.isClass && row.inMatch) && !row.decided
                && !row.options.any!(option => option.planned));
        }
        ui[root].shown = false;
        foreach (one; [What.talent, What.vow])
            if (mayDo && !ui[root].shown && lacks(one))
            {
                what = one;
                ui[root].shown = true;
                ui[ui.part(root, "line")].text = lines[one];
            }
    }
}
