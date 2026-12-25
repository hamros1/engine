/// The way to the point is that of every match: the same wish, the same question, and computers only where nobody else is. With the real row of its kind.
module engine.server.test.pointmatches;

import engine.game.damage : apply, Hit;
import engine.game.defs : School, Schools;
import engine.protocol;
import engine.server.characters : Request;
import engine.server.test.house;
import engine.server.test.seats : Field, hold;
import engine.server.test.support;
import std.algorithm : all, count, filter, find, map;
import std.array : array;
import std.conv : text;

/// Anna leads Bodil and Carl. Doris is alone.
private Field friends(ubyte perSide)
{
    auto t = Field(4, perSide);
    foreach (i, name; ["Bodil", "Carl"])
    {
        t.guests[0].send(PartyWish(PartyAct.invite, name));
        t.run(0.1);
        t.guests[i + 1].send(AnswerQuestion(t.guests[i + 1].questions[0].number, true));
        t.run(0.1);
    }
    assert(t.guests[0].party.members.length == 3);
    foreach (ref guest; t.guests)
    {
        guest.hesitates = true;
        guest.notices = null;
    }
    return t;
}

private bool isAsked(const ref Guest guest)
{
    return guest.questions.length == 1 && guest.questions[0].kind == QuestionKind.match && guest.questions[0].seconds == 60;
}

private bool fights(const ref Guest guest)
{
    return guest.area.mode == hold.value;
}

private size_t computers(ref Field t, size_t who)
{
    return t.guests[who].units.byValue.count!(one => one.name == "Computer");
}

private ubyte sideOf(ref Field t, size_t who)
{
    return t.guests[who].units[t.guests[who].area.you].side;
}

unittest // Three friends and one alone: after 15 s all four are asked, and when the last has said yes eight computers stand beside them. The friends are on one side
{
    auto t = friends(6);
    t.seek(0);
    t.seek(3);
    t.run(14);
    assert(t.guests[2].seeks == SeekState(true, 3, hold.value, 6) && t.guests[3].seeks == SeekState(true, 1, hold.value, 6));
    assert(t.guests.all!((ref one) => !one.questions.length && !fights(one)));
    t.run(1.5);
    assert(t.guests.all!((ref one) => isAsked(one) && !fights(one)) && t.guests[1].seeks == SeekState(true, 3, hold.value, 6, false, 0, 4));
    foreach (i; 0 .. 4)
    {
        assert(!fights(t.guests[i]));
        t.guests[i].send(AnswerQuestion(t.guests[i].questions[0].number, true));
        t.run(0.1);
    }
    foreach (i; 0 .. 4)
        assert(fights(t.guests[i]) && t.guests[i].area.matchId == t.guests[0].area.matchId && !t.guests[i].questions.length);
    assert(t.guests[0].units.length == 12 && computers(t, 0) == 8);
    assert(sideOf(t, 0) == sideOf(t, 1) && sideOf(t, 0) == sideOf(t, 2) && sideOf(t, 0) != sideOf(t, 3));
}

unittest // Three friends alone are asked nothing: it begins after 15 s against computers, as every match for practice
{
    auto t = friends(6);
    t.seek(0);
    t.run(16);
    foreach (i; 0 .. 3)
        assert(fights(t.guests[i]) && sideOf(t, i) == sideOf(t, 0));
    assert(!fights(t.guests[3]) && t.guests[0].units.length == 12 && computers(t, 0) == 9);
}

unittest // One of the friends says no: none of them looks any more, and the one alone, who has waited for long enough, plays with eleven computers
{
    auto t = friends(6);
    t.seek(0);
    t.seek(3);
    t.run(15.5);
    t.guests[0].send(AnswerQuestion(t.guests[0].questions[0].number, true));
    t.run(0.1);
    t.guests[2].send(AnswerQuestion(t.guests[2].questions[0].number, false));
    t.run(0.3);
    foreach (i; 0 .. 3)
        assert(!fights(t.guests[i]) && !t.guests[i].seeks.on && !t.guests[i].questions.length);
    SocialResult[] hears(size_t who) { return t.guests[who].notices.map!(one => one.result).array; }
    assert(hears(0) == [SocialResult.searchOver] && !hears(2).length && hears(3) == [SocialResult.matchOff], text(hears(0), hears(2), hears(3)));
    assert(fights(t.guests[3]) && t.guests[3].units.length == 12 && computers(t, 3) == 11);
}

unittest // Two look at once for different modes: they do not meet, neither is asked, and each has a match of their own after 15 s. Whoever looks for a rating waits on
{
    auto t = Field(3, 1);
    t.seek(0);
    t.guests[1].send(SeekMatch(true, 1, 1));
    t.guests[2].send(SeekMatch(true, 1, 2, true));
    t.run(14);
    foreach (ref guest; t.guests)
        assert(guest.seeks.on && !guest.area.mode && !guest.questions.length);
    t.run(2);
    assert(fights(t.guests[0]) && t.guests[1].area.mode == 1 && t.guests[0].area.matchId != t.guests[1].area.matchId, text(t.guests[0].area, t.guests[1].area, t.guests[0].seeks, t.guests[1].seeks));
    assert(computers(t, 0) == 1 && computers(t, 1) == 1);
    t.run(60);
    assert(!t.guests[2].area.mode && t.guests[2].seeks == SeekState(true, 1, 1, 2, true));
}

unittest // Whoever has left and looks for another match keeps the seat until that one really begins
{
    auto t = Field(3, 1);
    foreach (i; 0 .. 2)
        t.seek(i);
    t.run(9);
    const match = t.guests[0].area.matchId;
    t.leave(0);
    assert(t.guests[0].seat == SeatNews(SeatState.kept, match));
    t.guests[0].send(SeekMatch(true, 99, 1));           // there is none, so nothing is given up
    t.run(0.1);
    assert(t.guests[0].seat == SeatNews(SeatState.kept, match) && t.guests[0].notices.map!(one => one.result).array == [SocialResult.noSuchMatch]);
    foreach (i; [0, 2])
        t.guests[i].hesitates = true;
    t.seek(0);
    t.seek(2);
    t.run(0.2);
    assert(isAsked(t.guests[0]) && t.guests[0].seat == SeatNews(SeatState.kept, match));
    t.guests[2].send(AnswerQuestion(t.guests[2].questions[0].number, false));
    t.run(0.2);
    assert(!fights(t.guests[0]) && t.guests[0].seat == SeatNews(SeatState.kept, match) && t.guests[0].seeks.on);
    t.seek(2);
    t.run(0.2);
    foreach (i; [0, 2])
        t.guests[i].send(AnswerQuestion(t.guests[i].questions[0].number, true));
    t.run(0.2);
    const next = t.guests[0].area.matchId;
    assert(fights(t.guests[0]) && next != match && t.guests[2].area.matchId == next && t.guests[0].seat == SeatNews(SeatState.mayLeave, next));
}

unittest // The line is lost while one is asked whether to leave: they are back in the seat, and the old yes says nothing. Then they leave, and that seat is there after another lost line
{
    auto t = Field(2, 1);
    t.begin;
    const match = t.guests[0].area.matchId, unit = t.guests[0].area.you;
    t.ask(0);
    t.run(0.05);
    const old = AnswerQuestion(t.guests[0].questions[0].number, true);
    void again()
    {
        t.guests[0].link.close();
        t.run(0.5);
        t.guests[0] = t.house.login(1);
        t.run(0.5);
    }
    again();
    t.guests[0].send(old);
    t.run(0.2);
    assert(t.guests[0].area.matchId == match && t.guests[0].area.you == unit && t.guests[0].seat == SeatNews(SeatState.mayLeave, match));
    assert(t.guests[1].units[unit].name == "Anna");         // a lost line gives the seat to nobody
    t.leave(0);
    assert(t.guests[1].units[unit].name == "Computer");
    again();
    assert(!t.guests[0].area.mode && t.guests[0].seat == SeatNews(SeatState.kept, match));
    t.guests[0].send(TakeSeat(match));
    t.run(0.2);
    assert(t.guests[0].area.matchId == match && t.guests[0].area.you == unit && t.guests[1].units[unit].name == "Anna");
}

unittest // Another class at the own start, then a lost line: it is still that unit, and what is saved is the class that was played. The character is as before
{
    auto t = Field(2, 1);
    foreach (i; 0 .. 2)
        t.seek(i);
    t.run(5);                                               // in the break before the first round
    const unit = t.guests[0].area.you, match = t.guests[0].area.matchId;
    t.guests[0].send(ChooseClass(rogue.value));
    t.run(0.2);
    assert(t.guests[1].units[unit].definition == rogue.value, text(t.guests[1].units));
    t.guests[0].link.close();
    t.run(1);
    t.guests[0] = t.house.login(1);                         // as a mage, whom they have
    t.run(5);
    assert(t.guests[0].area.matchId == match && t.guests[0].area.you == unit && t.guests[0].units[unit].definition == rogue.value);
    t.end(t.world(0));
    const ended = t.house.records.asked.find!(one => one.kind == Request.Kind.matchEnded)[0].end;
    assert(ended.size == 1 && !ended.rated && ended.parts.length == 2);
    assert(ended.parts.find!(one => one.account == 1)[0].class_ == rogue, text(ended.parts));
    t.run(12);
    assert(!t.guests[0].area.mode && t.guests[0].units[t.guests[0].area.you].definition == mage.value);
}

unittest // Whoever has fallen and chosen another class when it ends is saved as that one: the last choice counts
{
    auto t = Field(2, 1);
    t.begin;
    auto world = t.world(0);
    const who = world.at(t.guests[0].area.you);
    Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e8};
    apply(world, hit);
    t.run(0.1);
    t.guests[0].send(ChooseClass(rogue.value));
    t.run(0.1);
    assert(!world.unit(who).alive && world.unit(who).class_ == mage);
    t.end(world);
    const ended = t.house.records.asked.find!(one => one.kind == Request.Kind.matchEnded)[0].end;
    assert(ended.parts.find!(one => one.account == 1)[0].class_ == rogue, text(ended.parts));
}
