/// Duels around a flag beside the search for a match and a party: whoever says yes to one of them is not in the other.
module engine.server.test.flagmatches;

import engine.protocol;
import engine.server.test.flags : Village;
import std.algorithm : map;
import std.array : array;
import std.conv : text;

unittest // A match looked for is forgotten, none begins in the middle of it, and a party can form
{
    auto t = Village(3);
    const one = SeekMatch(true, 1, 1);
    t.guests[1].send(one);
    t.run(0.1);
    assert(t.guests[1].seeks.on);
    t.begin;
    assert(!t.guests[1].seeks.on);
    t.guests[1].send(one);
    t.guests[2].send(one);
    t.run(1);
    assert(!t.guests[1].seeks.on && t.atFlag(1) && t.house.matches.count == 0);
    t.guests[2].send(PartyWish(PartyAct.invite, "Bodil"));
    t.run(0.1);
    t.answer(1, true);
    assert(t.guests[1].party.members.length == 2 && t.atFlag(1));
}

unittest // While they are asked to a duel they are found a match too. A yes to one of the two ends the other
{
    Village asked()
    {
        auto t = Village(3);
        foreach (ref guest; t.guests)
            guest.hesitates = true;
        const one = SeekMatch(true, 1, 1);
        t.guests[1].send(one);
        t.challenge(0, "Bodil");
        t.guests[2].send(one);
        t.run(1);
        const kinds = t.guests[1].questions.map!(each => each.kind).array;
        assert(kinds == [QuestionKind.duel, QuestionKind.match] && t.guests[2].questions.length == 1 && t.guests[0].flags.length == 1, text(kinds));
        return t;
    }
    auto t = asked;
    t.guests[1].send(AnswerQuestion(t.guests[1].questions[1].number, true));
    t.answer(2, true);
    t.run(1);
    assert(t.guests[1].area.mode == 1 && !t.guests[0].flags.length && t.results(0) == [SocialResult.challenged, SocialResult.duelOff]);

    // the other one of the match goes on looking
    t = asked;
    t.answer(1, true);
    assert(t.atFlag(0) && t.atFlag(1) && !t.guests[1].questions.length && !t.guests[1].seeks.on);
    assert(t.guests[2].seeks.on && !t.guests[2].questions.length && t.results(2) == [SocialResult.matchOff]);
}
