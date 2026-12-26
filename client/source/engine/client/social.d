/// What one does with others where there is nothing to win: looking for a match, speaking to somebody, and whose names one reads.
module engine.client.social;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.standing : Gift;
import engine.client.view.things : Things;
import engine.client.whilebuilding : build;
import engine.core.math : length;
import engine.game.defs : ClassId;
import engine.game.people : mayTalk;
import engine.game.space : distance;
import engine.game.talks : TalkId;
import engine.game.unit : UnitId;
import engine.protocol.duels : Challenge;
import engine.protocol.flags : DuelFlag;
import engine.protocol.messages : SeekMatch;
import engine.protocol.party : Question;
import engine.protocol.social : SocialNotice, SocialResult, Spoken, SpokenKind;
import engine.protocol.world : MarkKind;
import wire = engine.protocol.messages;
import engine.uimodel.views : NameMark, NameView, QuestionView, TalkView, UnitView;
import std.algorithm : map;
import std.array : array, replace;
import std.sumtype : match;

package final class Social
{
    private Online online;
    string title;                   /// what the player wears beside their name, in words, or nothing. People say it where their words have {title}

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
        import engine.client.chat.writing : NoCommand, StartBuilding;

        auto windows = &play.presentation.hud.windows;
        auto client = &online.client;
        windows.chat.isThere = true;
        hear(play);
        foreach (ref one; client.said)
            one.match!(
                (const Spoken spoken) {
                    windows.chat.add(spoken);
                    const who = online.view.local(spoken.unit);
                    if (who && distance(play.world.unit(play.own), play.world.unit(who)) <= bubbleYards)
                        windows.bubbles.add(who.value, spoken.words, spoken.kind, who == play.own);
                },
                (const SocialNotice notice) { windows.forge.told(notice.result, windows.chat.add(notice)); },
                (const Gift gift) { windows.chat.add(SocialNotice(SocialResult.forgedForYou, gift.from), play.presentation.looks.goods.titleIn(gift.design)); },
                (const DuelFlag flag) { windows.chat.add(flag); });
        client.said = null;
        if (client.isOthersNew)
            windows.people.set(client.others);
        windows.people.party = client.together.party.members.length > 0;
        windows.people.selected = targeted(play);
        client.isOthersNew = false;
        foreach (ref one; windows.chat.take)
            one.match!((const NoCommand _) {}, (const Challenge duel) { challenge(play, duel.name); }, (const StartBuilding _) { build(play); }, (const ref message) { online.send(message); });
        foreach (number; windows.question.answered)
            client.together.end(number);
        windows.question.answered = null;
    }

    private void build(Play play)
    {
        if (play.presentation.builder && play.presentation.builder.site.mayBuild)
            .build(play);
        else
            play.presentation.hud.error("You may not build here");
    }

    /// The name of the player who is the target, or nothing.
    private string targeted(Play play)
    {
        const target = online.view.number(play.targeting.target) in online.client.world.units;
        return target && target.kind == wire.UnitKind.player ? target.name : null;
    }

    /// Without a name it is whoever is the target.
    private void challenge(Play play, string name)
    {
        if (!name.length)
            name = targeted(play);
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
            other.healthColour = play.presentation.looks.colourOf(ClassId(one.class_), play.presentation.hud.colour("health"));
            all ~= other;
        }
        return all;
    }

    QuestionView questionOf(Play play)
    {
        if (online.errand.isLeaving)
            return play.presentation.hud.windows.question.viewOfLeaving(online.client.together.waiting > 0);
        Question asked;
        float left;
        if (!online.client.together.asks(asked, left))
            return QuestionView.init;
        const form = play.presentation.looks.deeds.formOf(asked.mission, asked.form), offer = &online.client.goods.offer;
        const about = asked.mission ? play.presentation.looks.errands.mission(asked.mission).title ~ (form.length ? ", " ~ form : null)
            : offer.question == asked.number ? play.presentation.looks.goods.pieceIn(offer.design) : null;
        return play.presentation.hud.windows.question.viewOf(asked, about, left, online.client.together.waiting > 1);
    }

    /// Until the player closes it, goes away or dies, or whoever spoke does.
    TalkView talkOf(Play play)
    {
        auto said = &online.client.world.talk;
        auto closed = &play.presentation.hud.talk.closed;
        if (said.object && (*closed && play.presentation.hud.talk.told == said.tick || !play.world.unit(play.own).alive || !online.using.isNear(play, said.object)))
            *said = wire.TalkPage.init;
        if (said.talk && !said.object)
        {
            const who = online.view.local(said.unit);
            if (*closed && play.presentation.hud.talk.told == said.tick || !who || !mayTalk(play.world, play.world.unit(play.own), play.world.unit(who)))
                *said = wire.TalkPage.init;
        }
        *closed = false;
        if (!said.talk)
            return TalkView.init;
        const speaker = said.object ? play.presentation.looks.errands.object(said.object).name : online.client.world.units[said.unit].name;
        return TalkView(speaker, wordsOf(play, said.talk), said.object ? Things.numberOf(said.object) : online.view.local(said.unit).value, said.tick,
            said.options.map!(one => play.presentation.looks.errands.option(one)).array, play.presentation.looks.talk(TalkId(said.talk)).picture);
    }

    private string wordsOf(Play play, uint talk) const
    {
        return withTitle(play.presentation.looks.talk(TalkId(talk)).text, title);
    }

    /// What people say unasked stands small over their heads and in the chat, so that it covers no fight, and is heard at any distance.
    void hear(Play play)
    {
        enum float longest = 8;             // seconds. Ours
        auto windows = &play.presentation.hud.windows;
        foreach (ref act; online.client.world.acts)
        {
            const words = wordsOf(play, act.talk);
            windows.chat.add(Spoken(SpokenKind.say, act.unit, online.client.world.units[act.unit].name, words));
            if (const who = online.view.local(act.unit))
                windows.bubbles.add(who.value, words, SpokenKind.say, false, longest);
        }
        online.client.world.acts = null;
    }

    /// Of everybody within 30 yards, ours, but whoever speaks. Whoever has a mission for the player is seen as far as the server tells of them.
    NameView[] namesOf(Play play, uint speaker)
    {
        NameView[] names;
        foreach (id, ref unit; online.client.world.units)
        {
            const who = online.view.local(id);
            if (who && who != play.own && who.value != speaker && (markOf(id) || distance(play.world.unit(play.own), play.world.unit(who)) <= 30))
                names ~= NameView(who.value, unit.name, unit.kind == wire.UnitKind.creature, markOf(id), play.presentation.looks.errands.tradeOf(unit.looks));
        }
        return names;
    }

    /// Of the things that can still be used, also on a mission. What a goal asks for is seen from everywhere.
    NameView[] thingsOf(Play play, uint speaker)
    {
        NameView[] names;
        foreach (ref one; play.presentation.things.all)
        {
            const number = Things.numberOf(one.object);
            if (number != speaker && one.shape.length && !one.isUsed && (one.isWanted || length(one.position - play.world.unit(play.own).body_.position) <= 30))
                names ~= NameView(number, one.name, false, one.isWanted ? NameMark.goal : markOf(0, one.object));
        }
        return names;
    }

    private NameMark markOf(ushort unit, uint object = 0) const
    {
        foreach (ref one; online.client.world.marks)
            if (one.unit == unit && one.object == object)
                return one.kind == MarkKind.first ? NameMark.first : NameMark.again;
        return NameMark.none;
    }
}

/// The words with the title in its place.
private string withTitle(string words, string title) @safe pure
{
    return words.replace("{title}", title);
}

@safe pure unittest
{
    assert(withTitle("{title}! Come closer, {title}.", "Page Turner") == "Page Turner! Come closer, Page Turner." && withTitle("Dumplings!", "Page Turner") == "Dumplings!");
}
