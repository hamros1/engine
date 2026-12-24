/// The screens of the entrance: which parts each one shows and what stands on it. Its words are rows.
module engine.client.entrance.screens;

import engine.client.entrance.form : Form;
import engine.core.math : Vec4;
import engine.game.defs : ClassId, TalentId;
import engine.protocol.authmessages : mostEmailBytes;
import engine.protocol.messages : CharacterRow;
import engine.protocol.names : longestName;
import engine.scene.flat : DrawList;
import engine.ui.ui : Ui, WidgetId;
import std.array : replace;
import std.conv : text;

/// A class that can be chosen.
struct Offered
{
    ClassId class_;
    string title;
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

package final class Screens
{
    private Ui ui;
    Form form;
    const Offered[] offered;
    const Oath[] oaths;
    size_t chosen;                      /// of those offered
    private const Vec4[2] lineColours, labelColours;
    private WidgetId words;
    private At at_;

    this(Ui ui, const Offered[] offered, const Oath[] oaths, const Vec4[2] lineColours, const Vec4[2] labelColours)
    {
        this.ui = ui;
        this.offered = offered;
        this.oaths = oaths;
        this.lineColours = lineColours;
        this.labelColours = labelColours;
        words = ui.create("entranceWords");
        form = new Form(ui);
        form.addLine("code", 8);                // in the order in which they stand
        form.addLine("email", mostEmailBytes);
        form.addLine("password", 128, true);
        form.addLine("name", longestName);
        foreach (name; ["stays", "enter", "register", "forgot", "back", "logout", "play", "leave"])
            form.addButton(name);
        foreach (i, ref one; offered)
            form.addRow("classes", text("class", i), i, one.title);
        foreach (i, ref one; oaths)
            form.addRow("vows", text("vow", i), i, one.title);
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
        form.dark(at != At.character);
    }

    /// Under the title, by its name in the rows.
    void say(string word, string email = "")
    {
        form.say("message", word.length ? wordsOf(word).replace("{email}", email) : "");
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
            form.mark(text("class", i), i == chosen, labelColours);
        showVow(characters);
        form.draw(seconds, lineColours);
        return ui.draw();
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
                form.mark(text("vow", i), isSworn, labelColours);
                if (isSworn)
                    line = one.title ~ ". " ~ one.text;
            }
        }
        form.say("vow", line);
    }
}
