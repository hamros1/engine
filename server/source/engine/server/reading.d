/// What players send, handed on to whoever it concerns: their area, the people around them, or whoever keeps their character.
module engine.server.reading;

import engine.game.defs : ClassId, TalentId;
import engine.protocol;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import engine.server.wholes : keep, remember, wear;

/// Gives each message to the area. Those of the gate never come here.
package struct Reader
{
    Whereabouts all;
    Person person;
    Gate gate;

    // Decode even while waiting, so malformed commands are still rejected.
    private void command(T)(in T message)
    {
        if (person.where.area.acceptsCommands(person.unit))
            person.where.area.receive(person.unit, message);
    }

    @Handles(messageInfoFor!CreateCharacter.states) void on(in CreateCharacter m) { all.create(gate, person, m); }

    @Handles(messageInfoFor!PlayCharacter.states) void on(in PlayCharacter m)
    {
        person.wants = true;
        person.wish = ClassId(m.class_);
        person.request = m.request;
        all.goIn(gate, person);
    }

    @Handles(messageInfoFor!AreaReady.states) void on(in AreaReady m) { person.where.area.ready(person.unit, m.matchId); }
    @Handles(messageInfoFor!Hello.states) void on(in Hello m) { assert(0); }
    @Handles(messageInfoFor!Ping.states) void on(in Ping m) { assert(0); }
    @Handles(messageInfoFor!Goodbye.states) void on(in Goodbye m) { assert(0); }
    @Handles(messageInfoFor!MoveInput.states) void on(in MoveInput m) { command(m); }
    @Handles(messageInfoFor!CastSpell.states) void on(in CastSpell m) { command(m); }
    @Handles(messageInfoFor!StopCasting.states) void on(in StopCasting m) { command(m); }
    @Handles(messageInfoFor!SetAttack.states) void on(in SetAttack m) { command(m); }
    @Handles(messageInfoFor!CancelAura.states) void on(in CancelAura m) { command(m); }
    @Handles(messageInfoFor!ChooseTalent.states) void on(in ChooseTalent m)
    {
        if (all.maker.isKept(TalentId(m.talent)) && !all.keep(gate, person, TalentId(m.talent)) || person.loading)
            return;
        if (all.maker.isKept(TalentId(m.talent)))
            person.where.area.receive(person.unit, m);      // the character has it, so the unit must hear of it at any time
        else
        {
            all.remember(person, TalentId(m.talent));
            command(m);
        }
    }

    @Handles(messageInfoFor!ChooseWhole.states) void on(in ChooseWhole m) { all.wear(gate, person, m); }
    @Handles(messageInfoFor!MoveItem.states) void on(in MoveItem m) { all.desk.on(person, m); }
    @Handles(messageInfoFor!UseItem.states) void on(in UseItem m) { all.desk.on(person, m); }
    @Handles(messageInfoFor!SortBags.states) void on(in SortBags m) { all.desk.on(person, m); }
    @Handles(messageInfoFor!ShowLook.states) void on(in ShowLook m) { all.desk.on(person, m); }
    @Handles(messageInfoFor!SaveSet.states) void on(in SaveSet m) { all.desk.on(person, m); }
    @Handles(messageInfoFor!WearSet.states) void on(in WearSet m) { all.desk.on(person, m); }

    @Handles(messageInfoFor!Forge.states) void on(in Forge m) { atForge(m); }
    @Handles(messageInfoFor!Remake.states) void on(in Remake m) { atForge(m); }
    @Handles(messageInfoFor!Melt.states) void on(in Melt m) { atForge(m); }
    @Handles(messageInfoFor!OfferForge.states) void on(in OfferForge m) { atForge(m); }

    @Handles(messageInfoFor!SetTarget.states) void on(in SetTarget m) { command(m); }

    @Handles(messageInfoFor!Talk.states) void on(in Talk m)
    {
        if (person.where.area.acceptsCommands(person.unit))
        {
            person.where.area.receive(person.unit, m, all.errands.facts(person.account));
            if (person.where.area.keepsThings(person.unit, m.unit))
                all.desk.collect(person);
        }
    }

    @Handles(messageInfoFor!UseObject.states) void on(in UseObject m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            person.where.area.receive(person.unit, m, all.errands.facts(person.account));
    }

    @Handles(messageInfoFor!Speak.states) void on(in Speak m)
    {
        bool mayCall = true;
        if (person.where)
        {
            const unit = &person.where.area.state.unit(person.unit);
            mayCall = unit.alive || unit.yielded;       // whoever has lost a duel around a flag only kneels
        }
        all.presence.speak(person.account, m, mayCall, (yards, tell) => all.duels.eachNear(person, yards, tell), all.parties.membersOf(person.account));
    }

    @Handles(messageInfoFor!Relate.states) void on(in Relate m) { all.presence.relate(person.account, m); }
    @Handles(messageInfoFor!Report.states) void on(in Report m) { all.presence.report(person.account, m); }

    @Handles(messageInfoFor!PartyWish.states) void on(in PartyWish m) { all.parties.wish(person.account, m); }
    @Handles(messageInfoFor!AnswerQuestion.states) void on(in AnswerQuestion m)
    {
        all.parties.answer(person.account, m);
        all.errands.answer(person, m);          // their numbers differ
        all.duels.answer(person, m);
        all.proposals.answer(person, m);
        all.seats.answer(person, m);
        all.forge.answer(person, m);
    }

    @Handles(messageInfoFor!ChooseOption.states) void on(in ChooseOption m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            all.errands.choose(person, m);
    }

    @Handles(messageInfoFor!Challenge.states) void on(in Challenge m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            all.duels.challenge(person, m);
    }

    @Handles(messageInfoFor!Forfeit.states) void on(in Forfeit m) { all.duels.forfeit(person); }

    @Handles(messageInfoFor!ChoosePlace.states) void on(in ChoosePlace m) { all.errands.choose(person, m.mission, 1); }
    @Handles(messageInfoFor!ChooseForm.states) void on(in ChooseForm m) { all.errands.choose(person, m.mission, m.form); }
    @Handles(messageInfoFor!ChooseDeeds.states) void on(in ChooseDeeds m) { all.honours.choose(person, m); }
    @Handles(messageInfoFor!BuyWithMarks.states) void on(in BuyWithMarks m) { all.honours.buy(person, m); }
    @Handles(messageInfoFor!LeaveArea.states) void on(in LeaveArea m)
    {
        all.errands.leave(person, m);
        all.seats.leave(person, m);
        all.worlds.leave(person, m);
    }
    @Handles(messageInfoFor!TakeSeat.states) void on(in TakeSeat m) { all.seats.take(person, m); }

    /// Nobody leaves a match for the next one.
    @Handles(messageInfoFor!SeekMatch.states) void on(in SeekMatch m)
    {
        if (person.where.area.acceptsCommands(person.unit) && !person.where.row.kind.ends)
            m.on ? all.proposals.seek(person, m) : all.stopSeeking(person);
    }

    /// Creatures are classes too, and nobody plays them.
    @Handles(messageInfoFor!ChooseClass.states) void on(in ChooseClass m)
    {
        if (all.entrants.mayPlay(ClassId(m.class_)))
            command(m);
    }

    /// Always with an answer, also on the way to somewhere else: the window waits for one.
    private void atForge(T)(in T m)
    {
        if (isReady)
            all.forge.on(person, m);
        else
            all.presence.send(person.account, ItemAnswer(m.request, ItemResult.tooFar));
    }

    private bool isReady() { return !person.loading && person.where.area.acceptsCommands(person.unit); }

    @Handles(messageInfoFor!PlacePieces.states) void on(in PlacePieces m) { if (isReady) all.worlds.wish(person, m); }
    @Handles(messageInfoFor!ChangePieces.states) void on(in ChangePieces m) { if (isReady) all.worlds.wish(person, m); }
    @Handles(messageInfoFor!RemovePieces.states) void on(in RemovePieces m) { if (isReady) all.worlds.wish(person, m); }
    @Handles(messageInfoFor!Undo.states) void on(in Undo m) { if (isReady) all.worlds.wish(person, m); }
    @Handles(messageInfoFor!Redo.states) void on(in Redo m) { if (isReady) all.worlds.wish(person, m); }
    @Handles(messageInfoFor!SetMood.states) void on(in SetMood m) { if (isReady) all.worlds.setMood(person, m); }
    @Handles(messageInfoFor!SetRights.states) void on(in SetRights m) { if (isReady) all.worlds.setRights(person, m); }
    @Handles(messageInfoFor!SaveBlueprint.states) void on(in SaveBlueprint m) { if (isReady) all.worlds.saveBlueprint(person, m); }
    @Handles(messageInfoFor!VisitWorld.states) void on(in VisitWorld m) { if (isReady) all.worlds.visit(person, m); }
}
