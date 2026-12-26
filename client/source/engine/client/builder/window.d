/// What one sees and clicks while building. At first only the things and five buttons; the tools come with something chosen, and the mood, the numbers and the
/// keys when they are asked for, one at a time at the left. Whatever lies over the world keeps the click.
module engine.client.builder.window;

import engine.client.builder.button : Button;
import engine.client.builder.drawing : Drawing, Draws;
import engine.client.builder.field : Field, shortly;
import engine.client.builder.handles : Mode;
import engine.client.builder.hints : Advice, Hints, Note;
import engine.client.builder.keylist : keyList;
import engine.client.builder.paper : head, sheet;
import engine.client.builder.rights : RightsWindow;
import engine.client.builder.rows;
import engine.client.builder.served : ServedSite;
import engine.client.builder.tool : Number, Tool;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.game.worldrows : ThingGroup;
import engine.protocol.worlds : BuildRefusal;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : any, canFind, countUntil;
import std.conv : text, to;
import std.string : toLower;
import std.traits : EnumMembers;

/// The picture of a thing, as whoever draws has given it to the renderer, and that of the blueprint in this place, from 0.
AssetId pictureOf(string shape) { return AssetId.of("picture " ~ shape); }
AssetId pictureOf(size_t blueprint) { return AssetId.of(text("picture of blueprint ", blueprint)); }

/// What is open at the left.
private enum Aside : ubyte { none, world, numbers, keys }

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
    private Drawing drawing;
    private Vec4 delegate(string) colour;
    private WidgetId things, tools, ways, chosen, shadeRow, numbers, keys, world;
    private Button[] tabs, always, draws, work, helps, moods;  /// always: undo and the like. Work: for what is chosen
    private WidgetId[columns * lines] cells;
    private WidgetId[shades] colours;
    private uint[columns * lines] shown;                        /// thing, or place of a blueprint from 1
    private Field search, name;
    private Field[Number.max + 1] typed;
    private Field* writes_;
    private size_t tab;
    private bool open = true;                                   /// the window with the things
    private Aside aside;
    private uint emptied;                                       /// the place of the blueprint that goes with the next click, from 1
    private Hints hints;
    private Note note;
    private RightsWindow rights;                                /// null where there is nobody else

    this(Ui ui, const BuildRows rows, Tool tool, Drawing drawing, Vec4 delegate(string) colour, string delegate(const BuildKeyDef) keyName)
    {
        this.ui = ui;
        this.rows = rows;
        this.tool = tool;
        this.drawing = drawing;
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
        foreach (one; ["undo", "redo", "keys", "leave", "world"])
            always ~= Button(ui, ui.part(tools, one), one);
        ways = ui.create("buildDraw");
        foreach (one; ["place", "line", "erase"])
            draws ~= Button(ui, ui.part(ways, one), one);
        note = Note(ui);
        chosen = ui.create("buildChosen");
        foreach (one; ["move", "turn", "size", "copy", "remove", "numbers"])
            work ~= Button(ui, ui.part(chosen, one), one);
        shadeRow = ui.create("buildColours");
        foreach (i, ref one; colours)
        {
            one = ui.create("buildColour", shadeRow);
            ui[one].offset = ui[one].offset + Vec2(i * (ui[one].size.x + 4), 0);
        }
        numbers = ui.create("buildNumbers");
        foreach (one; [EnumMembers!Number])
            typed[one] = Field(ui, numbers, text(one), 8);
        foreach (axis; ["X", "Y", "Z"])                         // as its arrow and its ring
            foreach (label; [axis.toLower ~ "Label", "turn" ~ axis ~ "Label"])
                ui[ui.part(numbers, label)].colour = colour("build" ~ axis);
        foreach (one; ["grid", "edges", "solid"])
            helps ~= Button(ui, ui.part(numbers, one), one);
        world = ui.create("buildWorld");
        foreach (i, ref mood; rows.moodLooks)
        {
            const place = ui.create("buildMood", world);
            ui[place].offset = ui[place].offset + Vec2(0, -float(i) * (ui[place].size.y + 3));
            moods ~= Button(ui, place, mood.title);
            ui[ui.part(moods[$ - 1].root, "label")].text = mood.title;
        }
        keys = keyList(ui, rows.keys, keyName);
        hints = Hints(ui, (act) => keyName(rows.keys[rows.keys.countUntil!(row => row.does == act && row.key != Key.none)]));
        if (auto served = cast(ServedSite) tool.site)
        {
            rights = new RightsWindow(ui, served);
            rights.refuse = (part) => hints.refuse(ui, part);
        }
    }

    void refused(BuildRefusal why) { hints.refuse(ui, why); }
    void toggle() { open = !open; }

    /// Nothing is typed any more, and nothing waits for a second click.
    void rest()
    {
        writes_ = null;
        emptied = 0;
    }

    /// One is typing, so that no key means anything else.
    bool writes() const { return writes_ !is null; }

    /// Whether the keyboard belongs to a field.
    bool takes(const InputEvent event)
    {
        if (!writes_)
            return false;
        if (event.kind == InputEvent.Kind.text)
        {
            if (event.letter == '\r')
                finish();
            else
                writes_.type(event.letter);
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown)
            return false;                   // whatever was held before is let go
        if (event.key == Key.escape)
            writes_ = null;
        else if (event.key == Key.tab)
            next();
        else
            writes_.move(event.key);
        return true;
    }

    private void next()
    {
        foreach (i, ref one; typed)
            if (writes_ is &one)
            {
                finish();
                write(&typed[(i + 1) % typed.length]);
                return;
            }
        finish();
    }

    private void write(Field* field)
    {
        writes_ = field;
        foreach (i, ref one; typed)
            if (field is &one)
                field.set(shortly(tool.number(cast(Number) i)));
        field.begin();
    }

    /// What was typed counts now.
    private void finish()
    {
        auto field = writes_;
        writes_ = null;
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

    /// The wheel over a window.
    void turn(float[2] at, float way)
    {
        if (rights && ui[rights.root].shown && ui.contains(rights.root, at))
            rights.turn(way);
    }

    void click(float[2] at)
    {
        if (writes_)
            finish();
        const before = emptied;
        emptied = 0;
        WidgetId under;
        foreach (root; [things, numbers, tools, ways, chosen, world, shadeRow] ~ (rights ? [rights.root] : null))
            if (ui[root].shown && ui.contains(root, at))
                under = root;
        if (under == things)
            return clickThings(at, before);
        if (under == numbers)
        {
            foreach (ref one; typed)
                if (one.isAt(ui, at))
                    return write(&one);
            foreach (ref one; helps)
                if (ui.contains(one.root, at))
                    return act(one.name.to!Act);
        }
        if (under == tools || under == chosen)
            foreach (ref one; under == tools ? always : work)
                if (ui.contains(one.root, at))
                    return press(one.name);
        foreach (ref one; draws)
            if (under == ways && ui.contains(one.root, at))
                return drawing.choose(one.name.to!Draws);
        if (under == world)
            foreach (i, ref one; moods)
                if (ui.contains(one.root, at))
                    return setMood(rows.moodLooks[i].mood.value);
        if (under == shadeRow)
            foreach (i, one; colours)
                if (ui.contains(one, at))
                    return tool.paint(cast(ubyte) i);
        if (rights && under == rights.root && !rights.click(at) && rights.name.isAt(ui, at))
            write(&rights.name);
    }

    private void press(string name)
    {
        const wish = name == "world" ? Aside.world : name == "numbers" ? Aside.numbers : name == "keys" ? Aside.keys : Aside.none;
        if (wish)
            aside = aside == wish ? Aside.none : wish;
        else
            act(name.to!Act);
    }

    /// Before is the place of the blueprint that was asked about.
    private void clickThings(float[2] at, uint before)
    {
        foreach (i, ref one; tabs)
            if (ui.contains(one.root, at))
            {
                tab = i;
                return search.set("");
            }
        if (search.isAt(ui, at))
            return write(&search);
        if (showsBlueprints && name.isAt(ui, at))
            return write(&name);
        foreach (i, one; cells)
            if (shown[i] && ui.contains(one, at))
            {
                if (!showsBlueprints)
                    return take(shown[i]);
                if (tool.site.blueprints[shown[i] - 1].pieces.length && ui.contains(ui.part(one, "away"), at))
                    return empty(shown[i], before);
                return pick(shown[i]);
            }
    }

    private bool showsBlueprints() const { return tab == blueprints && !search.text.length; }

    /// A kept one goes into the hand, whatever is chosen. Only an empty place takes what is chosen.
    private void pick(uint place)
    {
        const print = &tool.site.blueprints[place - 1];
        if (print.pieces.length)
            tool.take(print.pieces);
        else if (tool.chosen.length)
        {
            tool.site.keep(place - 1, name.text.length ? name.text : text(place), tool.chosen);
            name.set("");
        }
    }

    /// The first click asks, and the second empties the place.
    private void empty(uint place, uint before)
    {
        if (before == place)
            tool.site.keep(place - 1, "", null);
        else
            emptied = place;
    }

    private void take(uint which)
    {
        const look = &rows.thingLooks[which - 1];
        foreach (ref thing; rows.world.things)
            if (thing.id == look.thing)
                tool.solid = !thing.passes;
        tool.colour = cast(ubyte)(look.colour - 1);
        if (!drawing.picks(look.thing.value))
            tool.take(look.thing.value);
    }

    private void fill()
    {
        shown[] = 0;
        size_t count;
        const words = search.text.toLower;
        if (showsBlueprints)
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
        const plain = colour("white"), gold = colour("title"), less = colour("grey");
        const some = tool.chosen.length > 0;
        ui[things].shown = open;
        ui[chosen].shown = some;
        ui[shadeRow].shown = some || tool.holds || drawing.draws == Draws.line && drawing.hasThing;
        ui[numbers].shown = aside == Aside.numbers && some;
        ui[keys].shown = aside == Aside.keys;
        ui[world].shown = aside == Aside.world && tool.site.owns;
        ui[tools].size = Vec2(tool.site.owns ? 342 : 278, ui[tools].size.y);     // a guest has no button for the world, the last one
        string tip;
        foreach (i, ref one; tabs)
            one.show(ui, pointer, i == tab && !search.text.length, plain, gold);
        foreach (i, list; [always, work, helps, draws])
            foreach (ref one; list)
            {
                if (one.name == "world")
                    ui[one.root].shown = tool.site.owns;
                one.show(ui, pointer, isOn(one.name), plain, gold);
                if (ui[[tools, chosen, numbers, ways][i]].shown && ui.contains(one.root, pointer))
                    tip = one.name;
            }
        foreach (i, ref one; moods)
            one.show(ui, pointer, rows.moodLooks[i].mood.value == tool.site.mood, plain, gold);
        if (rights)
        {
            rights.show(ui[world].shown, seconds, pointer, writes_ is &rights.name, plain, gold, less);
            if (const own = rights.tipAt(pointer))
                tip = own;
        }
        showThings(seconds, pointer, text(count, " of ", most, " pieces"));
        foreach (i, ref one; typed)
        {
            if (writes_ !is &one)
                one.set(shortly(tool.number(cast(Number) i)));
            one.show(ui, writes_ is &one, seconds, less, gold);
        }
        string said = hints.tipOf(ui, tip);
        foreach (ref row; rows.colours)
            if (row.mood.value == tool.site.mood && row.place <= shades)
            {
                const one = colours[row.place - 1];
                ui[ui.part(one, "colour")].colour = Vec4(row.colour.x, row.colour.y, row.colour.z, 1);
                ui[ui.part(one, "chosen")].shown = row.place - 1 == tool.colourNow;
                if (ui[shadeRow].shown && ui.contains(one, pointer))
                    said = row.title;
            }
        hints.show(ui, advice(count), said, seconds);
        size_t many, joints;
        const words = drawing.note(many, joints);
        note.show(ui, words, many, joints, pointer);
    }

    private void showThings(float seconds, float[2] pointer, string count)
    {
        const gold = colour("title"), less = colour("grey"), prints = showsBlueprints;
        fill();
        string under;
        foreach (i, cell; cells)
        {
            ui[cell].shown = shown[i] > 0;
            if (!shown[i])
                continue;
            const lies = open && ui.contains(cell, pointer), at = shown[i] - 1;
            const kept = prints && tool.site.blueprints[at].pieces.length > 0;
            ui[ui.part(cell, "light")].shown = lies;
            ui[ui.part(cell, "icon")].shown = !prints || kept;
            ui[ui.part(cell, "icon")].picture = prints ? pictureOf(at) : pictureOf(rows.thingLooks[at].shape);
            ui[ui.part(cell, "away")].shown = kept && (lies || emptied == at + 1);
            ui[ui.part(cell, "awayBack")].shown = ui[ui.part(cell, "away")].shown;
            ui[ui.part(cell, "away")].colour = emptied == at + 1 ? colour("error") : gold;
            const label = ui.part(cell, "name");
            ui[label].text = !prints || kept ? "" : text(at + 1);
            ui[label].colour = less;
            if (lies)
                under = !prints ? rows.thingLooks[at].title : emptied == at + 1 ? ui[ui.part(things, "sure")].text.idup
                    : kept ? text(tool.site.blueprints[at].name, ": ", tool.site.blueprints[at].pieces.length, tool.site.blueprints[at].pieces.length == 1 ? " piece" : " pieces") : null;
        }
        const names = prints && tool.chosen.length;
        ui[ui.part(things, "under")].text = under.length ? under : names ? "" : count;
        ui[ui.part(things, "under")].colour = under.length ? gold : less;
        foreach (part; ["nameBox", "nameBack", "nameText", "nameHint"])
            ui[ui.part(things, part)].shown = names && !under.length;
        if (name.text.length || writes_ is &name)
            ui[ui.part(things, "nameHint")].shown = false;
        ui[ui.part(things, "hint")].shown = !search.text.length && writes_ !is &search;
        search.show(ui, writes_ is &search, seconds, less, gold);
        name.show(ui, writes_ is &name && names && !under.length, seconds, less, gold);
    }

    private Advice advice(size_t count) const
    {
        if (tool.holds)
            return Advice.put;
        if (drawing.draws == Draws.erase || drawing.draws == Draws.line && drawing.hasThing && !tool.chosen.length)
            return drawing.draws == Draws.erase ? Advice.erase : Advice.draw;
        if (open && showsBlueprints)
            return tool.chosen.length ? Advice.keep : tool.site.blueprints.any!(one => one.pieces.length > 0) ? Advice.take : Advice.choose;
        if (tool.chosen.length)
            return tool.mode == Mode.move ? Advice.pull : tool.mode == Mode.turn ? Advice.ring : Advice.knob;
        return !open ? Advice.things : count ? Advice.more : Advice.pick;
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
        case "solid": return tool.isSolid;
        case "place", "line", "erase": return drawing.draws == name.to!Draws;
        case "world": return aside == Aside.world;
        case "numbers": return aside == Aside.numbers;
        case "keys": return aside == Aside.keys;
        default: return false;
        }
    }

    /// The words that advise now, for the tests.
    const(char)[] advised() { return hints.shown(ui); }
    const(char)[] noted() { return note.shown(ui); }

    /// Where the middle of something lies, for the tests: a button by its name, a cell from 0, or what empties that cell.
    float[2] middleOf(string what, size_t cell = 0)
    {
        WidgetId found = what == "cell" ? cells[cell] : what == "away" ? ui.part(cells[cell], "away") : WidgetId.init;
        foreach (list; [tabs, always, work, helps, draws])
            foreach (ref one; list)
                if (one.name == what)
                    found = one.root;
        const at = found ? ui.placeOf(found) : rights.placeOf(what);
        return [(at.x + at.z) / 2, (at.y + at.w) / 2];
    }

    /// Under the words and pictures, which have their places by now.
    void draw(ref FlatVertex[] paint)
    {
        const ground = colour("panel"), one = ui.unit;
        uint seed = 11;
        foreach (root; [things, tools, ways, chosen, shadeRow, numbers, keys, world] ~ (rights ? [rights.root] : null))
        {
            seed += 13;
            if (ui[root].shown)
                sheet(paint, ui.placeOf(root), one, seed, ground);
        }
        foreach (root; [things, numbers, keys, world] ~ (rights ? [rights.root] : null))
            if (ui[root].shown)
                head(paint, ui.placeOf(root), one, seed += 7, ui[root].text);
        hints.draw(ui, paint);
        note.draw(ui, paint);
    }
}
