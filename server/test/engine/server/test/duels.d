/// Duels in the middle of a village, with guests who speak to a whole server. They stand at 0 and at 5 yards in turn, one challenges within 10, the ring is
/// the test's own flat ground with 0 and 20, and its two are 1001 and 1002 for whoever looks on. The way back is 6 s after the end.
module engine.server.test.duels;

import engine.core.math : Vec3;
import engine.game.defs : MatchEnd, ModeId;
import engine.game.unit : Body;
import engine.protocol;
import engine.server.arearows;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : all, any, canFind, count, find, map;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.range : iota;

private struct Village
{
    House house;
    Guest[] guests;

    this(size_t count, float yards = 10, float apart = 20)
    {
        auto rows = areaRows;
        AreaKindDef kind = rows.kinds[0];
        kind.id = AreaKindId(4);
        kind.entry = AreaEntry.challenge;
        kind.startMs = kind.aloneMs = 0;
        kind.sight = 100;
        kind.sightEnds = 110;
        kind.restMs = 6000;
        kind.challengeYards = yards;
        AreaDef ring = {id: AreaId(8), kind: kind.id, map: rows.areas[1].map, mode: rows.areas[0].mode, perSide: 1};
        const AreaPlan beyond = {area: ring, kind: kind, map: flatGround, starts: [Body(Vec3(0, 0, 0), 0), Body(Vec3(apart, 0, 0), PI)]};
        assert(!beyond.problem, beyond.problem);
        house = House.open(GateRules.init, true, null, false, null, ["Anna", "Bodil", "Carl", "Doris", "Erik"], [beyond]);
        foreach (i; 0 .. count)
            come(cast(ubyte)(i + 1));
        run(0.3);
        foreach (ref guest; guests)
            guest.notices = null;
    }

    void come(ubyte account)
    {
        guests ~= house.login(account);
    }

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

    void challenge(size_t who, string name)
    {
        guests[who].send(Challenge(name));
        run(0.1);
    }

    /// The first two fight.
    void begin()
    {
        challenge(0, "bodil");
        assert(guests[1].questions.length == 1, text(guests[0].notices));
        guests[1].send(AnswerQuestion(guests[1].questions[0].number, true));
        run(0.2);
        assert(inRing(0) && inRing(1));
    }

    bool inRing(size_t who)
    {
        return guests[who].area.mode != 0;
    }

    /// Anna strikes from afar, again and again.
    void strike()
    {
        static uint request = 100;
        const other = guests[0].area.you == 1 ? 2 : 1;
        guests[0].send(CastSpell(++request, spell("ice_lance"), cast(ushort) other, guests[0].area.tick));
        run(1.6);
    }

    /// Until one of them lies there. Gives the seconds.
    double fight()
    {
        double seconds = 0;
        for (; guests[0].match.phase != MatchPhase.over; seconds += 1.6)
        {
            assert(seconds < 300, "nobody falls");
            strike();
        }
        return seconds;
    }
}

private SocialResult[] results(ref Guest guest)
{
    auto all = guest.notices.map!(one => one.result).array;
    guest.notices = null;
    return all;
}

unittest // Asked, a no, too early, and a yes: both are in the ring, and whoever looks on sees them there and nobody else
{
    auto t = Village(3);
    const village = t.guests[2].area.matchId;
    t.challenge(0, "bodil");
    assert(t.guests[0].notices == [SocialNotice(SocialResult.challenged, "Bodil")] && t.guests[1].questions == [Question(1, QuestionKind.duel, "Anna", 60)], text(t.guests[0].notices, t.guests[1].questions));
    t.guests[0].notices = null;
    t.challenge(2, "Bodil");
    t.guests[1].send(AnswerQuestion(1, false));
    t.run(0.1);
    assert(t.guests[2].results == [SocialResult.isAsked] && t.guests[0].results == [SocialResult.declined] && !t.guests[1].questions.length);
    t.challenge(0, "Bodil");
    assert(t.guests[0].results == [SocialResult.saidNo]);
    t.run(10);
    t.begin;
    auto erik = &t.guests[2];
    assert(erik.area.matchId == village && erik.units.length == 3, text(erik.units.keys));          // and no longer Anna and Bodil beside them
    assert(erik.units[1001].name == "Anna" && erik.units[1002].name == "Bodil" && erik.units[1001].side == erik.units[1002].side && erik.units[1001].side == erik.units[erik.area.you].side);
    assert(erik.units[1001].position[0] == 0 && erik.units[1002].position[0] == 20 && erik.units[1001].tick >= erik.area.tick);
    assert(!erik.got(Opcode.matchState));
    assert(t.guests[0].units.length == 2 && t.guests[1].units.length == 2);
}

unittest // Only what is public: every blow and what is left of whom, and where they stand, but no cooldowns and no answers
{
    auto t = Village(3);
    t.begin;
    auto on = &t.guests[2];
    const before = on.got(Opcode.watchedMoves);
    t.strike;
    assert(on.hits.length == 2 && on.hits.all!(hit => hit.source == 1001 && hit.target == 1002) && on.hits[0].amount > 0 && !on.hits[1].amount, text(on.hits));      // the blow, and what it lays on her
    assert(on.hits[0].amount == t.guests[1].hits[0].amount && on.vitals[1002].health == on.units[1002].maxHealth - on.hits[0].amount, text(on.vitals));
    assert(on.vitals[1002].comboPoints == 0 && !on.got(Opcode.castAnswer) && !on.got(Opcode.cooldowns));
    assert(on.got(Opcode.watchedMoves) - before == 32 && on.moves.movers.map!(one => one.unit).array == [ushort(1001), ushort(1002)]);      // 1.6 s, 20 in each
    // where they stand is counted from the corner of the listener's own place
    import engine.protocol.units : decodePosition;
    assert(decodePosition(on.moves.movers[1].position, on.area.origin)[0] == 20);
}

unittest // Whoever comes later sees how it stands by then, and whoever comes back does too
{
    auto t = Village(3);
    t.begin;
    t.strike;
    t.come(4);
    t.run(0.3);
    const left = t.guests[2].vitals[1002].health;
    assert(t.guests[3].units.length == 4 && t.guests[3].units[1002].health == left, text(t.guests[3].units));
    t.guests[2].send(Goodbye(GoodbyeReason.leaving));
    t.run(0.2);
    t.guests[2] = t.house.login(3);
    t.run(0.3);
    assert(t.guests[2].units[1002].health == left && t.guests[2].units.length == 4);
}

unittest // The end: everybody hears who has won, and 6 s later the two stand where they stood, whole, and nothing of the duel is left
{
    auto t = Village(3);
    const village = t.guests[2].area.matchId;
    t.begin;
    foreach (ref guest; t.guests)
        guest.notices = null;
    t.fight;
    foreach (ref guest; t.guests)
        assert(guest.notices == [SocialNotice(SocialResult.wonDuel, "Anna")], text(guest.notices));
    auto on = &t.guests[2];
    assert(on.vitals[1002].health == 0 && 1002 in on.units);
    t.run(6.5);
    assert(t.guests[0].area.matchId == village && t.guests[1].area.matchId == village && !t.inRing(0));
    assert(on.units.length == 3 && !on.units.keys.any!(id => id > watchedFrom), text(on.units.keys));
    foreach (id, unit; on.units)
        assert(unit.health == unit.maxHealth);
    assert(t.guests[0].units[t.guests[0].area.you].position[0] == 0 && t.guests[1].units[t.guests[1].area.you].position[0] == 5);
    // and once more, since the ring is free again
    t.begin;
    assert(on.units.length == 3 && 1001 in on.units);
}

unittest // One ring: while two fight in it nobody else can. Both asking each other is a yes
{
    auto t = Village(5);
    t.begin;
    t.challenge(2, "Doris");
    assert(t.guests[2].results == [SocialResult.ringTaken]);
    t.challenge(2, "Anna");
    t.challenge(2, "Carl");
    t.challenge(2, "Nobody");
    assert(t.guests[2].results == [SocialResult.memberAway, SocialResult.yourself, SocialResult.notPlaying]);
    t.fight;
    t.run(6.5);
    t.guests[2].results;
    t.challenge(2, "Doris");
    t.challenge(3, "Carl");
    assert(t.inRing(2) && t.inRing(3) && !t.guests[3].questions.length);
}

unittest // Too far away for it: Bodil stands 5 yards from Anna. And one who leaves while they are asked takes the question away
{
    auto far = Village(2, 4);
    far.challenge(0, "Bodil");
    assert(far.guests[0].results == [SocialResult.tooFar]);
    auto t = Village(2);
    t.challenge(0, "Bodil");
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    t.run(0.2);
    assert(t.guests[0].results == [SocialResult.challenged, SocialResult.duelOff]);
    // no answer for a minute is a no
    auto late = Village(2);
    late.challenge(0, "Bodil");
    late.run(61);
    assert(late.guests[0].results == [SocialResult.challenged, SocialResult.duelOff] && !late.guests[1].questions.length);
}

unittest // Whoever is looking for a match and then fights a duel looks for none any more
{
    auto t = Village(2);
    t.guests[1].send(SeekMatch(true, 1, 1));
    t.run(0.1);
    assert(t.guests[1].seeks.on);
    t.begin;
    assert(!t.guests[1].seeks.on);
}

unittest // The same while a match waits for them. The question is gone, and the other one looks on and is told so
{
    auto t = Village(3);
    foreach (i; 1 .. 3)
    {
        t.guests[i].hesitates = true;
        t.guests[i].send(SeekMatch(true, 1, 1));
    }
    t.run(0.2);
    assert(t.guests[1].questions.length == 1 && t.guests[2].questions.length == 1 && t.guests[2].seeks.asked == 2);
    t.challenge(0, "Bodil");
    t.guests[1].send(AnswerQuestion(t.guests[1].questions.find!(one => one.kind == QuestionKind.duel)[0].number, true));
    t.run(0.2);
    assert(t.inRing(0) && t.inRing(1) && !t.inRing(2));
    assert(!t.guests[1].questions.length && !t.guests[1].seeks.on && !t.guests[2].questions.length);
    assert(t.guests[2].seeks == SeekState(true, 1, 1, 1) && t.guests[2].results == [SocialResult.matchOff]);
}

unittest // Whoever hides is hidden from everybody outside too, and comes back without what hid them. The Rogue's Stealth, 1784
{
    auto t = Village(3);
    t.begin;
    t.guests[1].send(CastSpell(1, spell("stealth"), 0, t.guests[1].area.tick));
    t.run(0.5);
    auto on = &t.guests[2];
    assert(1001 in on.units && 1002 !in on.units, text(on.units.keys));
    assert(on.moves.movers.map!(one => one.unit).array == [ushort(1001)]);
    // whoever comes now is told of nobody either
    t.come(4);
    t.run(0.3);
    assert(1001 in t.guests[3].units && 1002 !in t.guests[3].units);
    t.guests[1].send(CancelAura(spell("stealth")));
    t.run(0.5);
    foreach (ref guest; t.guests[2 .. 4])
        assert(1002 in guest.units && !guest.units[1002].auras.length, text(guest.units.keys));
}

unittest // One loses the line for a second and comes back into the ring. Whoever looks on sees both all the while
{
    auto t = Village(3);
    t.begin;
    t.guests[0].link.close();
    t.run(1);
    assert(t.guests[2].units.length == 3);
    t.guests[0] = t.house.login(1);
    t.run(0.3);
    assert(t.inRing(0) && t.guests[0].units.length == 2 && t.guests[2].units.length == 3);
}
