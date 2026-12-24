/// Matches for a rating, and whether everybody is ready. The numbers are those of the rows: 60 s to say so, 1500 at first, 150 apart and 10 more each second.
module engine.server.test.ratedmatches;

import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.characters : Rating, Request, RunArea, Strength;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : all, count, filter, find, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

private struct Village
{
    House house;
    Guest[] guests;
    uint home;

    this(size_t count, bool slow = false)
    {
        house = House.open(GateRules.init, true, null, false, null, ["Anna", "Bodil", "Carl", "Doris", "Erik"]);
        foreach (i; 0 .. count)
            guests ~= house.login(cast(ubyte)(i + 1), slow);
        run(slow ? 3 : 0.3);
        home = guests[0].area.matchId;
        assert(home && guests.all!((ref one) => one.area.matchId == home));
    }

    /// Everybody says that they are still there, but those who are not.
    void run(double seconds)
    {
        for (; seconds > 0; seconds -= 1)
        {
            auto there = guests.length.iota.filter!(i => guests[i].link !is null).map!(i => &guests[i]).array;
            foreach (one; there)
                if (seconds >= 1)
                    one.send(Ping(1, 1));
            house.run(seconds < 1 ? seconds : 1, there);
        }
    }

    void party(size_t leader, size_t member)
    {
        guests[leader].send(PartyWish(PartyAct.invite, ["Anna", "Bodil", "Carl", "Doris", "Erik"][member]));
        run(0.2);
        guests[member].send(AnswerQuestion(guests[member].questions[0].number, true));
        run(0.2);
    }

    void seek(size_t who, ubyte size, bool rated = false)
    {
        guests[who].send(SeekMatch(true, size, rated));
        run(0.2);
    }

    void say(size_t who, bool yes)
    {
        guests[who].send(AnswerQuestion(asked(who).number, yes));
        run(0.2);
    }

    /// Whether they are ready.
    Question asked(size_t who)
    {
        auto those = guests[who].questions.find!(one => one.kind == QuestionKind.match);
        return those.length ? those[0] : Question.init;
    }

    bool fights(size_t who) { return guests[who].area.matchId != home; }

    /// The side of this one falls, by the hand of the test.
    void falls(size_t who)
    {
        auto world = worldOf(who);
        const side = world.unit(UnitId(guests[who].area.you)).side;
        foreach (ref unit; world.units)
            if (unit.side == side)
                unit.health = 1;
    }

    /// Accounts of odd numbers are mages, and strike whoever is left with a point of health.
    void strikes(size_t who, uint request = 1)
    {
        foreach (number, ref unit; guests[who].units)
            if (unit.side != guests[who].units[guests[who].area.you].side)
                guests[who].send(CastSpell(request, spell("ice_lance"), number, 0));
    }

    World worldOf(size_t who) { return cast(World) house.matches.people[who + 1].where.area.state; }
}

unittest // One against one for a rating: 1500 and 1500 become 1662 and 1338, told once it is saved, and again after the next login. A yes twice is one yes
{
    foreach (slow; [false, true])
    {
        auto t = Village(2, slow);
        foreach (ref one; t.guests)
            one.hesitates = true;
        assert(!t.guests[0].ratings.length);                    // nobody has one yet, so there is nothing to tell
        t.seek(0, 1, true);
        t.seek(1, 1, true);
        t.run(slow ? 2 : 0);
        assert(t.guests[0].seeks == SeekState(true, 1, 1, true) && t.asked(0) == Question(t.asked(0).number, QuestionKind.match, "", 60) && t.asked(1).number && !t.fights(0));
        const yes = AnswerQuestion(t.asked(0).number, true);
        t.guests[0].send(yes);
        t.guests[0].send(yes);
        t.guests[0].send(AnswerQuestion(t.asked(1).number, true));          // and nobody says it for another
        t.run(slow ? 3 : 0.5);
        assert(!t.fights(0) && !t.asked(0).number && t.asked(1).number);
        t.say(1, true);
        t.run(slow ? 3 : 0.5);
        assert(t.fights(0) && t.guests[0].area.matchId == t.guests[1].area.matchId && t.guests[0].units.length == 2);
        t.falls(1);
        t.strikes(0);
        t.run(slow ? 3 : 2);
        assert(t.guests[0].match.phase == MatchPhase.over, text(slow, t.guests[0].match));
        assert(t.guests[0].ratings == [RatingRow(1, 1662, 1500, 1, 1)] && t.guests[1].ratings == [RatingRow(1, 1338, 1500, 1, 0)], text(t.guests[0].ratings, t.guests[1].ratings));
        t.run(12);
        assert(!t.fights(0) && t.guests[0].ratings.length == 1);
        t.guests[0] = t.house.login(1);
        t.run(0.5);
        assert(t.guests[0].ratings == [RatingRow(1, 1662, 1662, 1, 1)]);
    }
}

unittest // For practice nobody gets a rating, and it waits for others: those who look for one size or kind do not meet those who look for another
{
    auto t = Village(4);
    t.seek(0, 1);
    t.seek(1, 1, true);
    t.seek(2, 2);
    t.run(5);
    assert(!t.fights(0) && !t.fights(1) && !t.fights(2));
    t.seek(3, 1);
    t.run(0.3);
    assert(t.fights(0) && t.fights(3) && !t.fights(1));
    t.falls(3);
    t.strikes(0);
    t.run(1);
    assert(t.guests[0].match.phase == MatchPhase.over && t.house.characters.played(1) == 1 && !t.guests[0].ratings.length);
}

unittest // A size that there is not, and a party that is too large for it. Whoever asks for something else looks for that instead
{
    auto t = Village(2);
    t.party(0, 1);
    foreach (ref one; t.guests)
        one.notices = null;
    t.seek(0, 4);
    t.seek(0, 1, true);
    assert(t.guests[0].notices.map!(one => one.result).array == [SocialResult.noSuchMatch, SocialResult.partyTooLarge] && !t.guests[0].seeks.on);
    t.seek(0, 2);
    t.seek(0, 2, true);
    assert(t.guests[1].seeks == SeekState(true, 2, 2, true));
}

unittest // A yes after 59 s counts, and whoever has said nothing after 60 does not look any more. The other goes on, and is the first to meet the next
{
    foreach (late; [false, true])
    {
        auto t = Village(3);
        t.guests[1].hesitates = true;
        t.seek(0, 1);
        t.seek(1, 1);
        t.run(late ? 61 : 58.5);
        assert(!t.fights(0) && (t.asked(1).number != 0) == !late);
        if (!late)
        {
            t.say(1, true);
            t.run(0.3);
            assert(t.fights(0) && t.fights(1));
            continue;
        }
        assert(t.guests[0].seeks.on && !t.guests[1].seeks.on);
        t.seek(2, 1);
        t.run(0.3);
        assert(t.fights(0) && t.fights(2) && !t.fights(1));
    }
}

unittest // Two friends against two alone. One of the friends says no, and both look no more. The two alone keep their place, before somebody who came later
{
    auto t = Village(5);
    t.party(0, 1);
    foreach (i; [1, 4])
        t.guests[i].hesitates = true;
    t.seek(0, 2);
    t.seek(2, 2);
    t.seek(3, 2);
    assert(t.asked(1).number && !t.fights(0));
    t.seek(4, 2);
    t.say(1, false);
    foreach (i, on; [false, false, true, true, true])
        assert(t.guests[i].seeks.on == on && !t.fights(i));
    t.guests[1].hesitates = false;
    t.seek(0, 2);
    t.run(0.3);
    assert(t.fights(0) && t.fights(2) && t.fights(3) && !t.fights(4));
    assert(t.guests[0].units[t.guests[0].area.you].side == t.guests[0].units[t.guests[1].area.you].side);
}

unittest // The line of one is lost while they are asked: they look no more, also when they are back. The other goes on
{
    auto t = Village(3);
    t.guests[1].hesitates = true;
    t.seek(0, 1, true);
    t.seek(1, 1, true);
    assert(t.asked(1).number);
    const old = AnswerQuestion(t.asked(1).number, true);
    t.guests[1].link.close();
    t.guests[1] = t.house.login(2);
    t.run(0.5);
    t.guests[1].send(old);
    t.run(0.5);
    assert(!t.fights(0) && !t.fights(1) && t.guests[0].seeks.on && !t.guests[1].seeks.on);
    t.seek(2, 1, true);
    t.run(0.3);
    assert(t.fights(0) && t.fights(2));
}

unittest // Whoever begins a duel while a match waits for them is in the duel, and the match does not begin
{
    auto t = Village(2);
    t.guests[1].hesitates = true;
    t.seek(0, 1);
    t.seek(1, 1);
    assert(t.asked(1).number);
    t.house.matches.stopSeeking(t.house.matches.people[1]);             // what a duel and a mission call first
    t.run(0.2);
    assert(!t.asked(1).number && !t.guests[0].seeks.on && t.guests[1].seeks.on);
}

unittest // Four alone with ratings of their own: the best and the last against the two between them. 600 apart only after 45 s
{
    auto t = Village(5);
    void has(size_t who, ubyte size, double rating)
    {
        t.house.memory.rate(who + 1, Rating(size, Strength(rating, 75), rating, 9, 5));
        t.guests[who].link.close();
        t.guests[who] = t.house.login(cast(ubyte)(who + 1));
    }
    foreach (i, rating; [1600, 1560, 1540, 1500])
        has(i, 2, rating);
    has(0, 1, 1000);
    has(4, 1, 1600);
    t.run(0.5);
    assert(t.guests[0].ratings == [RatingRow(1, 1000, 1000, 9, 5), RatingRow(2, 1600, 1600, 9, 5)], text(t.guests[0].ratings));
    foreach (i; 0 .. 4)
        t.seek(i, 2, true);
    t.run(0.3);
    ubyte sideOf(size_t i) { return t.guests[i].units[t.guests[i].area.you].side; }
    assert(sideOf(0) == sideOf(3) && sideOf(1) == sideOf(2) && sideOf(0) != sideOf(1));

    auto s = Village(2);
    s.house.memory.rate(1, Rating(1, Strength(1000, 75), 1000, 9, 5));
    s.house.memory.rate(2, Rating(1, Strength(1600, 75), 1600, 9, 5));
    foreach (i; 0 .. 2)
    {
        s.guests[i].link.close();
        s.guests[i] = s.house.login(cast(ubyte)(i + 1));
    }
    s.run(0.5);
    s.seek(0, 1, true);
    s.seek(1, 1, true);
    s.run(44);
    assert(!s.fights(0));
    s.run(1.2);
    assert(s.fights(0) && s.fights(1));
}

unittest // The line is lost after each step of the way in, and in the fight: the same unit afterwards, and the one who came last has the seat
{
    enum Cut { hello, welcome, characters, play, area, fight }
    foreach (slow; [false, true])
        foreach (cut; Cut.min .. cast(Cut)(Cut.max + 1))
        {
            auto t = Village(2, slow);
            t.seek(0, 1, true);
            t.seek(1, 1, true);
            t.run(slow ? 4 : 0.5);
            const match = t.guests[0].area.matchId, unit = t.guests[0].area.you;
            assert(t.fights(0) && unit);
            t.guests[0].link.close();
            // the first try to come back is cut off
            auto lost = t.house.connect(slow);
            bool isFar()
            {
                final switch (cut)
                {
                case Cut.hello: return true;
                case Cut.welcome: return lost.got(Opcode.welcome) > 0;
                case Cut.characters: return lost.got(Opcode.characters) > 0;
                case Cut.play: return lost.got(Opcode.characters) > 0;
                case Cut.area: return lost.got(Opcode.enterArea) > 0;
                case Cut.fight: return lost.got(Opcode.snapshot) > 5;
                }
            }
            lost.send(Hello(protocolHash, 1, [1]));
            if (cut >= Cut.play)
                lost.send(PlayCharacter(1, mage.value));
            foreach (_; 0 .. 600)
            {
                t.guests[0].link = null;
                t.house.run(1 / 60.0, &lost, &t.guests[1]);
                if (isFar)
                    break;
            }
            assert(isFar, text(cut));
            lost.link.close();
            t.guests[0] = t.house.login(1, slow);
            t.run(slow ? 4 : 0.5);
            assert(t.guests[0].area.matchId == match && t.guests[0].area.you == unit && t.guests[0].units.length == 2, text(slow, cut));
            t.falls(1);
            t.strikes(0);
            t.run(slow ? 3 : 2);
            assert(t.guests[0].match.phase == MatchPhase.over && t.guests[0].ratings.length == 1 && t.guests[0].ratings[0].rating == 1662, text(slow, cut, t.guests[0].match, t.guests[0].ratings));
        }
}

unittest // Whoever leaves and does not come back loses with their side, and hears of it when they come. When nobody is left for 30 s nothing changes
{
    foreach (all; [false, true])
    {
        auto t = Village(2);
        t.seek(0, 1, true);
        t.seek(1, 1, true);
        t.run(0.5);
        assert(t.fights(0));
        t.guests[1].link.close();
        t.guests[1].link = null;
        if (all)
        {
            t.guests[0].link.close();
            t.guests[0].link = null;
            t.run(32);
            assert(!t.house.matches.count && !t.house.records.asked.count!(one => one.kind == Request.Kind.matchEnded));
        }
        else
        {
            auto world = t.worldOf(0);
            foreach (ref unit; world.units)
                unit.health = unit.side == world.unit(UnitId(t.guests[0].area.you)).side ? 1000 : 1;
            t.strikes(0);
            t.run(1);
            assert(t.guests[0].ratings.length == 1 && t.guests[0].ratings[0].won == 1);
        }
        t.guests[1] = t.house.login(2);
        t.run(1);
        assert(all ? !t.guests[1].ratings.length : t.guests[1].ratings == [RatingRow(1, 1338, 1338, 1, 0)]);
    }
}
