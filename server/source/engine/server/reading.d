/// What players send, handed on to whoever it concerns: their area, the people around them, or whoever keeps their character.
module engine.server.reading;

import engine.game.defs : ClassId, TalentId;
import engine.protocol;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;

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
        if (all.maker.isKept(TalentId(m.talent)))
            all.keep(gate, person, TalentId(m.talent));
        if (person.loading)
            return;
        if (all.maker.isKept(TalentId(m.talent)))
            person.where.area.receive(person.unit, m);      // the character has it, so the unit must hear of it at any time
        else
            command(m);
    }

    @Handles(messageInfoFor!SetTarget.states) void on(in SetTarget m) { command(m); }

    @Handles(messageInfoFor!Talk.states) void on(in Talk m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            person.where.area.receive(person.unit, m, all.errands.facts(person.account));
    }

    @Handles(messageInfoFor!Speak.states) void on(in Speak m)
    {
        const where = person.where;
        ulong[] near(float yards)
        {
            ulong[] found;
            foreach (other; all.present)
                if (where && other.where is where && !other.loading && where.area.isNear(person.unit, other.unit, yards))
                    found ~= other.account;
            return found;
        }
        all.presence.speak(person.account, m, !where || where.area.state.unit(person.unit).alive, where ? where.area.numberOf(person.unit) : 0, &near, all.parties.membersOf(person.account));
    }

    @Handles(messageInfoFor!Relate.states) void on(in Relate m) { all.presence.relate(person.account, m); }
    @Handles(messageInfoFor!Report.states) void on(in Report m) { all.presence.report(person.account, m); }

    @Handles(messageInfoFor!PartyWish.states) void on(in PartyWish m) { all.parties.wish(person.account, m); }
    @Handles(messageInfoFor!AnswerQuestion.states) void on(in AnswerQuestion m)
    {
        all.parties.answer(person.account, m);
        all.errands.answer(person, m);          // their numbers differ
        all.duels.answer(person, m);
    }

    @Handles(messageInfoFor!AnswerTalk.states) void on(in AnswerTalk m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            all.errands.answerTalk(person, m);
    }

    @Handles(messageInfoFor!Challenge.states) void on(in Challenge m)
    {
        if (person.where.area.acceptsCommands(person.unit))
            all.duels.challenge(person, m);
    }

    @Handles(messageInfoFor!ChoosePlace.states) void on(in ChoosePlace m) { all.errands.choose(person, m); }
    @Handles(messageInfoFor!LeaveArea.states) void on(in LeaveArea m)
    {
        all.errands.leave(person, m);
        all.worlds.leave(person, m);
    }

    /// Nobody leaves a match for the next one.
    @Handles(messageInfoFor!SeekMatch.states) void on(in SeekMatch m)
    {
        if (person.where.area.acceptsCommands(person.unit) && !person.where.row.kind.ends)
            m.on ? all.seek(person) : all.stopSeeking(person);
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
