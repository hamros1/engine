/// The window where the player writes macros, after WoW's Blizzard_MacroUI.
module engine.client.macrowindow;

import engine.client.macros;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.game.defs : ClassId, SpellId;
import engine.scene.frame : AssetId;
import engine.ui.textfield : TextField;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : cutText, wrapText;
import engine.uimodel.views : BookView, MacroView;
import std.array : replace;
import std.conv : text;
import std.math : round;
import std.traits : EnumMembers;

final class MacroWindow
{
    enum size_t nobody = size_t.max;
    private enum size_t columns = 9, icons = 17, lines = 10;
    private enum Button : ubyte { save, cancel, remove, close }
    private enum size_t firstIcon = Macros.all, firstButton = firstIcon + icons, nameField = firstButton + Button.max + 1, textField = nameField + 1;

    bool isOpen;
    Macros macros;
    ClassId class_;                                 /// whose own macros these are
    Trouble delegate(string title, bool everybody) check;       /// of an ability
    void delegate(size_t number) removed;

    private static struct Written
    {
        WidgetId box, text, cursor;
        TextField field;
    }

    package WidgetId root;
    private WidgetId message, saved, count;
    private WidgetId[Macros.all] cells;
    private WidgetId[icons] pictures;
    private WidgetId[Button.max + 1] buttons;
    private Written[2] fields;                      /// the name and the text
    private string[Trouble.max + 1] troubles;
    private size_t chosen, writes = nobody;         /// a macro, from 1, and the field that has the keyboard
    private SpellId icon;
    private Macro before;                           /// as it is kept
    private float blink = 0;
    private const(BookView)[] choices;              /// whose icons can be taken

    this(Ui ui, Macros macros)
    {
        this.macros = macros;
        check = (title, everybody) => Trouble.none;
        removed = (number) {};
        root = ui.create("macros");
        message = ui.part(root, "message");
        count = ui.part(root, "count");
        saved = ui.part(root, "saved");
        foreach (trouble; [EnumMembers!Trouble][1 .. $])
            troubles[trouble] = ui[ui.part(root, text(trouble))].text.idup;
        foreach (i, ref cell; cells)
        {
            const own = i >= Macros.shared_, n = own ? i - Macros.shared_ : i;
            cell = ui.create("macroCell", root);
            ui[cell].offset = ui[ui.part(root, own ? "own" : "everybody")].offset + Vec2(n % columns * ui[cell].size.x, -16 - float(n / columns) * ui[cell].size.y);
        }
        foreach (i, ref picture; pictures)
        {
            picture = ui.create("macroIcon", root);
            ui[picture].offset = ui[picture].offset + Vec2(i * ui[picture].size.x, 0);
        }
        foreach (one; [EnumMembers!Button])
        {
            const place = ui.part(root, text(one));
            buttons[one] = ui.create("option", place);
            ui[ui.part(buttons[one], "label")].text = ui[place].text;
        }
        foreach (i, name; ["name", "text"])
            fields[i] = Written(ui.part(root, name ~ "Box"), ui.part(root, name ~ "Text"), ui.part(root, name ~ "Cursor"));
        fields[0].field.most = Macros.mostOfName;
        fields[1].field.most = Macros.mostLetters;
        fields[1].field.manyLines = true;
        choose(ui, 1);
    }

    /// What is being written stays when the window closes.
    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        writes = nobody;
    }

    /// Another class: its own macros are others.
    void begin(Ui ui, ClassId class_)
    {
        if (this.class_ == class_)
            return;
        this.class_ = class_;
        choose(ui, 1);
    }

    /// What of the window lies there. Of its background it is nobody.
    bool find(const Ui ui, WidgetId clicked, float[2] at, out size_t number) const
    {
        number = nobody;
        bool mine = clicked == root;
        foreach (one; buttons)
            mine |= clicked == one;
        if (!mine)
            return false;
        void look(const WidgetId[] places, size_t first)
        {
            foreach (i, place; places)
                if (ui.contains(place, at))
                    number = first + i;
        }
        look(cells, 0);
        look(pictures, firstIcon);
        look(buttons, firstButton);
        look([fields[0].box, fields[1].box], nameField);
        return true;
    }

    /// The macro that can be dragged from there, or 0.
    size_t macroAt(size_t number) const
    {
        return number < Macros.all && macros.at(class_, number + 1).name.length ? number + 1 : 0;
    }

    /// A click somewhere else gives the keyboard back.
    void leave()
    {
        writes = nobody;
    }

    void click(Ui ui, size_t number, float[2] at)
    {
        writes = nobody;
        if (number == nobody)
            return;
        if (number < firstIcon)
        {
            // Another macro keeps the one before it, or shows what is wrong with that.
            if (number + 1 != chosen && (!changed || keep(ui)))
                choose(ui, number + 1);
        }
        else if (number < firstButton)
        {
            const i = number - firstIcon;
            if (i <= choices.length)
                icon = i ? SpellId(choices[i - 1].spell) : SpellId.init;
        }
        else if (number < nameField)
            final switch (cast(Button)(number - firstButton))
            {
            case Button.save:
                keep(ui);
                break;
            case Button.cancel:
                choose(ui, chosen);
                break;
            case Button.remove:
                if (before.name.length)
                {
                    macros.set(class_, chosen, Macro.init);
                    removed(chosen);
                }
                choose(ui, chosen);
                break;
            case Button.close:
                open(ui, false);
                break;
            }
        else
        {
            writes = number - nameField;
            auto one = &fields[writes];
            const place = ui.placeOf(one.text);
            one.field.point(Vec2(at[0] - place.x, at[1] - place.y), ui.fontOf(one.text), round(place.z - place.x));
            blink = 0;
        }
    }

    private bool changed() const
    {
        return fields[0].field.text != before.name || fields[1].field.text != before.text || icon != before.icon;
    }

    private void choose(Ui ui, size_t number)
    {
        chosen = number;
        before = macros.at(class_, number);
        fields[0].field.set(before.name);
        fields[1].field.set(before.text);
        icon = before.icon;
        ui[message].text = "";
        ui[saved].shown = false;
    }

    /// Refuses a text with a mistake, and says which.
    private bool keep(Ui ui)
    {
        import std.string : strip;

        const macro_ = Macro(fields[0].field.text.strip, icon, fields[1].field.text);
        Problem problem;
        if (!macro_.name.length)
            problem.what = Trouble.name;
        else
            read(macro_.text, (title) => check(title, chosen <= Macros.shared_), problem);
        if (problem.what)
        {
            ui[message].text = troubles[problem.what].replace("{line}", text(problem.line)).replace("{word}", problem.word);
            ui[saved].shown = false;
            return false;
        }
        macros.set(class_, chosen, macro_);
        choose(ui, chosen);
        ui[saved].shown = true;
        return true;
    }

    /// While a field has the keyboard no key does anything else. Releases still reach the game.
    bool takes(Ui ui, const InputEvent event)
    {
        if (!isOpen || writes == nobody)
            return false;
        auto field = &fields[writes].field;
        if (event.kind == InputEvent.Kind.text)
        {
            const old = *field;
            field.type(event.letter);
            const place = ui.placeOf(fields[writes].text);
            if (wrapText(ui.fontOf(fields[writes].text), field.text, round(place.z - place.x)).length > (writes ? lines : 1))
                *field = old;
            blink = 0;
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown)
            return false;
        if (event.key == Key.escape)
            writes = nobody;
        else if (event.key == Key.tab)
            writes = 1 - writes;
        else
            field.move(event.key);
        blink = 0;
        return true;
    }

    /// Colours are of what is written, of a macro's name, and of a field that has the keyboard.
    void show(Ui ui, const MacroView[] views, const BookView[] book, float[2] pointer, float seconds, const Vec4[3] colours)
    {
        import std.algorithm : filter;
        import std.array : array;

        if (!isOpen)
            return;
        choices = book.filter!(one => one.isButton).array;
        foreach (i, cell; cells)
        {
            const view = i < views.length ? views[i] : MacroView.init;
            dress(ui, cell, view.picture, i + 1 == chosen, pointer);
            const name = ui.part(cell, "name");
            ui[name].text = cutText(ui.fontOf(name), view.name, (ui[cell].size.x - 4) * ui.unit);
            ui[name].colour = colours[1];
        }
        foreach (i, picture; pictures)
        {
            ui[picture].shown = i <= choices.length;
            if (i <= choices.length)
                dress(ui, picture, i ? choices[i - 1].picture : "", icon == (i ? SpellId(choices[i - 1].spell) : SpellId.init), pointer);
            ui[ui.part(picture, "auto")].shown = !i;
        }
        foreach (button; buttons)
            ui[ui.part(button, "light")].shown = ui.contains(button, pointer);
        ui[count].text = text(fields[1].field.length, " / ", Macros.mostLetters);
        blink = (blink + seconds) % 1;
        foreach (i, ref one; fields)
        {
            const font = &ui.fontOf(one.text);
            const place = ui.placeOf(one.text);
            const width = round(place.z - place.x);
            ui[one.text].text = one.field.text;
            ui[one.text].size.y = font.height * wrapText(*font, one.field.text, width).length / ui.unit;
            const at = one.field.place(*font, width);
            ui[one.cursor].shown = writes == i && blink < 0.5f;
            ui[one.cursor].offset = ui[one.text].offset + Vec2(at.x, -at.y) * (1 / ui.unit);
            ui[one.box].colour = colours[writes == i ? 2 : 0];
        }
    }

    private static void dress(Ui ui, WidgetId cell, string picture, bool chosen, float[2] pointer)
    {
        const icon = ui.part(cell, "icon");
        ui[icon].shown = picture.length > 0;
        if (picture.length)
            ui[icon].picture = AssetId.of(picture);
        ui[ui.part(cell, "light")].shown = ui.contains(cell, pointer);
        ui[ui.part(cell, "chosen")].shown = chosen;
    }
}
