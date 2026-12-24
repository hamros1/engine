/// From the start of the game to the world: who the player is, by auth, and as whom they play, by the gate. After WoW's AccountLogin and CharacterSelect.
module engine.client.entrance;

import engine.client.entrance.caller;
import engine.client.entrance.form;
import engine.client.online : Online;
import engine.core.input : InputEvent;
import engine.core.math : Vec4;
import engine.core.time : ticksPerSecond;
import engine.game.defs : ClassId, TalentId;
import engine.net : Connection;
import engine.protocol.authmessages;
import engine.protocol.messages : CharacterResult, GoodbyeReason, RefusedReason;
import engine.protocol.names : faultOf, longestName, NameFault, tidyName;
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

/// What the entrance needs of the program around it.
struct Outside
{
    Connection delegate() auth;                         /// a new line to auth. May throw
    Online delegate(const Session session) gate;        /// logs in there with the ticket. May throw
    void delegate(const(ubyte)[] token) keep;           /// for the next start of the game. Empty: forget it
}

final class Entrance
{
    private enum At { waits, login, register, code, forgot, newPassword, lost, character }

    /// What each screen shows. A character's classes and name come beside it.
    private static immutable string[][At.max + 1] parts = [
        At.waits: [],
        At.login: ["email", "password", "stays", "enter", "register", "forgot"],
        At.register: ["email", "password", "stays", "enter", "back"],
        At.code: ["code", "enter", "back"],
        At.forgot: ["email", "enter", "back"],
        At.newPassword: ["code", "password", "stays", "enter", "back"],
        At.lost: ["enter", "logout"],
        At.character: ["play", "leave"],
    ];

    private Ui ui;
    private Form form;
    private Caller caller;
    private Outside outside;
    private const Offered[] offered;
    private const Oath[] oaths;
    private const Vec4[2] lineColours, labelColours;
    private WidgetId words;
    private At at;
    private At asked;                   /// the screen from which auth was asked
    private bool stays;                 /// the tick
    private bool leaves;                /// the token goes, whatever auth says
    private const(ubyte)[] token;
    private Online online_;
    private double left = 0;            /// time that did not fill a step yet
    private bool isListed;
    private uint request;               /// to the gate, not answered yet
    private bool makes;                 /// that one is for a new character
    private size_t chosen;

    /// Colours are of the edge of a line and of the one that has the keyboard, and of the words on a button and on one that is chosen. With a token it
    /// comes back at once.
    this(Ui ui, const Offered[] offered, const Oath[] oaths, Outside outside, const(ubyte)[] token, const Vec4[2] lineColours, const Vec4[2] labelColours)
    in (offered.length && (!token.length || token.length == 32))
    {
        this.ui = ui;
        this.offered = offered;
        this.oaths = oaths;
        this.outside = outside;
        this.token = token;
        this.lineColours = lineColours;
        this.labelColours = labelColours;
        caller = new Caller(outside.auth);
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
        stays = token.length > 0;
        if (token.length)
            resume();
        else
            go(At.login);
    }

    /// Whose body stands there, if one does.
    ClassId shownClass() const
    {
        return at == At.character ? offered[chosen].class_ : ClassId.init;
    }

    /// The server has put them somewhere, so this is over.
    bool isOver() const
    {
        return online_ && online_.hasArea;
    }

    /// What stands at the top.
    string title()
    {
        return form.said("title");
    }

    /// What stands below it.
    string message()
    {
        return form.said("message");
    }

    /// The vow of the character, or that it has none.
    string vow()
    {
        return form.said("vow");
    }

    Online online()
    {
        return online_;
    }

    void handle(const InputEvent event)
    {
        form.handle(event);
    }

    void close()
    {
        caller.close();
        if (online_)
            online_.close();
        online_ = null;
    }

    /// From the world back to here. Either the server is gone, or the player logs out: as in WoW, to the characters, and without the password.
    void comeBack()
    in (online_)
    {
        if (online_.stopped.length)
        {
            lose();
            return;
        }
        online_.close();
        online_ = null;
        request = 0;            // whoever is let in hears no answer, only where they are
        makes = false;
        resume();
    }

    /// In every picture, with the seconds since the last one.
    void step(double seconds)
    {
        const pressed = form.take();
        const heard = caller.step(seconds);
        if (heard.kind != Heard.Kind.nothing)
            hear(heard);
        left += seconds;
        for (; left >= 1.0 / ticksPerSecond; left -= 1.0 / ticksPerSecond)
            if (online_ && !isOver)
                attend();
        if (caller.isWaiting || request || isOver)
            return;
        if (pressed.button.length)
            press(pressed.button);
        else if (pressed.enter)
            enter();
    }

    DrawList draw(float seconds)
    {
        form.rename("stays", wordsOf(stays ? "staysOn" : "staysOff"));
        foreach (i; 0 .. offered.length)
            form.mark(text("class", i), i == chosen, labelColours);
        showVow();
        form.draw(seconds, lineColours);
        return ui.draw();
    }

    /// The one that the character has, as the server says, and what it does.
    private void showVow()
    {
        string line;
        if (at == At.character && online_.client.characters.length)
        {
            line = wordsOf("noVow");
            foreach (i, ref one; oaths)
            {
                const isSworn = one.id.value == online_.client.characters[0].vow;
                form.mark(text("vow", i), isSworn, labelColours);
                if (isSworn)
                    line = one.title ~ ". " ~ one.text;
            }
        }
        form.say("vow", line);
    }

    private void press(string button)
    {
        import std.algorithm : startsWith;
        import std.conv : to;

        if (button.startsWith("class"))
        {
            chosen = button["class".length .. $].to!size_t;
            return;
        }
        if (button.startsWith("vow"))
        {
            online_.swear(oaths[button["vow".length .. $].to!size_t].id);
            return;
        }
        switch (button)
        {
        case "stays":
            stays = !stays;
            break;
        case "register":
            go(At.register);
            break;
        case "forgot":
            go(At.forgot);
            break;
        case "back":
            go(At.login);
            break;
        case "logout", "leave":
            logout();
            break;
        case "enter", "play":
            enter();
            break;
        default:
            assert(false, button);
        }
    }

    private void enter()
    {
        const email = form.text("email"), password = form.text("password"), code = form.text("code");
        final switch (at)
        {
        case At.waits:
            break;
        case At.login:
            ask(Login(email, password, stays));
            break;
        case At.register:
            ask(Register(email, password));
            break;
        case At.code:
            ask(Confirm(email, password, code, stays));
            break;
        case At.forgot:
            ask(Forgot(email));
            break;
        case At.newPassword:
            ask(SetPassword(email, password, code, stays));
            break;
        case At.lost:
            resume();
            break;
        case At.character:
            const class_ = offered[chosen].class_;
            if (online_.client.characters.length)
            {
                request = online_.enter(class_);
                break;
            }
            const name = tidyName(form.text("name"));
            const fault = faultOf(name);
            if (fault != NameFault.none)
            {
                say(text(fault));
                break;
            }
            makes = true;
            request = online_.create(name, class_);
            break;
        }
    }

    private void ask(T)(const T message)
    {
        asked = at;
        say("");
        caller.ask(message);
    }

    private void resume()
    {
        go(At.waits);
        ask(Resume(token[0 .. 32]));
    }

    private void logout()
    {
        if (online_)
            online_.close();
        online_ = null;
        go(At.waits);
        leaves = true;
        outside.keep(null);
        ask(Logout(token[0 .. 32]));
        token = null;
    }

    private void hear(const Heard heard)
    {
        if (leaves)
        {
            leaves = false;         // whether auth heard it or not
            go(At.login);
            return;
        }
        final switch (heard.kind)
        {
        case Heard.Kind.nothing:
            break;
        case Heard.Kind.noLine:
            if (asked == At.waits)
                go(At.lost);
            say("noLine");
            break;
        case Heard.Kind.answer:
            answered(heard.answer);
            break;
        case Heard.Kind.session:
            begin(heard.session);
            break;
        }
    }

    private void answered(const AuthAnswer answer)
    {
        const result = text(answer.result);
        if (answer.result == AuthResult.codeSent)
        {
            form.set("code", "");
            if (asked == At.forgot)
                form.set("password", "");
            go(asked == At.forgot ? At.newPassword : At.code);
        }
        else if (answer.result == AuthResult.noSession)
        {
            outside.keep(null);
            token = null;
            go(At.login);
        }
        else if (asked == At.waits)
            go(At.lost);
        say(result, form.text("email"));
        if (answer.waitMs)
            form.say("message", answer.result == AuthResult.wait ? untilOf(answer.waitMs) : wordsOf(result) ~ " " ~ untilOf(answer.waitMs));
    }

    private string untilOf(uint waitMs)
    {
        const seconds = (waitMs + 999) / 1000;
        if (seconds > 7200)
            return wordsOf("waitHours").replace("{number}", text((seconds + 3599) / 3600));
        return seconds < 120 ? wordsOf("waitSeconds").replace("{number}", text(seconds)) : wordsOf("waitMinutes").replace("{number}", text((seconds + 59) / 60));
    }

    private void begin(const Session session)
    {
        token = session.token.dup;
        outside.keep(stays ? token : null);
        form.set("password", "");
        form.set("code", "");
        isListed = false;
        request = 0;
        go(At.waits);
        try
            online_ = outside.gate(session);
        catch (Exception)
        {
            go(At.lost);
            say("noGate");
        }
    }

    private void attend()
    {
        online_.attend();
        const client = &online_.client;
        if (online_.stopped.length)
        {
            lose();
            return;
        }
        if (client.isListed && !isListed)
        {
            isListed = true;
            if (client.characters.length)
                foreach (i, ref one; offered)
                    if (one.class_.value == client.characters[0].class_)
                        chosen = i;
            go(At.character);
        }
        if (!request || client.choice.request != request)
            return;
        request = 0;
        const isMade = makes && client.choice.result == CharacterResult.created;
        makes = false;
        if (isMade)
            request = online_.enter(offered[chosen].class_);        // straight into the world
        else
            say(text(client.choice.result));
    }

    /// The line to the gate is gone, and the screen says why.
    private void lose()
    {
        const refused = online_.client.refusal.reason, goodbye = online_.client.goodbye.reason;
        const why = refused ? text(cast(RefusedReason) refused)
            : goodbye == GoodbyeReason.noStorage || goodbye == GoodbyeReason.replaced || goodbye == GoodbyeReason.closing ? text(goodbye) : "cut";
        online_ = null;
        request = 0;
        makes = false;
        go(At.lost);
        say(why);
    }

    private void go(At where)
    {
        at = where;
        const has = at == At.character && online_.client.characters.length > 0;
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
        form.say("title", has ? online_.client.characters[0].name : wordsOf(which ~ "Title"));
        form.rename(at == At.character ? "play" : "enter", wordsOf(which ~ "Enter"));
        form.say("message", has ? wordsOf("played").replace("{number}", text(online_.client.characters[0].played)) : "");
        form.dark(at != At.character);
    }

    private void say(string word, string email = "")
    {
        form.say("message", word.length ? wordsOf(word).replace("{email}", email) : "");
    }

    /// They are in the rows, as parts of a screen that is never shown.
    private string wordsOf(string name)
    {
        return ui.has(words, name) ? ui[ui.part(words, name)].text.idup : "";
    }
}
