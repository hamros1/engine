/// What one does with others where there is nothing to win: looking for a match, speaking to somebody, and whose names one reads.
module engine.client.social;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.game.people : mayTalk;
import engine.game.space : distance;
import engine.game.talks : TalkId;
import engine.game.unit : UnitId;
import engine.protocol.duels : Challenge;
import engine.protocol.messages : SeekMatch;
import engine.protocol.party : Question;
import engine.protocol.social : SocialNotice, Spoken;
import wire = engine.protocol.messages;
import engine.uimodel.views : NameView, QuestionView, TalkView, UnitView;
import std.sumtype : match;

package final class Social
{
    private Online online;

    this(Online online)
    {
        this.online = online;
    }

    /// Whether one can look for a match here.
    bool maySeek() const
    {
        return online.playing && !online.client.world.hasMatch;
    }

    /// The button opens the window with the sizes and closes it, or ends the search. A size begins one.
    void seek(Play play)
    {
        import engine.client.seekwindow : SeekChoice;

        auto window = &play.presentation.hud.windows.seeking;
        const wants = play.wantsSeek, chosen = window.chosen;
        play.wantsSeek = false;
        window.chosen = SeekChoice.init;
        if (!maySeek)
            return;
        if (chosen.size)
            online.send(SeekMatch(true, chosen.mode, chosen.size, chosen.rated));
        else if (wants && online.client.together.seeks.on)
            online.send(SeekMatch(false));
        else if (wants)
            window.isOpen = !window.isOpen;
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
        windows.people.party = client.together.party.members.length > 0;
        client.isOthersNew = false;
        foreach (ref one; windows.chat.take)
            one.match!((const NoCommand _) {}, (const Challenge duel) { challenge(play, duel.name); }, (const ref message) { online.send(message); });
        foreach (number; windows.question.answered)
            client.together.end(number);
        windows.question.answered = null;
    }

    /// Without a name it is whoever is the target.
    private void challenge(Play play, string name)
    {
        const target = online.view.number(play.targeting.target) in online.client.world.units;
        if (!name.length && target && target.kind == wire.UnitKind.player)
            name = target.name;
        if (name.length)
            online.send(Challenge(name));
        else
            play.presentation.hud.error("Whom do you challenge?");
    }

    bool leads() const
    {
        const party = &online.client.together.party;
        return party.members.length && party.you == party.leader;
    }

    /// The others in the party. Whoever is in sight has their whole frame, and of the rest the server tells how they are.
    UnitView[] partyOf(Play play)
    {
        const together = &online.client.together;
        const people = play.presentation.hud.windows.people;
        UnitView[] all;
        foreach (i, ref one; together.party.members)
        {
            if (i == together.party.you)
                continue;
            const news = together.newsOf(i);
            const who = news.unit ? online.view.local(news.unit) : UnitId.init;
            if (who)
            {
                all ~= play.presentation.models.viewOf(play.world, play.world.unit(who), play.world.unit(play.own));
                all[$ - 1].name = one.name;             // and not its class
                all[$ - 1].leads = i == together.party.leader;
                continue;
            }
            UnitView other = {there: true, name: one.name, alive: !news.dead, health: one.isHere ? news.health : 0, maxHealth: ubyte.max, elsewhere: true, leads: i == together.party.leader,
                powerLabel: one.isHere ? people.titleOf(news.map) : people.away};
            all ~= other;
        }
        return all;
    }

    QuestionView questionOf(Play play)
    {
        Question asked;
        float left;
        if (!online.client.together.asks(asked, left))
            return QuestionView.init;
        return play.presentation.hud.windows.question.viewOf(asked, asked.mission ? play.presentation.looks.errands.mission(asked.mission).title : null, left);
    }

    /// Until the player closes it, goes away or dies, or whoever spoke does. What a mission says is heard at any distance, and goes by itself.
    TalkView talkOf(Play play)
    {
        auto said = &online.client.world.talk;
        auto closed = &play.presentation.hud.talk.closed;
        const passes = said.talk && play.presentation.looks.errands.isTold(TalkId(said.talk));
        if (said.talk)
        {
            const who = online.view.local(said.unit);
            if (*closed && play.presentation.hud.talk.told == said.tick || !who || !passes && !mayTalk(play.world, play.world.unit(play.own), play.world.unit(who)))
                *said = wire.TalkPage.init;
        }
        *closed = false;
        if (!said.talk)
            return TalkView.init;
        return TalkView(online.client.world.units[said.unit].name, play.presentation.looks.textOf(TalkId(said.talk)), online.view.local(said.unit).value, said.tick, said.offers != 0, passes);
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
