/// The window with friends, those who ask, and the ignored. After WoW's FriendsFrame, with what a friend's answer needs beside it.
module engine.client.chat.people;

import engine.client.chat.rows : ChatRows;
import engine.client.chat.writing : Sent;
import engine.core.math : Vec2, Vec4;
import engine.game.defs : ClassId;
import engine.protocol.party : PartyAct, PartyMember, PartyWish;
import engine.protocol.social;
import engine.protocol.worlds : VisitWorld;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind, min, sort;
import std.array : array;
import std.conv : text;
import std.traits : EnumMembers;

final class PeopleWindow
{
    private enum size_t rows = 8, perRow = 4;
    private enum Button : ubyte { add, ignore, leave, more, close }

    /// What a click on a button of somebody's row does.
    private enum Does : ubyte { nothing, whisper, ask, part, unignore, invite, visit }

    private static struct Row
    {
        WidgetId root;
        WidgetId[perRow] buttons;
    }

    bool isOpen;
    void delegate(string text) write;           /// opens the chat with this in it
    void delegate(Sent) wish;
    const(PartyMember)[] party;                 /// if the player is in one
    string selected;                            /// the player who is the target, or nothing
    private const ChatRows words;
    package(engine.client) WidgetId root;
    private Row[rows] places;
    private WidgetId[Button.max + 1] buttons;
    private string[RelationKind.max + 1] notes; /// what stands under somebody of each kind
    string away;
    private string onTheWay;
    private string[Does.max + 1] labels;
    private string refuses;                     /// instead of part, for somebody who asks
    private Relation[] all;
    private size_t first;                       /// of them in the first row

    this(Ui ui, const ChatRows words)
    {
        this.words = words;
        write = (text) {};
        wish = (what) {};
        root = ui.create("people");
        foreach (i, ref place; places)
        {
            place.root = ui.create("personRow", root);
            ui[place.root].offset = ui[place.root].offset + Vec2(0, -float(i) * ui[place.root].size.y);
            foreach (j, name; ["first", "second", "third", "fourth"])
                place.buttons[j] = ui.create("option", ui.part(place.root, name));
        }
        foreach (one; [EnumMembers!Button])
        {
            const place = ui.part(root, text(one));
            buttons[one] = ui.create("option", place);
            ui[ui.part(buttons[one], "label")].text = ui[place].text;
        }
        string hidden(string name) { return ui[ui.part(root, name)].text.idup; }
        notes[RelationKind.asked] = hidden("asked");
        notes[RelationKind.asks] = hidden("asks");
        notes[RelationKind.ignored] = hidden("ignored");
        away = hidden("away");
        onTheWay = hidden("onTheWay");
        labels = ["", hidden("whispers"), hidden("accepts"), hidden("removes"), hidden("allows"), hidden("invites"), hidden("visits")];
        refuses = hidden("refuses");
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        first = 0;
    }

    /// Those who ask come first, then who is there.
    void set(const Relation[string] others)
    {
        all = others.byValue.array.dup;
        static int rank(const Relation one)
        {
            final switch (one.kind)
            {
            case RelationKind.asks: return 0;
            case RelationKind.friend: return one.isOnline ? 1 : 2;
            case RelationKind.asked: return 3;
            case RelationKind.ignored: return 4;
            case RelationKind.none: return 5;
            }
        }
        all.sort!((a, b) => rank(a) != rank(b) ? rank(a) < rank(b) : a.name < b.name);
        if (first >= all.length)
            first = 0;
    }

    private Does whatOf(const Relation one, size_t button) const
    {
        if (button == 3)
            return one.kind == RelationKind.friend && one.isOnline ? Does.visit : Does.nothing;
        final switch (one.kind)
        {
        case RelationKind.asks: return button == 2 ? Does.nothing : button ? Does.part : Does.ask;
        case RelationKind.friend: return button == 1 ? Does.part : !one.isOnline ? Does.nothing : !button ? Does.whisper : party.canFind!(member => member.name == one.name) ? Does.nothing : Does.invite;
        case RelationKind.asked: return button == 1 ? Does.part : Does.nothing;
        case RelationKind.ignored: return button == 1 ? Does.unignore : Does.nothing;
        case RelationKind.none: return Does.nothing;
        }
    }

    /// Where such a button lies, for whoever looks for it by what it says.
    float[2] middleOf(Ui ui, string label) const
    {
        foreach (ref place; places)
            foreach (button; place.buttons)
                if (ui[place.root].shown && ui[button].shown && ui[ui.part(button, "label")].text == label)
                    return middle(ui, button);
        foreach (button; buttons)
            if (ui[root].shown && ui[button].shown && ui[ui.part(button, "label")].text == label)
                return middle(ui, button);
        return [-1, -1];
    }

    private static float[2] middle(Ui ui, WidgetId button)
    {
        const box = ui.placeOf(button);
        return [(box.x + box.z) / 2, (box.y + box.w) / 2];
    }

    /// The number of a button, or none for the window itself.
    bool find(WidgetId clicked, out size_t number) const
    {
        number = size_t.max;
        foreach (i, ref place; places)
            foreach (j, button; place.buttons)
                if (button == clicked)
                    number = i * perRow + j;
        foreach (i, button; buttons)
            if (button == clicked)
                number = rows * perRow + i;
        return number != size_t.max || clicked == root;
    }

    void click(Ui ui, size_t number)
    {
        if (number == size_t.max)
            return;
        if (number >= rows * perRow)
            final switch (cast(Button)(number - rows * perRow))
            {
            case Button.add:                            // whoever is the target, as in FriendsFrameAddFriendButton_OnClick
                if (selected.length && !all.canFind!(one => one.name == selected && one.kind == RelationKind.friend))
                    return wish(Sent(Relate(Wish.ask, selected)));
                return write("/friend ");
            case Button.ignore:
                return write("/ignore ");
            case Button.leave:
                return wish(Sent(PartyWish(PartyAct.leave)));
            case Button.more:
                first = first + rows < all.length ? first + rows : 0;
                return;
            case Button.close:
                return open(ui, false);
            }
        const place = first + number / perRow;
        if (place >= all.length)
            return;
        const name = all[place].name;
        final switch (whatOf(all[place], number % perRow))
        {
        case Does.nothing:
            break;
        case Does.whisper:
            write("/w " ~ name ~ " ");
            break;
        case Does.ask:
            wish(Sent(Relate(Wish.ask, name)));
            break;
        case Does.part:
            wish(Sent(Relate(Wish.part, name)));
            break;
        case Does.unignore:
            wish(Sent(Relate(Wish.unignore, name)));
            break;
        case Does.invite:
            wish(Sent(PartyWish(PartyAct.invite, name)));
            break;
        case Does.visit:
            wish(Sent(VisitWorld(name)));
            break;
        }
    }

    /// Colours are of a name, of somebody who is there or asks, and of what is less.
    void show(Ui ui, float[2] pointer, const Vec4[3] colours)
    {
        if (!isOpen)
            return;
        ui[ui.part(root, "nobody")].shown = !all.length;
        foreach (i, ref place; places)
        {
            const n = first + i;
            ui[place.root].shown = n < all.length;
            if (n >= all.length)
                continue;
            const one = all[n];
            const name = ui.part(place.root, "name"), note = ui.part(place.root, "note");
            const here = one.kind == RelationKind.friend && one.isOnline;
            ui[name].text = one.name;
            ui[name].colour = colours[here || one.kind == RelationKind.asks ? 0 : 2];
            ui[note].text = here ? placeOf(one) : one.kind == RelationKind.friend ? away : notes[one.kind];
            ui[note].colour = colours[here || one.kind == RelationKind.asks ? 1 : 2];
            foreach (j, button; place.buttons)
            {
                const does = whatOf(one, j);
                ui[button].shown = does != Does.nothing;
                ui[ui.part(button, "label")].text = does == Does.part && one.kind == RelationKind.asks ? refuses : labels[does];
                ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
            }
        }
        ui[buttons[Button.leave]].shown = party.length > 0;
        ui[buttons[Button.more]].shown = all.length > rows;
        foreach (button; buttons)
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
    }

    string titleOf(uint map) const
    {
        return map ? words.titleOf(map) : onTheWay;
    }

    private string placeOf(const Relation one) const
    {
        const where = titleOf(one.map);
        const class_ = words.classes.get(ClassId(one.class_), null);
        return class_.length && where.length ? class_ ~ ", " ~ where : class_ ~ where;
    }
}
