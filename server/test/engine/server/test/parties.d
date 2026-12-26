/// Parties and matches with friends, with several guests in one village. The numbers are those of party_rules: 60 s to answer, 10 s after a no,
/// 120 s until the next one leads, 600 s until somebody is out.
module engine.server.test.parties;

import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.mind : Mind;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.computers : Opponent;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

private final class Idle : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

private struct Village
{
    House house;
    Guest[] guests;

    this(size_t count, bool computers = false)
    {
        const Opponent[] idle = [Opponent(rogue, (Random) => new Idle)];
        house = House.open(GateRules.init, true, null, false, computers ? idle : null, ["Anna", "Bodil", "Carl", "Doris", "Erik", "Fia"]);
        foreach (i; 0 .. count)
            guests ~= house.login(cast(ubyte)(i + 1));
        run(0.2);
    }

    /// Everybody says that they are still there.
    void run(double seconds)
    {
        for (; seconds > 0; seconds -= 1)
        {
            if (seconds >= 1)
                foreach (ref guest; guests)
                    guest.send(Ping(1, 1));
            house.run(seconds < 1 ? seconds : 1, guests.length.iota.map!(i => &guests[i]).array);
        }
    }

    void wish(size_t who, PartyAct act, string name = null)
    {
        guests[who].send(PartyWish(act, name));
        run(0.1);
    }

    void join(size_t who, size_t leader)
    {
        wish(leader, PartyAct.invite, names[who]);
        assert(guests[who].questions.length == 1, text(guests[leader].results));
        guests[who].send(AnswerQuestion(guests[who].questions[0].number, true));
        run(0.1);
        assert(!guests[who].questions.length);
    }

    string[] members(size_t who)
    {
        return guests[who].party.members.map!(one => one.name).array;
    }

    static immutable names = ["Anna", "Bodil", "Carl", "Doris", "Erik", "Fia"];
}

private SocialResult[] results(ref Guest guest)
{
    auto all = guest.notices.map!(one => one.result).array;
    guest.notices = null;
    return all;
}

unittest // Asked, a no, too early, a yes. Everybody has the same list, and knows their own place in it.
{
    auto t = Village(3);
    foreach (ref guest; t.guests)
        guest.results;
    t.wish(0, PartyAct.invite, "bodil");
    assert(t.guests[0].results == [SocialResult.invited] && t.guests[1].results == [SocialResult.invitedBy]);
    assert(t.guests[1].questions == [Question(1, QuestionKind.party, "Anna", 60)]);
    t.wish(2, PartyAct.invite, "Bodil");                    // she has one to answer already
    t.wish(2, PartyAct.invite, "Anna");                     // and Anna has asked somebody
    assert(t.guests[2].results == [SocialResult.inParty, SocialResult.inParty]);
    t.guests[1].send(AnswerQuestion(1, false));
    t.run(0.1);
    assert(!t.guests[1].questions.length && t.guests[0].results == [SocialResult.declined] && !t.members(0).length);
    t.wish(0, PartyAct.invite, "Bodil");
    assert(t.guests[0].results == [SocialResult.saidNo]);
    t.run(10);
    t.join(1, 0);
    assert(t.guests[0].results == [SocialResult.invited, SocialResult.joined] && t.members(0) == ["Anna", "Bodil"] && t.members(1) == ["Anna", "Bodil"]);
    assert(t.guests[0].party.you == 0 && t.guests[1].party.you == 1 && t.guests[1].party.leader == 0);
    assert(t.guests[1].results == [SocialResult.invitedBy, SocialResult.joined], text(t.guests[1].results));       // and whoever has joined reads it as well
    t.wish(1, PartyAct.invite, "Carl");
    t.wish(1, PartyAct.remove, "Anna");
    t.wish(0, PartyAct.invite, "Nobody");
    t.wish(0, PartyAct.invite, "Anna");
    t.wish(0, PartyAct.remove, "Carl");
    t.wish(2, PartyAct.leave);
    assert(t.guests[1].results == [SocialResult.notLeader, SocialResult.notLeader]);
    assert(t.guests[0].results == [SocialResult.notPlaying, SocialResult.yourself, SocialResult.notMember] && t.guests[2].results == [SocialResult.noParty]);
}

unittest // No answer is a no: 61 s later nobody asks any more, and not again within 10 s, also not by another who leads the same party by then
{
    auto t = Village(3);
    t.join(1, 0);
    t.wish(0, PartyAct.invite, "Carl");
    t.run(61);
    t.guests[0].results;
    t.wish(0, PartyAct.lead, "Bodil");
    t.guests[1].results;
    t.wish(1, PartyAct.invite, "Carl");
    assert(t.guests[1].results == [SocialResult.saidNo]);
    t.run(10);
    t.wish(1, PartyAct.invite, "Carl");
    assert(t.guests[1].results == [SocialResult.invited]);
    t.wish(1, PartyAct.lead, "Anna");                       // takes the question back, and that is no way to ask more often
    t.guests[0].results;
    t.wish(0, PartyAct.invite, "Carl");
    assert(t.guests[0].results == [SocialResult.saidNo] && !t.guests[2].questions.length);
}

unittest // Two of three, and all of three, close their lines in the same step: after 10 minutes the party is gone and nothing else
{
    foreach (stays; [1, 0])
    {
        auto t = Village(4);
        t.join(1, 0);
        t.join(2, 0);
        foreach (i; stays .. 3)
            t.guests[i].send(Goodbye(GoodbyeReason.leaving));
        t.guests = t.guests[0 .. stays] ~ t.guests[3 .. $];
        t.run(601);
        assert(!t.guests[0].party.members.length && t.guests[0].units.length);
    }
}

unittest // The leader seeks when a friend has been gone for 2 s and for 100 s, when nothing else in the server knows them any more
{
    foreach (gone; [2, 100])
    {
        auto t = Village(2);
        t.join(1, 0);
        t.guests[1].send(Goodbye(GoodbyeReason.leaving));
        t.guests = t.guests[0 .. 1];
        t.run(gone);
        t.guests[0].notices = null;
        t.guests[0].send(SeekMatch(true, 1, 2));
        t.run(0.1);
        assert(t.guests[0].notices == [SocialNotice(SocialResult.memberAway, "Bodil")]);
    }
}

unittest // Whoever joins while two seek ends the search, so nobody is left behind. A member who presses changes nothing
{
    auto t = Village(3);
    t.join(1, 0);
    t.guests[0].send(SeekMatch(true, 1, 2));
    t.run(0.1);
    t.guests[1].send(SeekMatch(true, 1, 2));
    t.run(0.1);
    assert(t.guests[0].seeks == SeekState(true, 2, 1, 2) && t.guests[1].seeks.on);
    t.join(2, 0);
    foreach (ref guest; t.guests)
        assert(!guest.seeks.on);
}

unittest // An answer after 59 s counts, and after 61 s nobody asks any more
{
    foreach (late; [false, true])
    {
        auto t = Village(2);
        t.wish(0, PartyAct.invite, "Bodil");
        const number = t.guests[1].questions[0].number;
        t.run(late ? 61 : 59);
        assert(t.guests[1].questions.length == !late);
        t.guests[1].send(AnswerQuestion(number, true));
        t.run(0.1);
        assert(t.members(0).length == (late ? 0 : 2) && t.guests[0].notices.map!(one => one.result).canFind(SocialResult.declined) == late);
    }
}

unittest // Five at most, with those who are asked. Whoever leads leaves, and the next one leads. The last one has no party.
{
    auto t = Village(6);
    foreach (i; 1 .. 4)
        t.join(i, 0);
    t.wish(0, PartyAct.invite, "Erik");
    t.guests[0].results;
    t.wish(0, PartyAct.invite, "Fia");
    const told = t.guests[0].results;
    assert(told == [SocialResult.partyFull], text(told));
    t.guests[4].send(AnswerQuestion(t.guests[4].questions[0].number, true));
    t.run(0.1);
    assert(t.members(4) == ["Anna", "Bodil", "Carl", "Doris", "Erik"]);
    t.wish(0, PartyAct.lead, "carl");
    assert(t.guests[3].party.leader == 2);
    t.wish(2, PartyAct.leave);
    assert(!t.members(2).length && t.members(0) == ["Anna", "Bodil", "Doris", "Erik"] && t.guests[0].party.leader == 0);
    t.guests[1].results;
    t.wish(0, PartyAct.remove, "Bodil");
    assert(t.guests[1].results == [SocialResult.removed] && !t.members(1).length);
    t.wish(3, PartyAct.leave);
    t.guests[4].results;
    t.wish(0, PartyAct.leave);
    assert(t.guests[4].results == [SocialResult.left, SocialResult.disbanded] && !t.members(4).length);
}

unittest // The leader's line is lost: 119 s later they still lead, after 121 s the next one does. After 10 minutes they are out.
{
    auto t = Village(3);
    t.join(1, 0);
    t.join(2, 0);
    t.guests[0].send(Goodbye(GoodbyeReason.leaving));
    t.guests = t.guests[1 .. $];
    t.run(119);
    assert(!t.guests[0].party.members[0].isHere && t.guests[0].party.leader == 0);
    t.run(2);
    assert(t.guests[0].party.leader == 1 && t.guests[0].party.members.length == 3);
    t.guests ~= t.house.login(1);
    t.run(0.2);
    assert(t.guests[2].party.members.length == 3 && t.guests[2].party.you == 0 && t.guests[0].party.members[0].isHere && t.guests[0].party.leader == 1);
    t.guests[2].send(Goodbye(GoodbyeReason.leaving));
    t.guests = t.guests[0 .. 2];
    t.run(599);
    assert(t.guests[0].party.members.length == 3);
    t.run(2);
    assert(t.guests[0].party.members.map!(one => one.name).array == ["Bodil", "Carl"]);
}

unittest // Words for the party are heard by them alone, also from another place, but not from somebody whom one ignores
{
    {
        auto t = Village(3, true);
        t.join(1, 0);
        t.guests[2].send(SeekMatch(true, 1, 1));
        t.run(17);                                          // Carl fights a computer
        assert(t.guests[2].area.matchId != t.guests[0].area.matchId);
        t.wish(0, PartyAct.invite, "Carl");
        t.guests[2].send(AnswerQuestion(t.guests[2].questions[0].number, true));
        t.run(0.1);
        t.guests[2].send(Speak(SpeakKind.party, null, "hier"));
        t.run(0.1);
        assert(t.guests[0].heard == [Spoken(SpokenKind.party, 0, "Carl", "hier")] && t.guests[1].heard.length == 1);
        t.guests[0].send(Relate(Wish.ignore, "Carl"));
        t.run(1);
        t.guests[2].send(Speak(SpeakKind.party, null, "noch da?"));
        t.run(0.1);
        assert(t.guests[0].heard.length == 1 && t.guests[1].heard.length == 2);
    }
    auto t = Village(3);
    t.guests[2].send(Speak(SpeakKind.party, null, "hallå?"));
    t.run(0.1);
    assert(t.guests[2].results.canFind(SocialResult.noParty));
    t.join(1, 0);
    t.guests[0].send(Speak(SpeakKind.party, null, "hej"));
    t.run(0.1);
    foreach (i; 0 .. 2)
        assert(t.guests[i].heard == [Spoken(SpokenKind.party, 0, "Anna", "hej")]);
    assert(!t.guests[2].heard.length);
}

unittest // Two against two others: friends on one side, never against each other. The party is still there afterwards, and news come once a second.
{
    auto t = Village(5);
    t.join(1, 0);
    t.join(3, 2);
    const home = t.guests[0].area.matchId;
    t.run(1);
    assert(t.guests[0].news.all.length == 1 && t.guests[0].news.all[0] == MemberNews(1, t.guests[0].area.map, t.guests[1].area.you, 255, false));
    t.guests[1].results;
    t.guests[1].send(SeekMatch(true, 1, 2));                      // she does not lead
    t.run(0.1);
    assert(t.guests[1].results == [SocialResult.notLeader] && !t.guests[1].seeks.on);
    t.guests[0].send(SeekMatch(true, 1, 2));
    t.guests[4].send(SeekMatch(true, 1, 1));                      // Erik alone looks for one against one
    t.run(0.1);
    assert(t.guests[0].seeks == SeekState(true, 2, 1, 2) && t.guests[1].seeks == SeekState(true, 2, 1, 2) && t.guests[4].seeks == SeekState(true, 1, 1, 1));
    t.guests[1].send(SeekMatch(false));                     // anybody can stop it
    t.run(0.1);
    assert(!t.guests[0].seeks.on && !t.guests[1].seeks.on);
    t.guests[0].send(SeekMatch(true, 1, 2));
    t.guests[2].send(SeekMatch(true, 1, 2));
    t.run(1.5);
    const match = t.guests[0].area.matchId;
    assert(match != home && t.guests[4].area.matchId == home);
    ubyte sideOf(size_t i) { return t.guests[i].units[t.guests[i].area.you].side; }
    foreach (i; 0 .. 4)
        assert(t.guests[i].area.matchId == match && t.guests[i].units.length == 4);
    assert(sideOf(0) == sideOf(1) && sideOf(2) == sideOf(3) && sideOf(0) != sideOf(2));
    assert(t.members(0) == ["Anna", "Bodil"] && t.guests[0].news.all[0].unit == t.guests[1].area.you);
    // two yards beside each other, and not in each other
    const own = t.house.matches.stateOf(1);
    assert(own.unit(UnitId(3)).body_.position.y - own.unit(UnitId(1)).body_.position.y == 2);

    foreach (i; 2 .. 4)
        (cast(World) own).unit(UnitId(t.guests[i].area.you)).health = 0;
}

unittest // Nobody else looks for one: after 15 s two friends fight two computers. While one of them is away nobody looks.
{
    auto t = Village(3, true);
    t.join(1, 0);
    t.guests[0].send(SeekMatch(true, 1, 2));
    t.run(14);
    const home = t.guests[0].area.matchId;
    assert(t.guests[1].area.matchId == home);
    t.run(3);
    assert(t.guests[0].area.matchId != home && t.guests[0].area.matchId == t.guests[1].area.matchId && t.guests[0].units.length == 4);
    size_t computers;
    foreach (ref unit; t.guests[0].units)
        if (unit.name == "")
        {
            computers++;
            assert(unit.side != t.guests[0].units[t.guests[0].area.you].side);
        }
    assert(computers == 2);

    auto s = Village(2, true);
    s.join(1, 0);
    s.guests[0].send(SeekMatch(true, 1, 2));
    s.run(1);
    s.guests[1].send(Goodbye(GoodbyeReason.leaving));
    s.guests = s.guests[0 .. 1];
    s.run(0.2);
    assert(!s.guests[0].seeks.on);
    s.guests[0].results;
    s.guests[0].send(SeekMatch(true, 1, 2));
    s.run(0.2);
    assert(s.guests[0].results == [SocialResult.memberAway] && !s.guests[0].seeks.on);
}
