/// What is said in an area: the pages of people and things, the answers to them, and what somebody says unasked. Mixed into Area, whose units it is about.
module engine.server.talking;

package mixin template Talking()
{
    import engine.game.people : PersonId;
    import engine.game.talks : TalkDef, TalkOptionDef;
    import engine.server.speech : marksOf, pageOf;

@safe:

    /// The answer that they give, or null, see Speech.
    package const(TalkOptionDef)* chosen(UnitId who, const ChooseOption message, const TalkFacts facts)
    {
        return speech.chosen(world, people, things, who, message, facts);
    }

    /// The next page after this answer, from the same person or on the same thing: rows never go on with another. Gives what it says, or none.
    package const(TalkDef) goOn(UnitId who, const ChooseOption message, const TalkOptionDef answer, const TalkFacts facts)
    {
        const person = world.at(message.unit);
        const next = (person ? people.rowsOf(person) : things.objects.rows).onwards(answer, TalkId(message.talk), facts);
        if (next.id)
            show(who, Page(person, next.object, next.id), facts);
        return next;
    }

    private void show(UnitId who, const Page page, const TalkFacts facts)
    {
        speech.keep(who, page);
        if (page.talk)
            observing.send(who, pageOf(world, people, things, page, facts));
    }

    package MarkRow[] marksFor(const TalkFacts facts) const
    {
        return marksOf(people, things, facts);
    }

    /// Somebody near them says something unasked, if they want to hear it. Gives what it was.
    package TalkId remark(UnitId who, const TalkFacts facts, scope bool delegate(TalkId talk) @safe may)
    {
        UnitId speaker;
        const talk = people.remark(world, who, facts, may, speaker);
        if (talk)
            sayTo(who, speaker, talk);
        return talk;
    }

    /// Everybody who sees the speaker hears it, however far away.
    package void sayToAll(UnitId speaker, TalkId talk)
    {
        foreach (ref unit; world.units)
            sayTo(unit.id, speaker, talk);
    }

    package void sayTo(UnitId who, UnitId speaker, TalkId talk)
    {
        if (observing.players[who.place - 1].present && observing.knows(who, speaker))
            observing.send(who, PersonActs(now, idOf(speaker), talk.value));
    }

    /// Whether they stand near enough to this person to buy something. Unit: as the client calls them.
    package bool isBeside(UnitId who, ushort unit, PersonId person) const
    {
        const other = world.at(unit);
        return other && people.mayAnswer(world, who, other, person);
    }

    /// Whether this is somebody who keeps what found no room in the bags of others, and near enough to give it to them.
    package bool keepsThings(UnitId who, ushort person) const
    {
        const unit = world.at(person);
        return unit && !errand.isOn && people.keeps(unit) && people.mayAnswer(world, who, unit);
    }

    /// Whether somebody who forges clothes stands near enough to them.
    package bool isAtForge(UnitId who) const
    {
        return !errand.isOn && people.areForgingFor(world, who);
    }
}
