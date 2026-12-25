/// The menu that Escape opens, and the screen where the player chooses the keys. After WoW's GameMenuFrame and Blizzard_BindingUI.
module engine.client.menu;

import engine.client.chat.people : PeopleWindow;
import engine.client.input.bindings;
import engine.client.interfacesize : InterfaceSize;
import engine.client.macrowindow : MacroWindow;
import engine.client.places : Places;
import engine.client.showwindow : ShowWindow;
import engine.client.spellbook : SpellBook;
import engine.client.windowink : drawWindow;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import std.array : replace;
import std.conv : text;

/// What a row of the menu or one of the small buttons does. World has no row.
package enum Does : ubyte { character, bags, spellbook, talents, macros, people, shows, keys, move, secondBar, smaller, larger, build, logOut, leave, home, world, leaveMatch, rejoin, reset, unbind, okay, cancel, field }

final class Menu
{

    private struct Option
    {
        WidgetId root, label, light;
        Does does;
        size_t command, place;      /// of a field
        Doing key;                  /// what a key does in the same way, if hasKey
        bool hasKey;
    }

    void delegate() character, bags;        /// open these windows, or close them
    void delegate() enterWorld;     /// goes to the player's own world
    void delegate(string) store;    /// takes the player's own keys when they are to be kept
    void delegate(bool) keepSecondBar;      /// takes whether it is on, when that changes
    bool secondBar;                 /// the player has the second action bar on
    InterfaceSize size;             /// how large all of this is
    bool leaves;                    /// the player wants out
    bool mayLogOut;                 /// there is somewhere to log out from
    bool logsOut;                   /// the player wants to
    bool mayGoHome;                 /// from a mission, or from somebody's world
    bool mayEnterWorld;             /// they are in the village, where the red door is
    bool goesHome;                  /// they want to, until whoever sends it has heard it
    bool mayLeaveMatch, mayRejoin;  /// out of this match, or back into the one that was left
    bool leavesMatch, rejoins;      /// likewise
    bool mayBuild;                  /// in the world where they are
    bool builds;                    /// they want to, until whoever opens the tool has seen it
    private Bindings bindings;
    private SpellBook book;
    private MacroWindow macros;
    private void delegate() openTalents;
    private PeopleWindow people;
    private ShowWindow shows;
    private Places places;
    private WidgetId menu, keys;
    private WidgetId press, lost, bound;            /// what the line at the bottom says
    private string pressText, lostText;
    private Option[] options;
    private WidgetId[] rows;                        /// all options of the menu from the top. Some are not always there
    private WidgetId build, logOut, home, leaveMatch, rejoin, sizeName;
    private string sizeText;
    private Vec2 held, away;                        /// the button for the size that was pressed: where it lies in pixels, and in units, both from a middle
    private bool holds;                             /// it stays there, under the pointer, while everything grows around it
    private float firstTop, besides;                /// where the first of them stands, and how much higher the menu is than its rows
    private size_t selected = nobody;               /// the field that waits for a key
    private string before;                          /// the keys when the screen opened
    private enum size_t nobody = size_t.max;
    private enum float perOption = 34;              /// from one row of the menu to the next, in units

    this(Ui ui, Bindings bindings, SpellBook book, MacroWindow macros, void delegate() openTalents, PeopleWindow people, ShowWindow shows, Places places)
    {
        this.shows = shows;
        this.people = people;
        this.places = places;
        this.openTalents = openTalents;
        this.macros = macros;
        this.book = book;
        this.bindings = bindings;
        store = (text) {};
        enterWorld = () {};
        keepSecondBar = (on) {};
        menu = ui.create("menu");
        leaveMatch = ui.part(menu, "leaveMatch");
        rejoin = ui.part(menu, "rejoin");
        home = ui.part(menu, "home");
        build = ui.part(menu, "build");
        logOut = ui.part(menu, "logOut");
        sizeName = ui.part(menu, "sizeName");
        sizeText = ui[sizeName].text.idup;
        keys = ui.create("keys");
        press = ui.part(keys, "press");
        lost = ui.part(keys, "lost");
        bound = ui.part(keys, "bound");
        pressText = ui[press].text.idup;
        lostText = ui[lost].text.idup;
        void add(WidgetId row, Does does)
        {
            rows ~= row;
            options ~= option(ui, row, does);
        }
        void addKeyed(string name, Does does, Doing key)
        {
            add(ui.part(menu, name), does);
            options[$ - 1].key = key;
            options[$ - 1].hasKey = true;
        }
        addKeyed("character", Does.character, Doing.character);
        addKeyed("bags", Does.bags, Doing.bags);
        addKeyed("spellbook", Does.spellbook, Doing.spellbook);
        addKeyed("talents", Does.talents, Doing.talents);
        add(ui.part(menu, "macros"), Does.macros);
        addKeyed("people", Does.people, Doing.people);
        add(ui.part(menu, "shows"), Does.shows);
        add(ui.part(menu, "keys"), Does.keys);
        add(ui.part(menu, "move"), Does.move);
        add(ui.part(menu, "secondBar"), Does.secondBar);
        rows ~= ui.part(menu, "size");
        options ~= [option(ui, ui.part(menu, "smaller"), Does.smaller), option(ui, ui.part(menu, "larger"), Does.larger)];
        add(leaveMatch, Does.leaveMatch);
        add(rejoin, Does.rejoin);
        add(home, Does.home);
        add(build, Does.build);
        add(logOut, Does.logOut);
        add(ui.part(menu, "leave"), Does.leave);
        firstTop = ui[rows[0]].offset.y;
        besides = ui[menu].size.y - perOption * 10;     // the row in the table has room for ten
        options ~= [option(ui, ui.part(keys, "reset"), Does.reset), option(ui, ui.part(keys, "unbind"), Does.unbind),
            option(ui, ui.part(keys, "okay"), Does.okay), option(ui, ui.part(keys, "cancel"), Does.cancel)];
        foreach (i, ref command; bindings.commands)
        {
            const row = ui.create("keyRow", keys);
            enum perColumn = 25;                // ours: three columns, for all to fit
            ui[row].offset = ui[row].offset + Vec2(i / perColumn * (ui[row].size.x + 16), i % perColumn * -ui[row].size.y);
            ui[ui.part(row, "title")].text = command.title;
            foreach (place, name; ["first", "second"])
                options ~= option(ui, ui.part(row, name), Does.field, i, place);
        }
        close(ui);
    }

    /// The part of the screen says where it lies and what is on it.
    private Option option(Ui ui, WidgetId where, Does does, size_t command = 0, size_t place = 0)
    {
        const root = ui.create("option", where);
        ui[ui.part(root, "label")].text = ui[where].text;
        return Option(root, ui.part(root, "label"), ui.part(root, "light"), does, command, place);
    }

    void open(Ui ui)
    {
        ui[menu].shown = true;
        ui[menu].offset = Vec2(0, 0);
        holds = false;
    }

    private void close(Ui ui)
    {
        ui[menu].shown = ui[keys].shown = false;
        selected = nobody;
    }

    /// A window has opened that lies where the menu lies.
    void makeWay(Ui ui)
    {
        ui[menu].shown = false;
    }

    private void say(Ui ui, WidgetId line = WidgetId.init, string text = null)
    {
        foreach (one; [press, lost, bound])
            ui[one].shown = one == line;
        if (text)
            ui[line].text = text;
    }

    /// Whether the keyboard is the menu's. The key screen takes every key, and while a field waits also the mouse buttons that can be a key.
    bool takes(Ui ui, const InputEvent event, Chord chord)
    {
        const down = event.kind == InputEvent.Kind.keyDown;
        const escape = down && event.key == Key.escape;
        if (ui[menu].shown && escape)
        {
            close(ui);
            return true;
        }
        if (!ui[keys].shown)
            return false;
        if (selected != nobody && mayBind(chord))
        {
            const field = &options[selected];
            const loser = bindings.bind(field.command, field.place, chord);
            if (loser == Bindings.nobody)
                say(ui, bound);
            else
                say(ui, lost, lostText.replace("{command}", bindings.commands[loser].title).replace("{key}", bindings.label(chord)));
            selected = nobody;
            return true;
        }
        if (escape && selected != nobody)
        {
            selected = nobody;
            say(ui);
        }
        else if (escape)
            cancel(ui);
        return down;
    }

    bool changesKeys(Ui ui) const
    {
        return ui[keys].shown;
    }

    private void cancel(Ui ui)
    {
        bindings.load(before);
        close(ui);
    }

    /// The number of the option that this is the root of. Of the panels behind them it is none.
    bool find(WidgetId root, out size_t number) const
    {
        foreach (i, ref one; options)
            if (one.root == root)
            {
                number = i;
                return true;
            }
        number = nobody;
        return root == menu || root == keys;
    }

    void choose(Ui ui, size_t number)
    {
        if (number == nobody)
            return;
        act(ui, options[number].does, number);
    }

    bool bookIsOpen() const { return book.isOpen; }

    /// What stands on the row, and its key if it has one.
    string nameOf(Ui ui, Does does) const
    {
        foreach (ref one; options)
            if (one.does == does)
            {
                const key = one.hasKey ? bindings.labelOf(one.key) : null;
                return key.length ? text(ui[one.label].text, " (", key, ")") : ui[one.label].text.idup;
            }
        return null;
    }

    /// Whoever asks for a window that is open closes it. The number is that of the row.
    package void act(Ui ui, Does does, size_t number = nobody)
    {
        final switch (does)
        {
        case Does.character:
            close(ui);
            character();
            break;
        case Does.bags:
            close(ui);
            bags();
            break;
        case Does.spellbook:
            close(ui);
            book.open(ui, !book.isOpen);
            break;
        case Does.talents:
            close(ui);
            openTalents();
            break;
        case Does.macros:
            close(ui);
            macros.open(ui, true);
            break;
        case Does.people:
            close(ui);
            people.open(ui, !people.isOpen);
            break;
        case Does.shows:
            close(ui);
            shows.open(ui, !shows.isOpen(ui));
            break;
        case Does.keys:
            close(ui);
            macros.open(ui, false);
            before = bindings.save;
            say(ui);
            ui[keys].shown = true;
            break;
        case Does.move:
            close(ui);
            places.open(ui, true);
            break;
        case Does.secondBar:                // the menu stays, to see it come and go
            secondBar = !secondBar;
            keepSecondBar(secondBar);
            break;
        case Does.smaller, Does.larger:     // so it does here, and the pointer stays on the button
            hold(ui, options[number].root);
            size.change(does == Does.larger ? 1 : -1);
            break;
        case Does.build:
            close(ui);
            builds = true;
            break;
        case Does.logOut:
            close(ui);
            logsOut = true;
            break;
        case Does.leave:
            leaves = true;
            break;
        case Does.home:
            close(ui);
            goesHome = true;
            break;
        case Does.world:
            close(ui);
            enterWorld();
            break;
        case Does.leaveMatch:
            close(ui);
            leavesMatch = true;
            break;
        case Does.rejoin:
            close(ui);
            rejoins = true;
            break;
        case Does.reset:
            selected = nobody;
            bindings.reset();
            say(ui);
            break;
        case Does.unbind:
            if (selected == nobody)
                break;
            bindings.unbind(options[selected].command, options[selected].place);
            selected = nobody;
            say(ui);
            break;
        case Does.okay:
            store(bindings.save);
            close(ui);
            break;
        case Does.cancel:
            cancel(ui);
            break;
        case Does.field:
            selected = selected == number ? nobody : number;
            if (selected == nobody)
                say(ui);
            else
                say(ui, press, pressText.replace("{command}", bindings.commands[options[number].command].title));
            break;
        }
    }

    private void hold(Ui ui, WidgetId button)
    {
        const there = ui.placeOf(button), all = ui.placeOf(menu);
        const from = Vec2(there.x + there.z - all.x - all.z, all.y + all.w - there.y - there.w) * 0.5f;
        away = from * (1 / ui.unit);
        held = ui[menu].offset * ui.unit + from;
        holds = true;
    }

    /// On sheets like those of the windows. Ground is their colour.
    void draw(Ui ui, ref FlatVertex[] paint, Vec4 ground) const
    {
        foreach (i, root; [menu, keys])
            if (ui[root].shown)
                drawWindow(ui, paint, root, ground, cast(uint) (1901 + i * 100));
    }

    /// Colours are of a label, one that is chosen, and one that has nothing to say or do.
    void show(Ui ui, float[2] pointer, const Vec4[3] colours)
    {
        float y = firstTop;
        foreach (row; rows)
        {
            ui[row].shown = !(row == build && !mayBuild || row == logOut && !mayLogOut || row == home && !mayGoHome || row == leaveMatch && !mayLeaveMatch || row == rejoin && !mayRejoin);
            ui[row].offset.y = y;
            if (ui[row].shown)
                y -= perOption;
        }
        ui[menu].size.y = besides + firstTop - y;
        if (holds)
            ui[menu].offset = held * (1 / ui.unit) - away;
        ui[sizeName].text = sizeText.replace("{percent}", text(size.now));
        ui[sizeName].colour = colours[0];
        foreach (i, ref one; options)
        {
            const field = one.does == Does.field;
            if (field)
            {
                const label = bindings.label(bindings.at(one.command, one.place));
                ui[one.label].text = label.length ? label : ui[ui.part(keys, "none")].text;
            }
            if (one.hasKey)
            {
                const key = ui.part(one.root, "key");
                ui[key].text = bindings.labelOf(one.key);
                ui[key].colour = colours[2];
            }
            const dead = field ? !bindings.at(one.command, one.place) : one.does == Does.unbind && selected == nobody || one.does == Does.smaller && !size.may(-1) || one.does == Does.larger && !size.may(1);
            ui[one.label].colour = colours[i == selected || one.does == Does.secondBar && secondBar ? 1 : dead ? 2 : 0];
            ui[one.light].shown = i == selected || ui.contains(one.root, pointer);
        }
    }
}
