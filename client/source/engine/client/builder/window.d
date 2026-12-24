/// What one sees and clicks while building: the things to choose from, the tools, the colours, the numbers and the keys. Whatever lies over the world keeps the click.
module engine.client.builder.window;

import engine.client.builder.field : Field;
import engine.client.builder.handles : Mode;
import engine.client.builder.rows;
import engine.client.builder.rights : RightsWindow;
import engine.client.builder.served : ServedSite;
import engine.client.builder.site : Blueprint;
import engine.client.builder.tool : Number, Tool;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.game.worldrows : ThingGroup;
import engine.protocol.worlds : BuildRefusal;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind, countUntil;
import std.conv : text, to;
import std.string : format, toLower;
import std.traits : EnumMembers;

/// The picture of a thing, as whoever draws has given it to the renderer.
AssetId pictureOf(string shape) { return AssetId.of("picture " ~ shape); }

package struct Button
{
    WidgetId root;
    string name;

    this(Ui ui, WidgetId where, string name)
    {
        root = ui.create("option", where);
        this.name = name;
        ui[ui.part(root, "label")].text = ui[where].text;
    }

    void show(Ui ui, float[2] pointer, bool on, Vec4 plain, Vec4 chosen)
    {
        ui[ui.part(root, "light")].shown = ui.contains(root, pointer);
        ui[ui.part(root, "label")].colour = on ? chosen : plain;
    }
}

final class BuildWindow
{
    private enum size_t columns = 4, lines = 5, shades = 12;
    private enum size_t blueprints = ThingGroup.max + 1;        /// the tab after the groups

    /// What a click means for whoever joins the tool and the window.
    void delegate(Act) act;
    void delegate(uint mood) setMood;

    private Ui ui;
    private const BuildRows rows;
    private Tool tool;
    private Vec4 delegate(string) colour;
    private WidgetId things, tools, numbers, keys, world, say;
    private Button[] tabs, buttons, moods;
    private WidgetId[columns * lines] cells;
    private WidgetId[shades] colours;
    private uint[columns * lines] shown;                        /// thing, or place of a blueprint from 1
    private Field search, name;
    private Field[Number.max + 1] typed;
    private Field* writes;
    private size_t tab;
    private bool open = true;                                   /// the window with the things
    private WidgetId[BuildRefusal.max + 1] refusals;
    private float sayLeft = 0;
    private RightsWindow rights;                                /// null where there is nobody else

    this(Ui ui, const BuildRows rows, Tool tool, Vec4 delegate(string) colour, string delegate(const BuildKeyDef) keyName)
    {
        this.ui = ui;
        this.rows = rows;
        this.tool = tool;
        this.colour = colour;
        things = ui.create("build");
        foreach (group; [EnumMembers!ThingGroup])
            tabs ~= Button(ui, ui.part(things, text(group)), text(group));
        tabs ~= Button(ui, ui.part(things, "blueprints"), "blueprints");
        foreach (i, ref cell; cells)
        {
            cell = ui.create("buildCell", things);
            ui[cell].offset = ui[cell].offset + Vec2(i % columns * (ui[cell].size.x + 3), -float(i / columns) * (ui[cell].size.y + 3));
        }
        search = Field(ui, things, "search", 24);
        name = Field(ui, things, "name", 24);
        tools = ui.create("buildTools");
        foreach (one; ["move", "turn", "size", "grid", "edges", "solid", "copy", "remove", "undo", "redo", "leave"])
            buttons ~= Button(ui, ui.part(tools, one), one);
        foreach (i, ref one; colours)
        {
            one = ui.create("buildColour", tools);
            ui[one].offset = ui[one].offset + Vec2(i * (ui[one].size.x + 4), 0);
        }
        numbers = ui.create("buildNumbers");
        foreach (one; [EnumMembers!Number])
            typed[one] = Field(ui, numbers, text(one), 8);
        world = ui.create("buildWorld");
        foreach (i, ref mood; rows.moodLooks)
        {
            const place = ui.create("buildMood", world);
            ui[place].offset = ui[place].offset + Vec2(i * (ui[place].size.x + 4), 0);
            moods ~= Button(ui, place, mood.title);
            ui[ui.part(moods[$ - 1].root, "label")].text = mood.title;
        }
        keys = ui.create("buildKeys");
        size_t line;
        foreach (i, ref row; rows.keys)
        {
            if (!row.title.length)
                continue;
            const place = ui.create("buildKey", keys);
            ui[place].offset = ui[place].offset + Vec2(0, -float(line++) * ui[place].size.y);
            string all = keyName(row);
            foreach (ref more; rows.keys[i + 1 .. $])
            {
                if (more.title.length)
                    break;
                all ~= " " ~ keyName(more);
            }
            ui[ui.part(place, "key")].text = all;
            ui[ui.part(place, "title")].text = row.title;
        }
        ui[keys].size = Vec2(ui[keys].size.x, line * 13 + 12);
        say = ui.create("buildSay");
        foreach (one; [EnumMembers!BuildRefusal])
            refusals[one] = ui.part(say, text(one));
        if (auto served = cast(ServedSite) tool.site)
            rights = new RightsWindow(ui, served);
    }

    void refused(BuildRefusal why)
    {
        foreach (i, one; refusals)
            if (one)
                ui[one].shown = i == why;
        sayLeft = 3;
    }

    void toggle() { open = !open; }

    /// Whether the keyboard belongs to a field.
    bool takes(const InputEvent event)
    {
        if (!writes)
            return false;
        if (event.kind == InputEvent.Kind.text)
        {
            if (event.letter == '\r')
                finish();
            else
                writes.type(event.letter);
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown && event.kind != InputEvent.Kind.keyUp)
            return false;
        if (event.kind == InputEvent.Kind.keyUp)
            return false;                   // whatever was held before is let go
        if (event.key == Key.escape)
            writes = null;
        else if (event.key == Key.tab)
            next();
        else
            writes.move(event.key);
        return true;
    }

    private void next()
    {
        foreach (i, ref one; typed)
            if (writes is &one)
            {
                finish();
                write(&typed[(i + 1) % typed.length]);
                return;
            }
        finish();
    }

    private void write(Field* field)
    {
        writes = field;
        foreach (i, ref one; typed)
            if (field is &one)
                field.set(shortly(tool.number(cast(Number) i)));
        field.begin();
    }

    /// What was typed counts now.
    private void finish()
    {
        auto field = writes;
        writes = null;
        foreach (i, ref one; typed)
            if (field is &one)
                try
                    tool.type(cast(Number) i, field.text.to!float);
                catch (Exception)
                {
                }                           // no number: it stays as it was
    }

    /// Whether anything of all this lies there. Then the world hears nothing of it.
    bool covers(float[2] at) const { return cast(bool) ui.clickableAt(at); }

    void click(float[2] at)
    {
        if (writes)
            finish();
        const under = ui.clickableAt(at);
        if (!under)
            return;
        foreach (i, ref one; tabs)
            if (ui[things].shown && ui.contains(one.root, at))
                return choose(i);
        foreach (ref one; buttons)
            if (ui.contains(one.root, at))
                return act(one.name.to!Act);
        foreach (i, ref one; moods)
            if (ui.contains(one.root, at))
                return setMood(rows.moodLooks[i].mood.value);
        foreach (i, one; colours)
            if (ui.contains(one, at))
                return tool.paint(cast(ubyte) i);
        if (rights && rights.click(at))
            return;
        if (rights && tool.site.owns && rights.name.isAt(ui, at))
            return write(&rights.name);
        if (ui[numbers].shown)
            foreach (ref one; typed)
                if (one.isAt(ui, at))
                {
                    write(&one);
                    return;
                }
        if (!open)
            return;
        if (search.isAt(ui, at))
            return write(&search);
        if (tab == blueprints && name.isAt(ui, at))
            return write(&name);
        foreach (i, one; cells)
            if (shown[i] && ui.contains(one, at))
                return pick(shown[i]);
    }

    private void choose(size_t to)
    {
        tab = to;
        search.set("");
    }

    /// A thing goes into the hand. An empty place for a blueprint takes what is chosen.
    private void pick(uint which)
    {
        if (tab == blueprints && !search.text.length)
        {
            const place = which - 1;
            const all = tool.site.blueprints;
            if (all[place].pieces.length && !tool.chosen.length)
                tool.take(all[place].pieces);
            else if (tool.chosen.length)
                tool.site.keep(place, name.text.length ? name.text : text(which), tool.chosen);
            return;
        }
        const look = &rows.thingLooks[which - 1];
        foreach (ref thing; rows.world.things)
            if (thing.id == look.thing)
                tool.solid = !thing.passes;
        tool.colour = cast(ubyte)(look.colour - 1);
        tool.take(look.thing.value);
    }

    private void fill()
    {
        shown[] = 0;
        size_t count;
        const words = search.text.toLower;
        if (tab == blueprints && !words.length)
        {
            foreach (i; 0 .. tool.site.blueprints.length)
                if (count < shown.length)
                    shown[count++] = cast(uint) i + 1;
            return;
        }
        foreach (i, ref look; rows.thingLooks)
        {
            const thing = rows.world.things.countUntil!((ref const row) => row.id == look.thing);
            if ((words.length ? look.title.toLower.canFind(words) : rows.world.things[thing].group == tab) && count < shown.length)
                shown[count++] = cast(uint) i + 1;
        }
    }

    /// Most: how many pieces there can be.
    void show(float seconds, float[2] pointer, size_t count, size_t most)
    {
        const plain = colour("white"), chosen = colour("title"), less = colour("grey");
        const picks = tab == blueprints && !search.text.length;
        ui[things].shown = open;
        ui[numbers].shown = tool.chosen.length > 0;
        fill();
        foreach (i, ref one; tabs)
            one.show(ui, pointer, i == tab && !search.text.length, plain, chosen);
        foreach (ref one; buttons)
            one.show(ui, pointer, isOn(one.name), plain, chosen);
        foreach (i, ref one; moods)
            one.show(ui, pointer, rows.moodLooks[i].mood.value == tool.site.mood, plain, chosen);
        string under;
        foreach (i, cell; cells)
        {
            ui[cell].shown = shown[i] > 0;
            if (!shown[i])
                continue;
            const lies = ui.contains(cell, pointer);
            const print = picks ? &tool.site.blueprints[shown[i] - 1] : null;
            ui[ui.part(cell, "light")].shown = lies;
            ui[ui.part(cell, "icon")].shown = !picks;
            ui[ui.part(cell, "name")].text = !picks ? "" : print.pieces.length ? print.name[0 .. shortest(print.name)] : text(shown[i]);
            ui[ui.part(cell, "name")].colour = picks && print.pieces.length ? chosen : less;
            if (!picks)
                ui[ui.part(cell, "icon")].picture = pictureOf(rows.thingLooks[shown[i] - 1].shape);
            if (lies)
                under = !picks ? rows.thingLooks[shown[i] - 1].title : print.pieces.length ? text(print.name, ", ", print.pieces.length, " pieces") : "";
        }
        ui[ui.part(things, "under")].text = under;
        ui[ui.part(things, "keep")].shown = picks && !under.length;
        ui[ui.part(things, "nameBox")].shown = ui[ui.part(things, "nameBack")].shown = ui[ui.part(things, "nameText")].shown = picks;
        ui[ui.part(things, "hint")].shown = !search.text.length && writes !is &search;
        search.show(ui, writes is &search, seconds, less, chosen);
        name.show(ui, writes is &name && picks, seconds, less, chosen);
        foreach (i, ref one; typed)
        {
            if (writes !is &one)
                one.set(shortly(tool.number(cast(Number) i)));
            one.show(ui, writes is &one, seconds, less, chosen);
        }
        ui[ui.part(tools, "count")].text = text(count, " of ", most, " pieces", tool.chosen.length > 1 ? text(", ", tool.chosen.length, " chosen") : "");
        foreach (ref row; rows.colours)
            if (row.mood.value == tool.site.mood && row.place <= shades)
            {
                const one = colours[row.place - 1];
                ui[ui.part(one, "colour")].colour = Vec4(row.colour.x, row.colour.y, row.colour.z, 1);
                ui[ui.part(one, "chosen")].shown = row.place - 1 == tool.colour;
                if (ui.contains(one, pointer))
                    ui[ui.part(tools, "count")].text = row.title;
            }
        if (rights)
            rights.show(seconds, pointer, writes is &rights.name, plain, chosen, less);
        sayLeft -= seconds;
        ui[say].shown = sayLeft > 0;
    }

    private bool isOn(string name) const
    {
        switch (name)
        {
        case "move": return tool.mode == Mode.move;
        case "turn": return tool.mode == Mode.turn;
        case "size": return tool.mode == Mode.size;
        case "grid": return tool.helps.grid;
        case "edges": return tool.helps.edges;
        case "solid": return tool.solid;
        default: return false;
        }
    }
}

/// So many bytes of it fit on a cell, never half a letter.
private size_t shortest(string name)
{
    import std.utf : stride;

    size_t end;
    foreach (_; 0 .. 7)
        if (end < name.length)
            end += stride(name, end);
    return end;
}

/// Two places behind the point, and none that say nothing.
private string shortly(float number)
{
    auto line = format("%.2f", number);
    while (line[$ - 1] == '0')
        line = line[0 .. $ - 1];
    if (line[$ - 1] == '.')
        line = line[0 .. $ - 1];
    return line == "-0" ? "0" : line;
}

unittest
{
    assert(shortly(2) == "2" && shortly(-1.25f) == "-1.25" && shortly(0.5f) == "0.5" && shortly(-0.001f) == "0" && shortly(100) == "100");
}
