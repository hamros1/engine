/// A line that is lost in the world: the game comes back by itself, as the same class, and says so meanwhile.
module engine.apps.studio.test.returning;

import engine.apps.studio.test.entrance : firstClass, sessionOf, tokenOf, Walk;
import engine.net : Packet;
import engine.protocol;
import engine.protocol.authmessages;
import std.conv : text;

/// In the world as the caster, though the server has them as a mage from last time.
private Walk inTheWorld()
{
    auto walk = new Walk(tokenOf(3));
    walk.answers(sessionOf(4));
    walk.tells(Welcome(1, 0, 20));
    walk.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
    walk.click(firstClass[0], firstClass[1]);
    walk.enter();
    assert(walk.heard!PlayCharacter.class_ == 9);
    comes(walk);
    return walk;
}

private void comes(Walk walk)
{
    EnterArea area = {map: 1, matchId: 1, rules: 77, you: 1, sendRate: 20};
    walk.tells(area);
    assert(walk.entrance.isOver);
}

/// The line is cut, and the program has seen it.
private void cut(Walk walk)
{
    walk.gate.close();
    walk.entrance.online.attend();
    walk.entrance.comeBack();
}

/// The line is good for so long, and the server is heard every second.
private void holds(Walk walk, uint seconds)
{
    foreach (n; 0 .. seconds)
    {
        walk.tells(Pong(n, 0, n));
        foreach (_; 0 .. 60)
            walk.entrance.online.attend();
    }
}

private bool waits(Walk walk)
{
    return !walk.entrance.isOver && walk.entrance.title == "Coming back" && walk.entrance.message == "The connection broke. The game is trying to come back by itself.";
}

private bool gaveUp(Walk walk)
{
    return walk.entrance.title == "No connection" && walk.entrance.message == "You have been disconnected from the server.";
}

unittest // Cut again at each step of the way back. The next try is a second later, and then they are there as the same class, without a key
{
    enum Cut { noAuth, resume, session, welcome, characters }
    foreach (at; Cut.min .. cast(Cut)(Cut.max + 1))
    {
        auto walk = inTheWorld;
        cut(walk);
        walk.authIsAway = at == Cut.noAuth;
        walk.step();
        assert(waits(walk), text(at));
        if (at == Cut.resume)
            walk.auth.close();
        if (at >= Cut.session)
        {
            assert(walk.asked!Resume.token == tokenOf(4));
            walk.answers(sessionOf(5));
            assert(walk.heard!PlayCharacter.class_ == 9 && waits(walk));
            if (at >= Cut.welcome)
                walk.tells(Welcome(1, 0, 20));
            if (at >= Cut.characters)
                walk.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
            assert(waits(walk), text(at));          // they are not asked who they are
            walk.gate.close();
        }
        walk.step();
        walk.step();
        assert(waits(walk), text(at, walk.entrance.title, walk.entrance.message));
        walk.authIsAway = false;
        walk.step(1);
        // the token of the last answer that was heard
        assert(walk.asked!Resume.token == tokenOf(at >= Cut.session ? 5 : 4), text(at));
        walk.answers(sessionOf(6));
        assert(walk.heard!PlayCharacter.class_ == 9 && walk.kept == tokenOf(6));
        walk.tells(Welcome(1, 0, 20));
        comes(walk);
        holds(walk, 31);
        cut(walk);                                  // and once more, from the beginning
        walk.step();
        assert(waits(walk) && walk.asked!Resume.token == tokenOf(6));
    }
}

unittest // Nobody there for 30 s: then the player is asked, and can try themselves
{
    auto walk = inTheWorld;
    cut(walk);
    walk.authIsAway = true;
    foreach (_; 0 .. 14)
    {
        walk.step(1);
        assert(waits(walk));
    }
    foreach (_; 0 .. 4)
        walk.step(1);
    assert(gaveUp(walk));                           // the sixth try, at 15 s, was the last
    walk.authIsAway = false;
    walk.step(60);
    assert(gaveUp(walk));                           // not by itself
    walk.enter();
    assert(walk.asked!Resume.token == tokenOf(4));

    // a server that takes the line and says nothing
    auto still = inTheWorld;
    cut(still);
    still.step();
    foreach (_; 0 .. 31)
    {
        assert(waits(still));
        still.step(1);
        if (gaveUp(still))
            break;
    }
    assert(gaveUp(still));
}

unittest // Whatever is not a lost line ends it: somebody else has the seat, the server closes or cannot save, auth or the gate says no, or they themselves leave
{
    foreach (reason; [GoodbyeReason.replaced, GoodbyeReason.closing, GoodbyeReason.noStorage, GoodbyeReason.tooFast, GoodbyeReason.badMessage])
        foreach (onTheWay; [false, true])
        {
            auto walk = inTheWorld;
            if (onTheWay)
            {
                cut(walk);
                walk.step();
                walk.answers(sessionOf(5));
                walk.tells(Goodbye(reason));
            }
            else
            {
                walk.tells(Goodbye(reason));
                walk.entrance.online.attend();
                walk.entrance.comeBack();
            }
            foreach (_; 0 .. 40)
                walk.step(1);
            assert(walk.entrance.title == "No connection" && !walk.entrance.online, text(reason, onTheWay));
        }

    // the server thought that nobody was there: that is a lost line
    auto silent = inTheWorld;
    silent.tells(Goodbye(GoodbyeReason.silent));
    silent.entrance.online.attend();
    silent.entrance.comeBack();
    silent.step();
    assert(waits(silent));

    auto forgotten = inTheWorld;
    cut(forgotten);
    forgotten.step();
    forgotten.answers(AuthAnswer(AuthResult.noSession));
    forgotten.step(5);
    assert(forgotten.entrance.title == "Log in");

    auto refused = inTheWorld;
    cut(refused);
    refused.step();
    refused.answers(sessionOf(5));
    refused.tells(Refused(RefusedReason.oldTicket));
    refused.step(5);
    assert(refused.entrance.title == "No connection" && refused.entrance.message.length);

    // the class is not to be had any more: they choose
    auto other = inTheWorld;
    cut(other);
    other.step();
    other.answers(sessionOf(5));
    const request = other.heard!PlayCharacter.request;
    other.tells(Welcome(1, 0, 20));
    other.tells(Characters([CharacterRow("Olaf", 8, 12, 0)]));
    other.tells(CharacterAnswer(request, CharacterResult.badClass));
    assert(other.entrance.title == "Olaf");
}

unittest // The line breaks each time they are back: six tries at 0, 1, 2, 4, 8 and 15 s, and then the player is asked
{
    auto walk = inTheWorld;
    cut(walk);
    size_t back;
    foreach (_; 0 .. 40)
    {
        walk.step(0.5);
        Packet packet;
        if (gaveUp(walk))
            break;
        assert(waits(walk));
        if (!walk.auth.receive(packet) || packet.op != opcodeOf!Resume)
            continue;
        back++;
        walk.answers(sessionOf(5));
        walk.tells(Welcome(1, 0, 20));
        comes(walk);
        cut(walk);
    }
    assert(gaveUp(walk) && back == 6, text(back));
}

unittest // The player stops it with the button. The Enter key does not: they may have been writing
{
    foreach (isAsking; [false, true])
    {
        auto walk = inTheWorld;
        cut(walk);
        walk.authIsAway = !isAsking;
        walk.step();
        walk.enter();
        assert(waits(walk));
        walk.press(1);                                 // the one button there
        assert(gaveUp(walk) && !walk.entrance.online);
        walk.step(5);
        assert(gaveUp(walk));
        walk.authIsAway = false;
        walk.enter();
        assert(walk.asked!Resume.token == tokenOf(4) && walk.entrance.title == "One moment");
    }
}
