/// From the start of the game to the world: who the player is, by auth, and as whom they play, by the gate. After WoW's AccountLogin and CharacterSelect.
module engine.client.entrance;

import engine.client.entrance.caller;
import engine.client.entrance.returning : Returning;
public import engine.client.entrance.screens : Offered;
import engine.client.entrance.screens : At, Screens;
import engine.client.online : Online;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.defs : ClassId;
import engine.net : Connection, LinkFault;
import engine.protocol.authmessages;
import engine.protocol.messages : CharacterResult, CharacterRow, GoodbyeReason, RefusedReason;
import engine.protocol.names : faultOf, NameFault, tidyName;
import engine.scene.flat : DrawList;
import engine.ui.ui : Ui;
import std.conv : text;

/// What the entrance needs of the program around it.
struct Outside
{
    Connection delegate() auth;                         /// a new line to auth. May throw
    Online delegate(const Session session) gate;        /// logs in there with the ticket. May throw
    void delegate(const(ubyte)[] token) keep;           /// for the next start of the game. Empty: forget it
    uint rules;                                         /// the number of the rows that this program plays by
}

final class Entrance
{
    private Screens screens;
    private Caller caller;
    private Outside outside;
    private At asked;                   /// the screen from which auth was asked
    private bool stays;                 /// the tick
    private bool leaves;                /// the token goes, whatever auth says
    private const(ubyte)[] token;
    private Online online_;
    private Returning returning;
    private double left = 0;            /// time that did not fill a step yet
    private bool isListed;
    private uint request;               /// to the gate, not answered yet
    private bool makes;                 /// that one is for a new character

    /// With a token it comes back at once.
    this(Ui ui, const Offered[] offered, Outside outside, const(ubyte)[] token)
    in (offered.length && (!token.length || token.length == 32))
    {
        this.outside = outside;
        this.token = token;
        caller = new Caller(outside.auth);
        screens = new Screens(ui, offered);
        stays = token.length > 0;
        if (token.length)
            resume();
        else
            go(At.login);
    }

    /// Whose body stands there, if one does.
    ClassId shownClass() const
    {
        return screens.at == At.character ? screens.offered[screens.chosen].class_ : ClassId.init;
    }

    /// That of its class.
    Vec3 shownColour() const
    {
        const colour = screens.offered[screens.chosen].colour;
        return Vec3(colour.x, colour.y, colour.z);
    }

    /// The server has put them somewhere, so this is over.
    bool isOver() const
    {
        return online_ && online_.hasArea;
    }

    /// What stands at the top.
    string title()
    {
        return screens.form.said("title");
    }

    /// What stands below it.
    string message()
    {
        return screens.form.said("message");
    }

    /// What stands under the body: what the class does.
    string does()
    {
        return screens.form.said("classSays");
    }

    Online online()
    {
        return online_;
    }

    void handle(const InputEvent event)
    {
        if (event.kind == InputEvent.Kind.keyDown && (event.key == Key.up || event.key == Key.down) && screens.at == At.character)
            screens.walk(event.key == Key.up ? -1 : 1);
        else
            screens.form.handle(event);
    }

    void close()
    {
        caller.close();
        if (online_)
            online_.close();
        online_ = null;
    }

    /// From the world back to here. Either the line is gone, and it tries to come back by itself, or the player logs out: as in WoW, to the characters, and without the password.
    void comeBack()
    in (online_)
    {
        if (online_.stopped.length)
        {
            lose(null, true);
            return;
        }
        returning.stop();
        online_.close();
        online_ = null;
        request = 0;            // whoever is let in hears no answer, only where they are
        makes = false;
        resume();
    }

    /// In every picture, with the seconds since the last one.
    void step(double seconds)
    {
        const pressed = screens.form.take();
        if (returning.isOn && pressed.button.length)    // the only one there. The Enter key does not count: they may still have been writing
            return giveUp();
        const heard = caller.step(seconds);
        if (heard.kind != Heard.Kind.nothing)
            hear(heard);
        if (returning.isDue(seconds))
            resume();
        else if (returning.isTooLate)
            giveUp();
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
        return screens.draw(seconds, stays);
    }

    /// Whom the account has, as the gate said.
    private const(CharacterRow)[] characters() const
    {
        return online_ ? online_.client.characters : null;
    }

    private void go(At where)
    {
        screens.go(where, characters);
    }

    /// While something is on its way.
    private void wait()
    {
        go(returning.isOn ? At.returns : At.waits);
        if (returning.isOn)
            screens.say("returns");
    }

    private void press(string button)
    {
        import std.algorithm : startsWith;
        import std.conv : to;

        if (button.startsWith("class"))
        {
            screens.chosen = button["class".length .. $].to!size_t;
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
        const email = screens.form.text("email"), password = screens.form.text("password"), code = screens.form.text("code");
        final switch (screens.at)
        {
        case At.waits, At.returns, At.old:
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
            const class_ = screens.offered[screens.chosen].class_;
            if (characters.length)
            {
                request = online_.enter(class_);
                break;
            }
            const name = tidyName(screens.form.text("name"));
            const fault = faultOf(name);
            if (fault != NameFault.none)
            {
                screens.say(text(fault));
                break;
            }
            makes = true;
            request = online_.create(name, class_);
            break;
        }
    }

    private void ask(T)(const T message)
    {
        asked = screens.at;
        screens.say("");
        caller.ask(message);
    }

    private void resume()
    {
        wait();
        ask(Resume(token[0 .. 32]));
        wait();                 // asking has wiped the words
    }

    private void giveUp()
    {
        returning.stop();
        close();
        request = 0;
        go(At.lost);
        screens.say("cut");
    }

    private void logout()
    {
        if (!token.length)          // nobody has logged in yet
            return go(At.login);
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
            if (heard.fault != LinkFault.none)
                return cannotEver(heard.fault);
            if (returning.isOn)
                return returning.lost();
            if (asked == At.waits)
                go(At.lost);
            screens.say("noLine");
            break;
        case Heard.Kind.answer:
            answered(heard.answer);
            break;
        case Heard.Kind.session:
            begin(heard.session);
            break;
        }
    }

    /// To try again would not help. What the player has written stays where it is, unless only a newer game helps.
    private void cannotEver(LinkFault fault)
    {
        returning.stop();
        if (fault == LinkFault.otherVersion)
            go(At.old);
        else if (asked == At.waits || asked == At.returns)
            go(At.lost);
        screens.say(wordOf(fault));
    }

    private static string wordOf(LinkFault fault)
    {
        return fault == LinkFault.otherVersion ? text(RefusedReason.wrongProtocol) : fault == LinkFault.otherServer ? "otherServer" : null;
    }

    private void answered(const AuthAnswer answer)
    {
        const result = text(answer.result);
        returning.stop();
        if (answer.result == AuthResult.codeSent)
        {
            screens.form.set("code", "");
            if (asked == At.forgot)
                screens.form.set("password", "");
            go(asked == At.forgot ? At.newPassword : At.code);
        }
        else if (answer.result == AuthResult.noSession)
        {
            outside.keep(null);
            token = null;
            go(At.login);
        }
        else if (asked == At.waits || asked == At.returns)
            go(At.lost);
        screens.answer(result, answer.result == AuthResult.wait, answer.waitMs);
    }

    private void begin(const Session session)
    {
        token = session.token.dup;
        outside.keep(stays ? token : null);
        screens.form.set("password", "");
        screens.form.set("code", "");
        isListed = false;
        request = 0;
        wait();
        try
        {
            online_ = outside.gate(session);
            if (returning.isOn)
                request = online_.enter(screens.offered[screens.chosen].class_);        // as whom they were there
        }
        catch (Exception)
        {
            if (returning.isOn)
                return returning.lost();
            go(At.lost);
            screens.say("noGate");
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
        if (online_.hasArea && client.world.area.rules != outside.rules)
            return lose("otherRules");              // whatever this program works out by itself would be wrong
        if (isOver)
            returning.arrived();
        else if (request && client.choice.request == request)
            returning.stop();                       // the server says why not
        if (client.isListed && !isListed && !returning.isOn)
        {
            isListed = true;
            if (client.characters.length)
                foreach (i, ref one; screens.offered)
                    if (one.class_.value == client.characters[0].class_)
                        screens.chosen = i;
            go(At.character);
        }
        if (!request || client.choice.request != request)
            return;
        request = 0;
        const isMade = makes && client.choice.result == CharacterResult.created;
        makes = false;
        if (isMade)
            request = online_.enter(screens.offered[screens.chosen].class_);        // straight into the world
        else
            screens.say(text(client.choice.result));
    }

    /// The line to the gate is gone, and the screen says why. WasThere: they were in the world, of which nothing is left after a goodbye.
    private void lose(string fault = null, bool wasThere = false)
    {
        const refused = online_.client.refusal.reason, goodbye = online_.client.goodbye.reason;
        const never = online_.line.fault;
        const why = fault.length ? fault : never != LinkFault.none ? wordOf(never) : refused ? text(cast(RefusedReason) refused)
            : goodbye == GoodbyeReason.noStorage || goodbye == GoodbyeReason.replaced || goodbye == GoodbyeReason.closing ? text(goodbye) : "cut";
        if (why == "cut" && (wasThere || returning.isOn) && goodbye != GoodbyeReason.tooFast && goodbye != GoodbyeReason.badMessage)
            returning.lost(online_.client.heldFor);
        else
            returning.stop();
        online_.close();
        online_ = null;
        request = 0;
        makes = false;
        if (returning.isOn)
            return wait();
        go(why == "otherRules" || never == LinkFault.otherVersion || refused == RefusedReason.wrongProtocol ? At.old : At.lost);
        screens.say(why);
    }
}
