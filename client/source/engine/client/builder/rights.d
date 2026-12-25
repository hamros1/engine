/// The small window with who may come into one's world and who may build there, and what guests did. Only its owner sees it.
module engine.client.builder.rights;

import engine.client.builder.button : Button;
import engine.client.builder.field : Field;
import engine.client.builder.served : ServedSite;
import engine.core.math : Vec2, Vec4;
import engine.protocol.names : tidyName;
import engine.protocol.worlds : mostNamed, NamedRight, SetRights, WhoVisits, WorldRight;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind, clamp, countUntil, max, remove;
import std.conv : text, to;
import std.traits : EnumMembers;
import std.uni : icmp;

/// How the list of the server is to be when this friend gets this right, or loses the one they have. False: nothing would be different, and why. However the
/// name is written, it is the same friend.
package bool renamed(ref NamedRight[] named, string friend, WorldRight right, out string why)
{
    const at = named.countUntil!(one => icmp(one.name, friend) == 0);
    if (!right && at < 0)
        why = "notNamed";
    else if (!right)
        named = named.remove(at);
    else if (at >= 0)
        named[at].right = right;
    else if (named.length == mostNamed)
        why = "allNamed";
    else
        named ~= NamedRight(friend, right);
    return !why.length;
}

package final class RightsWindow
{
    private enum size_t lines = 8;

    private static struct Person
    {
        string name;
        WorldRight right;                   /// none: they have only built here
    }

    private Ui ui;
    private ServedSite site;
    WidgetId root;
    private Button[] who, gives;
    private Button sendHome, undoGuest;
    private WidgetId[lines] names;
    private WidgetId rest;
    private string restText;
    private size_t first;                   /// the friend in the first line
    Field name;
    private string asked;                   /// whose work goes with the next click on that button
    private string[2] undoTexts;            /// before and after the first click
    void delegate(string) refuse;           /// takes the part of the screen that says why

    this(Ui ui, ServedSite site)
    {
        this.ui = ui;
        this.site = site;
        root = ui.create("buildRights");
        foreach (one; [EnumMembers!WhoVisits])
            who ~= Button(ui, ui.part(root, text(one)), text(one));
        foreach (one; [WorldRight.none, WorldRight.visit, WorldRight.build])
            gives ~= Button(ui, ui.part(root, "may" ~ text(one)), text(one));
        sendHome = Button(ui, ui.part(root, "sendHome"), "sendHome");
        undoGuest = Button(ui, ui.part(root, "undoGuest"), "undoGuest");
        undoTexts = [ui[ui.part(root, "undoGuest")].text.idup, ui[ui.part(root, "undoSure")].text.idup];
        name = Field(ui, root, "name", 24);
        rest = ui.part(root, "rest");
        restText = ui[rest].text.idup;
        foreach (i, ref line; names)
        {
            line = ui.create("buildFriend", root);
            ui[line].offset = ui[line].offset + Vec2(0, -float(i) * ui[line].size.y);
        }
    }

    /// Those with a right of their own, and after them whoever has built here and has none now.
    private Person[] people() const
    {
        Person[] all;
        foreach (ref one; site.rights.named)
            all ~= Person(one.name, one.right);
        foreach (ref one; site.rights.guests)
            if (!site.rights.named.canFind!(other => icmp(other.name, one.name) == 0))
                all ~= Person(one.name);
        return all;
    }

    /// Whether a click there was for a button. The field is taken by whoever has the keyboard.
    bool click(float[2] at)
    {
        if (!ui[root].shown)
            return false;
        const before = asked;
        asked = null;
        foreach (ref one; who)
            if (ui.contains(one.root, at))
            {
                tell(one.name.to!WhoVisits, false, site.rights.named.dup);
                return true;
            }
        if (ui.contains(sendHome.root, at))
        {
            tell(site.rights.visitors, true, site.rights.named.dup);
            return true;
        }
        if (ui.contains(undoGuest.root, at))
        {
            undoAll(before);
            return true;
        }
        foreach (ref one; gives)
            if (ui.contains(one.root, at))
            {
                give(one.name.to!WorldRight);
                return true;
            }
        foreach (i, line; names)
            if (ui[line].shown && ui.contains(line, at))
            {
                name.set(people[first + i].name);
                return true;
            }
        return false;
    }

    /// There can be more than the lines hold.
    void turn(float way) { first = cast(size_t) clamp(cast(long) first + (way > 0 ? -1 : 1), 0, max(0L, cast(long) people.length - cast(long) lines)); }

    /// The first click asks, and the second does it. Before is whose it was asked about.
    private void undoAll(string before)
    {
        const at = site.rights.guests.countUntil!(one => icmp(one.name, name.text) == 0);
        if (!name.text.length)
            refuse("noName");
        else if (at < 0)
            refuse("noWork");
        else if (before == site.rights.guests[at].name)
            site.undoOf(before);
        else
            asked = site.rights.guests[at].name;
    }

    private void tell(WhoVisits visitors, bool home, NamedRight[] named)
    {
        site.setRights(SetRights(visitors, home, named));
    }

    private void give(WorldRight right)
    {
        const friend = tidyName(name.text);
        auto named = site.rights.named.dup;
        string why;
        if (!friend.length)
            refuse("noName");
        else if (renamed(named, friend, right, why))
            tell(site.rights.visitors, false, named);
        else
            refuse(why);
    }

    void show(bool open, float seconds, float[2] pointer, bool writes, Vec4 plain, Vec4 chosen, Vec4 less)
    {
        ui[root].shown = open && site.owns;
        if (!ui[root].shown)
            return;
        foreach (ref one; who)
            one.show(ui, pointer, one.name.to!WhoVisits == site.rights.visitors, plain, chosen);
        const all = people;
        first = cast(size_t) clamp(cast(long) first, 0, max(0L, cast(long) all.length - cast(long) lines));
        const known = all.countUntil!(one => icmp(one.name, name.text) == 0);
        foreach (ref one; gives)
            one.show(ui, pointer, known >= 0 && all[known].right && one.name.to!WorldRight == all[known].right, plain, chosen);
        sendHome.show(ui, pointer, false, plain, chosen);
        undoGuest.show(ui, pointer, asked.length > 0, plain, chosen);
        ui[ui.part(undoGuest.root, "label")].text = undoTexts[asked.length > 0];
        name.show(ui, writes, seconds, less, chosen);
        foreach (i, line; names)
        {
            const at = first + i;
            ui[line].shown = at < all.length;
            if (at >= all.length)
                continue;
            const label = ui.part(line, "name");
            ui[label].text = all[at].name ~ (all[at].right == WorldRight.build ? ", may build" : all[at].right ? ", may visit" : ", has changed something");
            ui[label].colour = at == known || ui.contains(line, pointer) ? chosen : plain;
        }
        ui[rest].shown = all.length > lines;
        ui[rest].text = text(first + 1, " to ", first + lines, " of ", all.length, restText);
    }

    /// For the tests: of a button, or of the field for a guest.
    Vec4 placeOf(string what)
    {
        foreach (ref one; who ~ gives ~ [sendHome, undoGuest])
            if (one.name == what)
                return ui.placeOf(one.root);
        return ui.placeOf(ui.part(root, "nameBox"));
    }

    /// The part of the screen that says what the button under the pointer does, or none.
    string tipAt(float[2] pointer)
    {
        if (ui[root].shown)
            foreach (ref one; who ~ gives ~ [sendHome, undoGuest])
                if (ui.contains(one.root, pointer))
                    return one.name;
        return null;
    }
}

unittest // Written in small letters it is still the friend who is on the list. Whoever is not on it cannot be taken off, and the 51st finds no room
{
    auto named = [NamedRight("Akari", WorldRight.build)];
    string why;
    assert(renamed(named, "akari", WorldRight.visit, why) && named == [NamedRight("Akari", WorldRight.visit)]);
    assert(!renamed(named, "Hotaru", WorldRight.none, why) && why == "notNamed" && named.length == 1);
    assert(renamed(named, "AKARI", WorldRight.none, why) && !named.length);
    foreach (i; 0 .. mostNamed)
        assert(renamed(named, text("Friend", i), WorldRight.build, why));
    assert(!renamed(named, "Hotaru", WorldRight.build, why) && why == "allNamed" && named.length == 50);
}
