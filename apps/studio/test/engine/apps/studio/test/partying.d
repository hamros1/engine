/// Two windows become a party with real keys and clicks, in the village where strangers stand too, over a good line and a bad one.
module engine.apps.studio.test.partying;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.yard : click, seek, Yard;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Vec3;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.conv : text;
import std.math : abs;

/// A strip of 470 by 88 units, 72 below the top. Its buttons are 110 by 26, 64 to each side and 18 above its lower edge.
private void answers(Talkers t, size_t who, bool yes)
{
    foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
    {
        InputEvent event = {kind: kind, button: MouseButton.left, x: 800 + (yes ? -64 : 64) * unit, y: (132 + 88 - 18 - 13) * unit};
        t.pair.windows[who].handle(event);
    }
    t.run(60);
}

/// Two against two for practice, or no more if they look already.
private void seeks(Talkers t, size_t who)
{
    if (t.pair.windows[who].screen.seek.on)
        click(t.pair, who, 800, (18 + 22) * unit);
    else
        seek(t.pair, who, 1);
    t.run(60);
}

unittest // Asked, a no, and a yes. Each has the other's frame, F2 chooses them, and words for the party reach both. Together they look for a match.
{
    foreach (slow; [false, true])
    {
        auto t = new Talkers(slow, Yard.lived);
        auto screen(size_t who) { return t.pair.windows[who].screen; }
        t.tap(0, Key.f2);
        t.run(2);
        assert(!t.pair.windows[0].play.targeting.target);       // everybody there is on one side, but nobody is a friend yet
        t.writes(0, "/p hallå?");
        assert(t.reads(0, "You aren't in a party."), text(t.chat(0).all));

        t.writes(0, "/invite second");
        assert(t.reads(0, "You have invited Second to join your group.") && screen(1).question.words == "First invites you to a group.", text(slow, t.chat(0).all, screen(1).question));
        assert(screen(1).question.left > 0.9f && screen(1).question.left < 1);
        t.answers(1, false);
        assert(!screen(1).question.words.length && t.reads(0, "Second declines your group invitation.") && !screen(0).friends.length);
        t.run(10 * 60);
        t.writes(0, "/inv Second");
        t.answers(1, true);
        assert(t.reads(0, "Second joins the party."), text(t.chat(0).all));
        foreach (i, name; ["Second", "First"])
        {
            const friends = screen(i).friends;
            assert(screen(i).player.leads == (i == 0) && friends[0].leads == (i == 1), "who wears the crown");
            assert(friends.length == 1 && friends[0].name == name && !friends[0].elsewhere && friends[0].health == friends[0].maxHealth, text(friends));
            t.tap(i, Key.f2);
            t.run(2);
            assert(t.pair.windows[i].play.targeting.target.value == friends[0].unit);
        }

        t.writes(1, "/p hej");
        assert(t.reads(0, "[Party] Second: hej") && t.reads(1, "[Party] Second: hej"));
        t.seeks(1);
        assert(t.reads(1, "You are not the party leader.") && !screen(1).seek.on);
        t.seeks(0);
        assert(screen(0).seek.on && screen(1).seek.on && screen(1).seek.together == 2);
        t.seeks(1);
        assert(!screen(0).seek.on && !screen(1).seek.on && t.reads(0, "Your party no longer looks for a match.") && !t.reads(1, "Your party no longer looks for a match."));

        // whoever loses the line is away, and still in the party
        t.pair.connections[1].close();
        t.run(60);
        const away = screen(0).friends;
        assert(away.length == 1 && away[0].elsewhere && away[0].powerLabel == "Offline" && !away[0].unit);
        t.pair.reconnect(1);
        t.fit(1);
        t.run(120);
        assert(screen(0).friends.length == 1 && !screen(0).friends[0].elsewhere && screen(1).friends.length == 1);
        assert(away[0].healthColour.w == 1 && away[0].healthColour == screen(0).friends[0].healthColour, "the colour of their class, near and far");

        t.writes(1, "/leave");
        assert(!screen(0).player.leads && !screen(1).player.leads);
        assert(t.reads(0, "Second leaves the party.") && t.reads(0, "Your group has been disbanded.") && !screen(0).friends.length && !screen(1).friends.length);
    }
}
