/// The small window with who may come into one's world and who may build there. Only its owner sees it.
module engine.client.builder.rights;

import engine.client.builder.field : Field;
import engine.client.builder.served : ServedSite;
import engine.client.builder.window : Button;
import engine.core.math : Vec2, Vec4;
import engine.protocol.names : tidyName;
import engine.protocol.worlds : mostNamed, NamedRight, SetRights, WhoVisits, WorldRight;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : countUntil, filter;
import std.array : array;
import std.conv : text, to;
import std.traits : EnumMembers;

package final class RightsWindow
{
    private enum size_t lines = 6;          /// the first of them. The rest hold all the same

    private Ui ui;
    private ServedSite site;
    private WidgetId root;
    private Button[] who, gives;
    private Button sendHome;
    private WidgetId[lines] names;
    Field name;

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
        name = Field(ui, root, "name", 24);
        foreach (i, ref line; names)
        {
            line = ui.create("buildFriend", root);
            ui[line].offset = ui[line].offset + Vec2(0, -float(i) * ui[line].size.y);
        }
    }

    /// Whether a click there was for a button. The field is taken by whoever has the keyboard.
    bool click(float[2] at)
    {
        if (!ui[root].shown)
            return false;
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
        foreach (ref one; gives)
            if (ui.contains(one.root, at))
            {
                give(one.name.to!WorldRight);
                return true;
            }
        foreach (i, line; names)
            if (ui[line].shown && ui.contains(line, at))
            {
                name.set(site.rights.named[i].name);
                return true;
            }
        return false;
    }

    private void tell(WhoVisits visitors, bool home, NamedRight[] named)
    {
        site.setRights(SetRights(visitors, home, named));
    }

    private void give(WorldRight right)
    {
        const friend = tidyName(name.text);
        if (!friend.length)
            return;
        auto named = site.rights.named.dup.filter!(one => one.name != friend).array;
        if (right && named.length < mostNamed)
            named ~= NamedRight(friend, right);
        tell(site.rights.visitors, false, named);
    }

    void show(float seconds, float[2] pointer, bool writes, Vec4 plain, Vec4 chosen, Vec4 less)
    {
        ui[root].shown = site.owns;
        foreach (ref one; who)
            one.show(ui, pointer, one.name.to!WhoVisits == site.rights.visitors, plain, chosen);
        const known = site.rights.named.countUntil!(one => one.name == name.text);
        foreach (ref one; gives)
            one.show(ui, pointer, known >= 0 && one.name.to!WorldRight == site.rights.named[known].right, plain, chosen);
        sendHome.show(ui, pointer, false, plain, chosen);
        name.show(ui, writes, seconds, less, chosen);
        foreach (i, line; names)
        {
            ui[line].shown = i < site.rights.named.length;
            if (i < site.rights.named.length)
                ui[ui.part(line, "name")].text = text(site.rights.named[i].name, site.rights.named[i].right == WorldRight.build ? ", builds" : ", visits");
        }
    }
}
