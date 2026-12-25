/// The screens of the entrance: which parts each one shows and what stands on it. Its words are rows.
module engine.client.entrance.screens;

import engine.client.entrance.form : Form, Shape;
import engine.client.entrance.sheets : Sheets, Shown;
import engine.core.math : Vec4;
import engine.game.defs : ClassId, TalentId;
import engine.protocol.authmessages : mostEmailBytes;
import engine.protocol.messages : CharacterRow;
import engine.protocol.names : longestName;
import engine.scene.flat : DrawList;
import engine.ui.ui : Ui, WidgetId;
import std.array : replace;
import std.conv : text;

/// A class that can be chosen, what it does in one line, and its colour.
struct Offered
{
    ClassId class_;
    string title, says;
    Vec4 colour;
}

/// A vow that can be sworn, and what it does.
struct Oath
{
    TalentId id;
    string title, text;
}

/// Returns: the line is lost and it tries to come back by itself. Old: the server plays by other rules, and only a newer game helps.
package enum At { waits, returns, login, register, code, forgot, newPassword, lost, old, character }

/// What each screen shows. A character's classes and name come beside it.
private immutable string[][At.max + 1] parts = [
    At.waits: [],
    At.returns: ["enter"],
    At.login: ["email", "password", "stays", "enter", "register", "forgot"],
    At.register: ["email", "password", "stays", "enter", "back"],
    At.code: ["code", "enter", "back"],
    At.forgot: ["email", "enter", "back"],
    At.newPassword: ["code", "password", "stays", "enter", "back"],
    At.lost: ["enter", "logout"],
    At.old: ["logout"],
    At.character: ["play", "leave"],
];

/// In this order they lie below each other in the sheet, as far as they show.
private immutable string[] column = ["message", "code", "email", "password", "name", "stays", "enter", "play", "register", "forgot", "back", "logout", "vow", "vows", "leave"];

package final class Screens
{
    private Ui ui;
    Form form;
    const Offered[] offered;
    const Oath[] oaths;
    size_t chosen;                      /// of those offered
    private Sheets sheets;
    private bool isFault;               /// what stands under the title says that something went wrong
    private WidgetId words;
    private At at_;

    this(Ui ui, const Offered[] offered, const Oath[] oaths)
    {
        this.ui = ui;
        this.offered = offered;
        this.oaths = oaths;
        words = ui.create("entranceWords");
        form = new Form(ui);
        form.addLine("code", 8);                // in the order in which they stand
        form.addLine("email", mostEmailBytes);
        form.addLine("password", 128, true);
        form.addLine("name", longestName);
        form.addButton("stays", Shape.tick);
        form.addButton("enter", Shape.main);
        form.addButton("play", Shape.main);
        foreach (name; ["register", "forgot", "back", "logout"])
            form.addButton(name);
        foreach (i, ref one; offered)
            form.addRow("classes", text("class", i), i, one.title, false);      // the arrows go through them
        foreach (i, ref one; oaths)
            form.addRow("vows", text("vow", i), i, one.title, true);
        form.addButton("leave");
        form.stack(column);
    }

    /// The one that is shown.
    At at() const
    {
        return at_;
    }

    /// Characters: whom the account has, for the screen that shows them.
    void go(At where, const CharacterRow[] characters)
    {
        at_ = where;
        const has = at == At.character && characters.length > 0;
        string[] shown = parts[at].dup;
        if (at == At.character)
        {
            foreach (i; 0 .. offered.length)
                shown ~= text("class", i);
            if (!has)
                shown ~= "name";
            else
                foreach (i; 0 .. oaths.length)
                    shown ~= text("vow", i);
        }
        form.show(shown);
        const which = at == At.character && !has ? "create" : text(at);
        form.say("title", has ? characters[0].name : wordsOf(which ~ "Title"));
        form.rename(at == At.character ? "play" : "enter", wordsOf(which ~ "Enter"));
        form.say("message", has ? wordsOf("played").replace("{number}", text(characters[0].played)) : "");
        isFault = false;
        form.atRight = at == At.character;          // the body stands between the classes and this
        foreach (part; ["choice", "className", "classSays"])
            form.reveal(part, at == At.character);
        form.room = at == At.waits || at == At.returns ? 44 : 0;        // for the drops of ink
        form.reveal("vows", has);
        form.reveal("game", at != At.character);
    }

    /// The next class, or the one before. After the last comes the first.
    void walk(int way)
    {
        form.press(text("class", (chosen + offered.length + way) % offered.length));
    }

    /// Under the title, by its name in the rows.
    void say(string word, string email = "")
    {
        form.say("message", word.length ? wordsOf(word).replace("{email}", email) : "");
        isFault = word.length && word != "codeSent" && word != "returns";
    }

    /// They are in the rows, as parts of a screen that is never shown.
    string wordsOf(string name)
    {
        return ui.has(words, name) ? ui[ui.part(words, name)].text.idup : "";
    }

    /// What auth said, and how long one has to wait if one does.
    void answer(string result, bool onlyWaits, uint waitMs)
    {
        say(result, form.text("email"));
        if (waitMs)
            form.say("message", onlyWaits ? untilOf(waitMs) : wordsOf(result) ~ " " ~ untilOf(waitMs));
    }

    private string untilOf(uint waitMs)
    {
        const seconds = (waitMs + 999) / 1000;
        if (seconds > 7200)
            return wordsOf("waitHours").replace("{number}", text((seconds + 3599) / 3600));
        return seconds < 120 ? wordsOf("waitSeconds").replace("{number}", text(seconds)) : wordsOf("waitMinutes").replace("{number}", text((seconds + 59) / 60));
    }

    /// Stays: the tick is set.
    DrawList draw(float seconds, bool stays, const CharacterRow[] characters)
    {
        form.rename("stays", wordsOf(stays ? "staysOn" : "staysOff"));
        foreach (i; 0 .. offered.length)
            form.mark(text("class", i), i == chosen);
        form.mark("stays", stays);
        showVow(characters);
        form.say("className", titleOf(offered[chosen].title));
        form.say("classSays", offered[chosen].says);
        form.draw(seconds);
        const shown = Shown(at == At.waits || at == At.returns, isFault, at == At.character, chosen, colours);
        sheets.advance(shown, seconds);
        return sheets.draw(ui, form, ui.draw(), shown);
    }

    private const(Vec4)[] colours() const
    {
        import std.algorithm : map;
        import std.array : array;

        return offered.map!(one => one.colour).array;
    }

    /// The one that the character has, as the server says, and what it does.
    private void showVow(const CharacterRow[] characters)
    {
        string line;
        if (at == At.character && characters.length)
        {
            line = wordsOf("noVow");
            foreach (i, ref one; oaths)
            {
                const isSworn = one.id.value == characters[0].vow;
                form.mark(text("vow", i), isSworn);
                if (isSworn)
                    line = one.title ~ ". " ~ one.text;
            }
        }
        form.say("vow", line);
    }
}

/// In broad strokes there are no brackets.
private string titleOf(string title)
{
    return title.replace("(", " ").replace(")", "");
}

unittest
{
    assert(titleOf("Machine body (melee)") == "Machine body  melee");
}
