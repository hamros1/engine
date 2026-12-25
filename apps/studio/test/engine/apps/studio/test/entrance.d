/// The way into the game: what each answer of auth and of the gate does to the screens, on the real rows.
module engine.apps.studio.test.entrance;

import engine.apps.studio.entering : oathsOf, offeredBy;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.client.entrance;
import engine.client.online : Online;
import engine.core.bytes : ByteWriter;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec4;
import engine.game.collision : CollisionMap;
import engine.game.defs : Tables;
import engine.game.rules : Rules;
import engine.net : Connection, memoryPair, NetChannel = Channel, Packet, ServerConnection;
import engine.protocol;
import engine.protocol.authmessages;
import engine.protocol.codec : decode;
import engine.ui.ui : Ui;
import std.algorithm : canFind;

private enum white = Vec4(1, 1, 1, 1), gold = Vec4(1, 0.8f, 0.2f, 1), grey = Vec4(0.5f, 0.5f, 0.5f, 1);

package final class Walk
{
    Entrance entrance;
    ServerConnection auth, gate;        /// the far ends of the newest lines
    const(ubyte)[] kept;
    bool authIsAway;
    private Ui ui;

    this(const(ubyte)[] token = null)
    {
        auto content = Content.named("../..", "free");
        const looks = content.load!LookTables;
        const rules = new Rules(content.load!Tables);
        ui = new Ui(looks.widgets, looks.textStyles, looks.colours);
        ui.resize(1600, 900, testFonts(looks));
        kept = token;
        Outside outside = {
            auth: () {
                if (authIsAway)
                    throw new Exception("nobody there");
                auto pair = memoryPair();
                auth = pair.server;
                return pair.client;
            },
            gate: (const Session session) {
                auto pair = memoryPair();
                gate = pair.server;
                return new Online(pair.client, session.ticket, rules, _ => CollisionMap.init);
            },
            keep: (const(ubyte)[] one) { kept = one.dup; },
            rules: 77,
        };
        entrance = new Entrance(ui, offeredBy(looks, rules), oathsOf(looks, rules), outside, token, [grey, gold], [white, gold]);
        entrance.draw(0);
    }

    void step(double seconds = 0.05)
    {
        entrance.step(seconds);
        entrance.draw(0);
    }

    void type(string text)
    {
        foreach (dchar letter; text)
        {
            InputEvent event = {kind: InputEvent.Kind.text, letter: letter};
            entrance.handle(event);
        }
    }

    void tab()
    {
        InputEvent event = {kind: InputEvent.Kind.keyDown, key: Key.tab};
        entrance.handle(event);
    }

    void enter()
    {
        type("\r");
        step();
    }

    void click(float x, float y)
    {
        InputEvent event = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: x, y: y};
        entrance.handle(event);
        step();
    }

    T asked(T)()
    {
        Packet packet;
        assert(auth.receive(packet) && packet.op == opcodeOf!T);
        return decode!T(packet.body_);
    }

    void answers(T)(const T message)
    {
        auth.send(NetChannel.reliable, opcodeOf!T, bodyOf(message));
        auth.flush();
        step();
    }

    void tells(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        gate.send(cast(NetChannel) info.channel, info.op, writer.bytes);
        gate.flush();
        step();
    }

    T heard(T)()
    {
        Packet packet;
        while (gate.receive(packet))
            if (packet.op == messageInfoFor!T.op)
                return decode!T(packet.body_);
        assert(false, T.stringof);
    }
}

/// Where the middle of these two buttons is. They are 404 units below the edge and 34 high, and 492 and 28.
package enum float tryAgain = (404 + 17) * unit, logOut = (492 + 14) * unit;

package ubyte[32] tokenOf(ubyte value)
{
    ubyte[32] token = value;
    return token;
}

package Session sessionOf(ubyte value)
{
    return Session(tokenOf(value), 0, "127.0.0.1:7400", [value]);
}

unittest // a new account by the code from the mail, a new character, and into the world
{
    auto walk = new Walk;
    assert(walk.entrance.title == "Log in");
    walk.click(800, 498);
    assert(walk.entrance.title == "New account");
    walk.type("erna@example.org");
    walk.tab();
    walk.type("a quite long password");
    walk.click(800, 392);                                           // Stay logged in
    walk.enter();
    assert(walk.asked!Register == Register("erna@example.org", "a quite long password"));
    walk.click(800, 498);
    assert(walk.entrance.title == "New account");                   // nothing is pressed while auth thinks
    walk.answers(AuthAnswer(AuthResult.codeSent));
    assert(walk.entrance.title == "Check your mail" && walk.entrance.message.canFind("erna@example.org"));
    walk.type("ABCD2345");
    walk.enter();
    assert(walk.asked!Confirm == Confirm("erna@example.org", "a quite long password", "ABCD2345", true));
    walk.answers(sessionOf(7));
    assert(walk.kept == tokenOf(7) && walk.heard!Hello.ticket == [7] && walk.entrance.title == "One moment");

    walk.tells(Welcome(1, 0, 20));
    assert(!walk.entrance.shownClass);
    walk.tells(Characters());
    assert(walk.entrance.title == "New character" && walk.entrance.shownClass);
    walk.type("er1na");
    walk.enter();
    assert(walk.entrance.message.canFind("only letters"));          // the server is not asked for that
    foreach (_; 0 .. 5)
        walk.type("\b");
    walk.type("eRNA");
    walk.enter();
    const made = walk.heard!CreateCharacter;
    assert(made.name == "Erna" && made.class_ == walk.entrance.shownClass.value);
    walk.tells(CharacterAnswer(made.request, CharacterResult.nameTaken));
    assert(walk.entrance.message.canFind("has that name"));
    walk.enter();
    const again = walk.heard!CreateCharacter;
    walk.tells(CharacterAnswer(again.request, CharacterResult.created));
    assert(walk.heard!PlayCharacter.class_ == made.class_ && !walk.entrance.isOver);
    EnterArea area = {map: 1, matchId: 1, rules: 77, you: 1, sendRate: 20};
    walk.tells(area);
    assert(walk.entrance.isOver && walk.entrance.online);
}

unittest // with a kept token it comes back by itself, as the class of last time, which can be changed; and logging out forgets it
{
    auto walk = new Walk(tokenOf(3));
    assert(walk.asked!Resume.token == tokenOf(3));
    walk.answers(sessionOf(4));
    assert(walk.kept == tokenOf(4));                                // the old one is good for nothing now
    walk.tells(Welcome(1, 0, 20));
    walk.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
    assert(walk.entrance.title == "Olaf" && walk.entrance.message == "12 matches played" && walk.entrance.shownClass.value == 8);
    // Its vow: none yet. Five rows of 30 units in a part of 150, 260 below the middle and 80 from the right edge
    assert(walk.entrance.vow.canFind("Swear a vow"));
    walk.click(1600 - 190 * 1.0546875, 450 + (260 - 75 + 15 + 3 * 30) * 1.0546875);
    assert(walk.heard!ChooseTalent.talent == 16);
    walk.tells(Characters([CharacterRow("Olaf", 8, 12, 16)]));
    assert(walk.entrance.vow.canFind("Blood Vow. Each lit button costs you 4% of your health") && walk.entrance.title == "Olaf" && walk.entrance.shownClass.value == 8);
    walk.click(158, 253);                                           // the first in the list, by title: Curse user (caster)
    assert(walk.entrance.shownClass.value == 9);
    walk.enter();
    assert(walk.heard!PlayCharacter.class_ == 9);
    walk.click(1420, 498);                                          // not while that is on its way
    assert(walk.entrance.title == "Olaf");
    walk.tells(CharacterAnswer(1, CharacterResult.badClass));
    assert(walk.entrance.message.canFind("cannot play that class"));
    walk.click(1420, 498);
    assert(walk.asked!Logout.token == tokenOf(4) && !walk.kept.length);
    walk.answers(AuthAnswer(AuthResult.loggedOut));
    assert(walk.entrance.title == "Log in");
}

unittest // from the world back: by logging out to the characters, and without a password when the server is gone or somebody else came
{
    auto walk = new Walk(tokenOf(3));
    void enterWorld(ubyte token)
    {
        walk.answers(sessionOf(token));
        walk.tells(Welcome(1, 0, 20));
        walk.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
        assert(walk.entrance.title == "Olaf");
        walk.enter();
        EnterArea area = {map: 1, matchId: 1, rules: 77, you: 1, sendRate: 20};
        walk.tells(area);
        assert(walk.entrance.isOver);
    }
    assert(walk.asked!Resume.token == tokenOf(3));
    enterWorld(4);
    walk.entrance.comeBack();
    assert(walk.heard!Goodbye.reason == GoodbyeReason.leaving && !walk.entrance.isOver && walk.entrance.title == "One moment");
    assert(walk.asked!Resume.token == tokenOf(4) && walk.kept == tokenOf(4));           // it is not forgotten, as by leaving there

    enterWorld(5);
    walk.tells(Goodbye(GoodbyeReason.replaced));
    walk.entrance.online.attend();
    walk.entrance.comeBack();
    walk.step();
    assert(walk.entrance.title == "No connection" && walk.entrance.message == "Somebody else has logged in with this account.");
    walk.enter();
    assert(walk.asked!Resume.token == tokenOf(5));

    walk.answers(sessionOf(6));
    walk.gate.close();                                              // before the world nobody is brought back
    walk.step();
    assert(walk.entrance.title == "No connection" && walk.entrance.message == "You have been disconnected from the server.");

    walk.enter();
    enterWorld(7);
    walk.tells(Goodbye(GoodbyeReason.closing));
    walk.entrance.online.attend();
    walk.entrance.comeBack();
    walk.step();
    assert(walk.entrance.message == "The server is closing. Try again soon.");

    // logged out, and auth is away: one can try again. Then it has forgotten the token: one can log in
    walk.enter();
    enterWorld(8);
    walk.authIsAway = true;
    walk.entrance.comeBack();
    walk.step();
    assert(walk.entrance.title == "No connection" && walk.entrance.message.canFind("does not answer"));
    walk.authIsAway = false;
    walk.enter();
    assert(walk.asked!Resume.token == tokenOf(8));
    walk.answers(AuthAnswer(AuthResult.noSession));
    assert(walk.entrance.title == "Log in");
    walk.type("a@b.c");
    walk.enter();
    walk.step();
    assert(walk.entrance.title == "One moment" || walk.entrance.message == "");
}

unittest // auth is not there, is slow, says no, or has forgotten the token
{
    auto walk = new Walk;
    walk.authIsAway = true;
    walk.type("a@b.c");
    walk.enter();
    walk.step();
    assert(walk.entrance.title == "Log in" && walk.entrance.message.canFind("does not answer"));
    walk.authIsAway = false;
    walk.enter();
    walk.step(7.9);
    assert(walk.entrance.message == "");
    walk.step(0.2);                                                 // 8.1 of the 8 seconds
    assert(walk.entrance.message.canFind("does not answer"));
    walk.enter();
    walk.answers(AuthAnswer(AuthResult.wrongLogin));
    assert(walk.entrance.message == "Wrong e-mail or password.");
    walk.enter();
    walk.answers(AuthAnswer(AuthResult.wait, 90_000));
    assert(walk.entrance.message == "Try again in 90 seconds.");
    walk.enter();
    walk.answers(AuthAnswer(AuthResult.wait, 600_001));             // 601 seconds are more than ten minutes
    assert(walk.entrance.message == "Try again in 11 minutes.");

    auto back = new Walk(tokenOf(5));
    back.answers(AuthAnswer(AuthResult.noStorage));
    assert(back.entrance.title == "No connection" && back.kept == tokenOf(5));     // it may still be good
    back.enter();
    back.answers(AuthAnswer(AuthResult.noSession));
    assert(back.entrance.title == "Log in" && !back.kept.length && back.entrance.message.canFind("log in again"));
}

unittest // a forgotten password; without the tick nothing is kept; and a gate that refuses
{
    auto walk = new Walk;
    walk.click(800, 533);
    walk.type("erna@example.org");
    walk.enter();
    assert(walk.asked!Forgot.email == "erna@example.org");
    walk.answers(AuthAnswer(AuthResult.codeSent));
    assert(walk.entrance.title == "New password");
    walk.type("ABCD2345");
    walk.tab();
    walk.type("another long password");
    walk.enter();
    const asked = walk.asked!SetPassword;
    assert(asked.code == "ABCD2345" && asked.password == "another long password" && !asked.stays);
    walk.answers(sessionOf(9));
    assert(!walk.kept.length);
    walk.tells(Refused(RefusedReason.oldTicket));
    assert(walk.entrance.title == "No connection" && walk.entrance.message.canFind("took too long") && !walk.entrance.online);
    walk.enter();
    assert(walk.asked!Resume.token == tokenOf(9));                  // for a new ticket
}

unittest // a server that plays by other rows than this program: it says so, leaves, and never shows the place
{
    foreach (uint rules; [77, 78])
    {
        auto walk = new Walk(tokenOf(3));
        walk.answers(sessionOf(4));
        walk.tells(Welcome(1, 0, 20));
        walk.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
        walk.enter();
        EnterArea area = {map: 1, matchId: 1, rules: rules, you: 1, sendRate: 20};
        walk.tells(area);
        assert(walk.entrance.isOver == (rules == 77));
        if (rules == 77)
            continue;
        assert(walk.entrance.title == "Your game is too old" && walk.entrance.message == "This server plays by other rules. You need the newest game.");
        assert(walk.heard!Goodbye.reason == GoodbyeReason.leaving && !walk.entrance.online);
        assert(walk.asked!Resume.token == tokenOf(3));                  // that was at the beginning
        Packet more;
        walk.enter();
        walk.click(800, tryAgain);
        assert(!walk.auth.receive(more) && walk.entrance.title == "Your game is too old");          // to try again would not help
        walk.click(800, logOut);
        assert(walk.asked!Logout.token == tokenOf(4));
    }
}
