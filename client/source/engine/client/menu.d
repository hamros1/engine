/// The menu that Escape opens, and the screen where the player chooses the keys. After WoW's GameMenuFrame and Blizzard_BindingUI.
module engine.client.menu;

import engine.client.chat.people : PeopleWindow;
import engine.client.input.bindings;
import engine.client.macrowindow : MacroWindow;
import engine.client.places : Places;
import engine.client.showwindow : ShowWindow;
import engine.client.spellbook : SpellBook;
import engine.client.talentwindow : TalentWindow;
import engine.client.windowink : drawWindow;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import std.array : replace;

final class Menu
{
    private enum Does : ubyte { spellbook, talents, macros, people, shows, keys, move, secondBar, build, logOut, leave, home, leaveMatch, rejoin, reset, unbind, okay, cancel, field }

    private struct Option
    {
        WidgetId root, label, light;
        Does does;
        size_t command, place;      /// of a field
    }

    void delegate(string) store;    /// takes the player's own keys when they are to be kept
    void delegate(bool) keepSecondBar;      /// takes whether it is on, when that changes
    bool secondBar;                 /// the player has the second action bar on
    bool leaves;                    /// the player wants out
    bool mayLogOut;                 /// there is somewhere to log out from
    bool logsOut;                   /// the player wants to
    bool mayGoHome;                 /// from a mission
    bool goesHome;                  /// they want to, until whoever sends it has heard it
    bool mayLeaveMatch, mayRejoin;  /// out of this match, or back into the one that was left
    bool leavesMatch, rejoins;      /// likewise
    bool mayBuild;                  /// in the world where they are
    bool builds;                    /// they want to, until whoever opens the tool has seen it
    private Bindings bindings;
    private SpellBook book;
    private MacroWindow macros;
    private TalentWindow talents;
    private PeopleWindow people;
    private ShowWindow shows;
    private Places places;
    private WidgetId menu, keys;
    private WidgetId press, lost, bound;            /// what the line at the bottom says
    private string pressText, lostText;
    private Option[] options;
    private WidgetId[6] last;                       /// the options at the bottom, which are not always there
    private float lastTop, menuHeight;              /// where the first of them stands, and the menu with only one
    private size_t selected = nobody;               /// the field that waits for a key
    private string before;                          /// the keys when the screen opened
    private enum size_t nobody = size_t.max;

    this(Ui ui, Bindings bindings, SpellBook book, MacroWindow macros, TalentWindow talents, PeopleWindow people, ShowWindow shows, Places places)
    {
        this.shows = shows;
        this.people = people;
        this.places = places;
        this.talents = talents;
        this.macros = macros;
        this.book = book;
        this.bindings = bindings;
        store = (text) {};
        keepSecondBar = (on) {};
        menu = ui.create("menu");
        menuHeight = ui[menu].size.y;
        last = [ui.part(menu, "build"), ui.part(menu, "logOut"), ui.part(menu, "leave"), ui.part(menu, "home"), ui.part(menu, "leaveMatch"), ui.part(menu, "rejoin")];
        lastTop = ui[last[0]].offset.y;
        keys = ui.create("keys");
        press = ui.part(keys, "press");
        lost = ui.part(keys, "lost");
        bound = ui.part(keys, "bound");
        pressText = ui[press].text.idup;
        lostText = ui[lost].text.idup;
        options = [option(ui, ui.part(menu, "spellbook"), Does.spellbook), option(ui, ui.part(menu, "talents"), Does.talents), option(ui, ui.part(menu, "macros"), Does.macros), option(ui, ui.part(menu, "people"), Does.people), option(ui, ui.part(menu, "shows"), Does.shows),
            option(ui, ui.part(menu, "keys"), Does.keys), option(ui, ui.part(menu, "move"), Does.move), option(ui, ui.part(menu, "secondBar"), Does.secondBar), option(ui, last[0], Does.build), option(ui, last[1], Does.logOut), option(ui, last[2], Does.leave), option(ui, last[3], Does.home), option(ui, last[4], Does.leaveMatch), option(ui, last[5], Does.rejoin),
            option(ui, ui.part(keys, "reset"), Does.reset), option(ui, ui.part(keys, "unbind"), Does.unbind),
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
    }

    private void close(Ui ui)
    {
        ui[menu].shown = ui[keys].shown = false;
        selected = nobody;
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
        final switch (options[number].does)
        {
        case Does.spellbook:
            close(ui);
            book.open(ui, true);
            break;
        case Does.talents:
            close(ui);
            talents.open(ui, true);
            break;
        case Does.macros:
            close(ui);
            macros.open(ui, true);
            break;
        case Does.people:
            close(ui);
            people.open(ui, true);
            break;
        case Does.shows:
            close(ui);
            shows.open(ui, true);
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
        enum float perOption = 34;              // as the others stand in the rows
        float y = lastTop;
        const isThere = [mayBuild, mayLogOut, true, mayGoHome, mayLeaveMatch, mayRejoin];
        foreach (i; [4, 5, 0, 1, 2, 3])         // a match stands above the way out of the game
        {
            ui[last[i]].shown = isThere[i];
            ui[last[i]].offset.y = y;
            if (isThere[i])
                y -= perOption;
        }
        ui[menu].size.y = menuHeight + (lastTop - y - perOption);
        foreach (i, ref one; options)
        {
            const field = one.does == Does.field;
            if (field)
            {
                const label = bindings.label(bindings.at(one.command, one.place));
                ui[one.label].text = label.length ? label : ui[ui.part(keys, "none")].text;
            }
            const dead = field ? !bindings.at(one.command, one.place) : one.does == Does.unbind && selected == nobody;
            ui[one.label].colour = colours[i == selected || one.does == Does.secondBar && secondBar ? 1 : dead ? 2 : 0];
            ui[one.light].shown = i == selected || ui.contains(one.root, pointer);
        }
    }
}
