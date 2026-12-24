/// What one does with others where there is nothing to win: looking for a match, speaking to somebody, and whose names one reads.
module engine.client.social;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.game.people : mayTalk, TalkId;
import engine.game.space : distance;
import engine.game.unit : UnitId;
import engine.protocol.messages : SeekMatch;
import engine.protocol.social : SocialNotice, Spoken;
import wire = engine.protocol.messages;
import engine.uimodel.views : NameView, TalkView;
import std.sumtype : match;

package final class Social
{
    private Online online;
    bool seeks;                     /// the player looks for a match

    this(Online online)
    {
        this.online = online;
    }

    /// Whether one can look for a match here.
    bool maySeek() const
    {
        return online.playing && !online.client.world.hasMatch;
    }

    void seek(bool on)
    in (maySeek)
    {
        seeks = on;
        online.send(SeekMatch(on));
    }

    /// To somebody whom nobody plays. The order is that of the client's HandleOnRightClick: first the distance, then the question.
    void speak(Play play, UnitId target)
    {
        const number = online.view.number(target);
        if (!number || online.client.world.units[number].kind != wire.UnitKind.creature || !play.world.unit(play.own).alive)
            return;
        if (mayTalk(play.world, play.world.unit(play.own), play.world.unit(target)))
            online.send(wire.Talk(number));
        else
            play.presentation.hud.error("You are too far away");
    }

    /// Shows what others said, and sends what the player wrote. It waits while they are on their way to another place.
    void converse(Play play)
    {
        import engine.client.chat.bubbles : bubbleYards;
        import engine.client.chat.writing : NoCommand;

        auto windows = &play.presentation.hud.windows;
        auto client = &online.client;
        windows.chat.isThere = true;
        foreach (ref one; client.said)
            one.match!(
                (const Spoken spoken) {
                    windows.chat.add(spoken);
                    const who = online.view.local(spoken.unit);
                    if (who && distance(play.world.unit(play.own), play.world.unit(who)) <= bubbleYards)
                        windows.bubbles.add(who.value, spoken.words, spoken.kind, who == play.own);
                },
                (const SocialNotice notice) { windows.chat.add(notice); });
        client.said = null;
        if (client.isOthersNew)
            windows.people.set(client.others);
        client.isOthersNew = false;
        foreach (ref one; windows.chat.take)
            one.match!((const NoCommand _) {}, (const ref message) { online.send(message); });
    }

    /// Until the player closes it, goes away or dies, or whoever spoke does.
    TalkView talkOf(Play play)
    {
        auto said = &online.client.world.talk;
        auto closed = &play.presentation.hud.talk.closed;
        if (said.talk)
        {
            const who = online.view.local(said.unit);
            if (*closed || !who || !mayTalk(play.world, play.world.unit(play.own), play.world.unit(who)))
                *said = wire.TalkPage.init;
        }
        *closed = false;
        if (!said.talk)
            return TalkView.init;
        return TalkView(online.client.world.units[said.unit].name, play.presentation.looks.textOf(TalkId(said.talk)), online.view.local(said.unit).value, said.tick);
    }

    /// Of everybody within 30 yards, ours, but whoever speaks.
    NameView[] namesOf(Play play, uint speaker)
    {
        NameView[] names;
        foreach (id, ref unit; online.client.world.units)
        {
            const who = online.view.local(id);
            if (who && who != play.own && who.value != speaker && distance(play.world.unit(play.own), play.world.unit(who)) <= 30)
                names ~= NameView(who.value, unit.name, unit.kind == wire.UnitKind.creature);
        }
        return names;
    }
}
