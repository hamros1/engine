/// Duels around a flag, with guests who speak to a whole server. They stand at 0 and at 5 yards in turn, on the test's own level ground, so the flag stands at 2.5.
/// The rows are the real ones: 50 and 40 yards, 10 s, 3 s before and after it, four at once, 20 yards apart. One runs 7 yards a second.
module engine.server.test.flags;

import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.game.defs : MapId, ModeId;
import engine.game.unit : Body;
import engine.protocol;
import engine.protocol.units : decodePosition;
import engine.server.arearows;
import engine.server.duelrows : DuelPlace, duelPlaceOf;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : all, any, canFind, count, equal, filter, find, map, sort;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.range : iota;

private AreaPlan flagPlan()
{
    auto rows = areaRows;
    auto area = rows.areas.find!(row => row.id == AreaId(21))[0], kind = rows.kinds.find!(row => row.id == area.kind)[0];
    assert(kind.entry == AreaEntry.flag && area.mode == ModeId(5) && kind.startMs == 3000 && kind.restMs == 3000);
    return AreaPlan(area, kind, null, null, null, null, duelPlaceOf(rows.duelPlaces, area.id, null));
}

private enum string[] names = ["Anna", "Bodil", "Carl", "Doris", "Erik", "Frida", "Gert", "Hanna", "Ivar", "Jenny"];

private struct Village
{
    House house;
    Guest[] guests;

    this(size_t count, const AreaPlan[] more = null)
    {
        const plan = flagPlan;
        assert(!plan.problem, plan.problem);
        house = House.open(GateRules.init, true, null, false, null, names, plan ~ more);
        foreach (i; 0 .. count)
            guests ~= house.login(cast(ubyte)(i + 1));
        run(0.3);
        foreach (ref guest; guests)
            guest.notices = null;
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

    /// Holds these keys for so many steps, looking along x, and then stands.
    void walk(size_t who, Flags!MoveButton keys, uint steps)
    {
        foreach (i; 0 .. steps + 1)
        {
            guests[who].send(MoveInput(++guests[who].steps, 0, [Input(i < steps ? keys : Flags!MoveButton.init, 0)]));
            if (i % 60 == 0)
                foreach (ref guest; guests)
                    guest.send(Ping(1, 1));                 // after 10 s of silence the line is cut
            run(1 / 60.0);
        }
        run(0.1);
    }

    Vec3 at(size_t who)
    {
        const place = guests[who].self;
        return Vec3(place[0], place[1], place[2]);
    }

    void challenge(size_t who, string name)
    {
        guests[who].send(Challenge(name));
        run(0.1);
    }

    void answer(size_t who, bool yes)
    {
        guests[who].send(AnswerQuestion(guests[who].questions[0].number, yes));
        run(0.2);
    }

    /// The first two fight, and the countdown is over.
    void begin()
    {
        challenge(0, "bodil");
        assert(guests[1].questions.length == 1, text(guests[0].notices));
        answer(1, true);
        assert(atFlag(0) && atFlag(1));
        run(3.1);
        foreach (ref guest; guests)
            guest.notices = null;
    }

    bool atFlag(size_t who) { return guests[who].area.mode == 5; }

    SocialResult[] results(size_t who)
    {
        auto got = guests[who].notices.map!(one => one.result).array;
        guests[who].notices = null;
        return got;
    }

    /// Anna strikes from afar until Bodil can no more.
    void fight()
    {
        static uint request = 1000;
        foreach (_; 0 .. 200)
        {
            if (guests[0].match.phase == MatchPhase.over)
                return;
            guests[0].send(CastSpell(++request, spell("ice_lance"), cast(ushort)(3 - guests[0].area.you), guests[0].area.tick));
            foreach (ref guest; guests)
                guest.send(Ping(1, 1));                     // whoever is silent hears no places
            foreach (i; 0 .. 16)
                if (guests[0].match.phase != MatchPhase.over)
                    run(0.1);
        }
        assert(0, "nobody falls");
    }
}

private enum ahead = Flags!MoveButton(MoveButton.forward), back = Flags!MoveButton(MoveButton.back), left = Flags!MoveButton(MoveButton.left);

unittest // A flag comes down between the two when one is asked, for everybody. A no takes it away, and so does a minute, taking it back, and one who leaves
{
    auto t = Village(3);
    t.challenge(0, "bodil");
    foreach (ref guest; t.guests)
    {
        assert(guest.flags.length == 1);
        const flag = guest.flags.values[0];
        assert(flag.state == FlagState.standing && abs(flag.position[0] - 2.5f) < 0.01f && abs(flag.position[2]) < 0.05f && !flag.yours);
        assert(flag.sides == [DuelSide("Anna", 1), DuelSide("Bodil", 2)], text(flag.sides));
    }
    t.answer(1, false);
    assert(t.guests.all!((ref guest) => !guest.flags.length) && t.results(0) == [SocialResult.challenged, SocialResult.declined]);
    t.run(10.1);
    t.challenge(0, "bodil");
    t.guests[0].send(Forfeit());                            // taken back
    t.run(0.1);
    assert(!t.guests[2].flags.length && !t.guests[1].questions.length && t.results(0) == [SocialResult.challenged, SocialResult.duelOff]);
    t.challenge(0, "bodil");                                // and then the wait of 10 s begins as after a no
    assert(!t.guests[2].flags.length && !t.guests[1].questions.length && t.results(0) == [SocialResult.saidNo]);
    t.run(10.1);
    t.challenge(0, "bodil");
    t.guests[1].send(Forfeit());                            // is a no
    t.run(0.1);
    assert(!t.guests[2].flags.length && t.results(0) == [SocialResult.challenged, SocialResult.declined]);
    t.run(10.1);
    t.challenge(0, "bodil");
    t.run(61);
    assert(!t.guests[2].flags.length && t.results(0) == [SocialResult.challenged, SocialResult.duelOff]);
    t.run(10.1);
    t.challenge(0, "bodil");
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    t.run(0.2);
    assert(!t.guests[2].flags.length && t.results(0) == [SocialResult.challenged, SocialResult.duelOff]);
}

unittest // They begin where they stood, whole, and see whoever stands around, who sees them. Nobody outside can reach in
{
    auto t = Village(3);
    const village = t.guests[2].area.matchId;
    t.guests[0].send(CastSpell(1, spell("icy_veins"), 0, t.guests[0].area.tick));     // it recharges when they are asked
    t.run(1.6);
    assert(t.guests[0].got(Opcode.castAnswer) == 1 && t.guests[0].answered == CastResult.done);
    t.challenge(0, "bodil");
    t.answer(1, true);
    assert(t.atFlag(0) && t.atFlag(1) && t.guests[0].match.startsInMs == 3000 && t.guests[0].area.map == t.guests[2].area.map);
    t.run(3.1);
    assert(abs(t.at(0).x) < 0.01f && abs(t.at(1).x - 5) < 0.01f, text(t.at(0), t.at(1)));
    foreach (i; 0 .. 2)
    {
        assert(t.guests[i].flags.values[0].yours && t.guests[i].units.length == 3, text(t.guests[i].units.keys));
        const crowd = t.guests[i].units.keys.filter!(id => isCrowd(id)).array;
        assert(crowd.length == 1 && t.guests[i].units[crowd[0]].name == "Carl");
        foreach (id, unit; t.guests[i].units)
            assert(unit.health == unit.maxHealth && !unit.auras.length);
    }
    auto on = &t.guests[2];
    assert(on.area.matchId == village && on.units[1001].name == "Anna" && on.units[1002].name == "Bodil" && !on.flags.values[0].yours);
    // the same again at once: nothing of it recharges any more
    const before = t.guests[0].got(Opcode.castAnswer);
    t.guests[0].send(CastSpell(2, spell("icy_veins"), 0, t.guests[0].area.tick));
    t.run(0.2);
    assert(t.guests[0].got(Opcode.castAnswer) > before && t.guests[0].answered == CastResult.done, text(t.guests[0].answered));
    // Carl heals or strikes one of them: there is no such unit where he is
    const health = on.vitals.get(1002, Vitals.init);
    on.send(CastSpell(5, spell("ice_lance"), 1002, on.area.tick));
    t.run(0.5);
    assert(on.answered != CastResult.done && on.vitals.get(1002, Vitals.init) == health);
}

unittest // What Carl does is seen from inside the duel, where he runs
{
    auto t = Village(3);
    t.begin;
    const id = t.guests[0].units.keys.find!(one => isCrowd(one))[0];
    t.walk(2, ahead, 60);                                   // 7 yards from where he stood, at 0
    t.run(0.2);
    const seen = t.guests[0].moves.movers.find!(one => one.unit == id);
    assert(seen.length && abs(decodePosition(seen[0].position, t.guests[0].area.origin)[0] - 7) < 0.2f, text(t.guests[0].moves));
}

unittest // The end at 1 health: the flag falls towards whoever lost, everybody is told by name, and 3 s later both stand where it ended, whole
{
    auto t = Village(3);
    const village = t.guests[2].area.matchId;
    t.begin;
    t.walk(0, left, 120);                                   // 14 yards to the left
    t.fight;
    t.run(0.1);                                             // places are told every few steps
    auto on = &t.guests[2];
    assert(on.vitals[1002].health == 1 && on.moves.movers.canFind!(one => one.unit == 1002 && one.flags.has(MoverFlag.yielded) && !one.flags.has(MoverFlag.alive)), text(on.moves));
    foreach (ref guest; t.guests)
    {
        const flag = guest.flags.values[0];
        assert(flag.state == FlagState.fallen && flag.end == DuelEnd.defeated && flag.sides == [DuelSide("Anna", 1), DuelSide("Bodil", 2)]);
        assert(!flag.facing && !guest.notices.length);      // Bodil stands along x from it
    }
    t.run(2.5);
    assert(t.atFlag(0));
    t.run(0.8);
    assert(!t.atFlag(0) && !t.atFlag(1) && t.guests[0].area.matchId == village && !on.flags.length);
    assert(on.units.length == 3 && !on.units.keys.any!(id => id > watchedFrom));
    foreach (id, unit; on.units)
        assert(unit.health == unit.maxHealth);
    const stood = t.guests[0].units[t.guests[0].area.you].position;
    assert(abs(stood[0]) < 0.01f && abs(stood[1] - 14) < 0.2f, text(stood));
    t.challenge(0, "bodil");                                // √(14² + 5²) = 14.9 yards apart
    assert(t.results(0) == [SocialResult.tooFar]);
    t.walk(0, Flags!MoveButton(MoveButton.right), 60);      // and 8.6
    t.begin;                                                // once more
    assert(on.flags.values[0].state == FlagState.standing);
}

unittest // Bodil runs from 5 to more than 52.5: 10 s to come back, told once. She does, and the second time she does not
{
    auto t = Village(3);
    t.begin;
    t.walk(1, ahead, 60 * 7);                               // 49 yards: she stands at 54
    assert(t.guests[1].borders.length == 1 && t.guests[1].borders[0].leftMs == 10_000 && !t.guests[0].borders.length, text(t.guests[1].borders, t.at(1)));
    t.walk(1, Flags!MoveButton(MoveButton.back), 60 * 3);   // 4.5 yards a second: 13.5 back
    assert(t.guests[1].borders.length == 2 && !t.guests[1].borders[1].leftMs && !t.guests[2].flags.values[0].end);
    t.walk(1, ahead, 60 * 3);
    assert(t.guests[1].borders.length == 3);
    t.run(10.5);
    foreach (ref guest; t.guests)
        assert(guest.flags.values[0].end == DuelEnd.fled && guest.flags.values[0].sides[1].name == "Bodil");
    t.run(3);
    assert(!t.atFlag(1) && t.guests[1].units[t.guests[1].area.you].position[0] > 55);
}

unittest // Giving up in the middle of it, and while it counts down
{
    foreach (early; [false, true])
    {
        auto t = Village(3);
        if (early)
        {
            t.challenge(0, "bodil");
            t.answer(1, true);
        }
        else
            t.begin;
        t.guests[0].send(Forfeit());
        t.run(early ? 3.2 : 0.2);
        assert(t.guests[2].flags.values[0].end == DuelEnd.defeated && t.guests[2].flags.values[0].sides[1].name == "Anna");
    }
}

unittest // Four flags at once, 20 yards apart, and a duel sees the others
{
    auto t = Village(10);
    t.challenge(0, "Bodil");
    t.challenge(2, "Doris");
    assert(t.results(2) == [SocialResult.flagTaken]);
    t.answer(1, true);
    foreach (i; 2 .. 10)                                    // each pair 21 yards farther to the left than the one before
        t.walk(i, left, cast(uint)(i / 2) * 180);
    foreach (pair; 1 .. 4)
    {
        t.challenge(pair * 2, names[pair * 2 + 1]);
        assert(t.results(pair * 2) == [SocialResult.challenged], text(pair));
        t.answer(pair * 2 + 1, true);
    }
    t.challenge(8, "Jenny");
    assert(t.results(8) == [SocialResult.flagTaken] && t.guests[8].flags.length == 4);
    t.run(0.3);
    const seen = t.guests[8].units.keys.filter!(id => isWatched(id)).array;
    assert(seen.length == 8, text(seen));
    const others = t.guests[0].units.keys.filter!(id => isWatched(id) && !isCrowd(id)).array;
    assert(others.length == 6 && t.guests[0].units.keys.count!(id => isCrowd(id)) == 2, text(t.guests[0].units.keys));
    assert(t.guests[0].flags.length == 4 && t.guests[0].flags.values.count!(flag => flag.yours) == 1);
}

unittest // Whoever comes later sees the flag as it stands, and whoever comes back to their duel is told of it and of the border
{
    auto t = Village(3);
    t.begin;
    t.guests ~= t.house.login(4);
    t.run(0.3);
    assert(t.guests[3].flags.length == 1 && 1001 in t.guests[3].units);
    t.walk(1, ahead, 60 * 7);
    t.guests[1].link.close();
    t.run(1);
    assert(t.guests[2].units.length == 4);
    t.guests[1] = t.house.login(2);
    t.run(0.3);
    assert(t.atFlag(1) && t.guests[1].flags.values[0].yours && t.guests[1].borders.length == 1 && t.guests[1].borders[0].leftMs < 9000, text(t.guests[1].borders));
    // and if she stays away she has fled, though nobody plays her
    t.guests[1].link.close();
    t.run(10);
    assert(t.guests[2].flags.values.all!(flag => flag.end == DuelEnd.fled));
}

unittest // Logging out at the start: the other wins against one who stands there. If both go, their flag goes too
{
    auto t = Village(3);
    t.begin;
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    t.run(0.2);
    t.guests = [t.guests[0], t.guests[2]];
    t.fight;
    assert(t.guests[1].flags.values[0].end == DuelEnd.defeated);
    t.run(3.5);
    assert(!t.atFlag(0) && !t.guests[1].flags.length);

    auto both = Village(3);
    both.begin;
    foreach (i; 0 .. 2)
        both.guests[i].send(Goodbye(GoodbyeReason.leaving));
    both.guests = [both.guests[2]];
    both.run(32);
    assert(!both.guests[0].flags.length && both.guests[0].units.length == 1, text(both.guests[0].units.keys));
}

unittest // A match looked for is forgotten, none begins in the middle of it, and a party can form
{
    auto t = Village(3);
    t.guests[1].send(SeekMatch(true));
    t.run(0.1);
    t.begin;
    assert(!t.guests[1].seeks.on);
    t.guests[1].send(SeekMatch(true));
    t.guests[2].send(SeekMatch(true));
    t.run(1);
    assert(!t.guests[1].seeks.on && t.atFlag(1) && t.house.matches.count == 0);
    t.guests[2].send(PartyWish(PartyAct.invite, "Bodil"));
    t.run(0.1);
    t.answer(1, true);
    assert(t.guests[1].party.members.length == 2 && t.atFlag(1));
    t.guests[2].send(SeekMatch(false));
    // while a question waits a match takes one of them: the flag goes
    auto asks = Village(3);
    asks.guests[1].send(SeekMatch(true));
    asks.challenge(0, "Bodil");
    asks.guests[2].send(SeekMatch(true));
    asks.run(1);
    assert(asks.guests[1].area.mode == 1 && !asks.guests[0].flags.length && asks.results(0) == [SocialResult.challenged, SocialResult.duelOff]);
}

unittest // Whoever walks away before the yes is too far, and in a place without flagDuels nobody can
{
    auto t = Village(2);
    t.challenge(0, "bodil");
    t.walk(1, ahead, 60 * 2);
    t.answer(1, true);
    assert(!t.atFlag(1) && t.results(1) == [SocialResult.tooFar] && !t.guests[0].flags.length);

    auto none = Village(2);
    (cast(AreaPlan*) none.house.matches.maker.first(AreaEntry.login)).area.flagDuels = false;
    none.challenge(0, "bodil");
    assert(none.results(0) == [SocialResult.noRing]);
}

unittest // Whoever hides cannot challenge
{
    auto t = Village(2);
    t.guests[1].send(CastSpell(1, spell("stealth"), 0, t.guests[1].area.tick));     // Bodil is a rogue
    t.run(0.3);
    assert(t.guests[1].answered == CastResult.done, text(t.guests[1].answered));
    t.challenge(1, "anna");
    assert(t.results(1) == [SocialResult.isHidden] && !t.guests[0].flags.length && !t.guests[0].questions.length);
}

unittest // Carl walks for 14 s, and whoever duels hears of it 20 times in each second, by a clock that goes on: while it counts down, while they fight, and when it is over
{
    auto t = Village(3);
    t.challenge(0, "bodil");
    t.answer(1, true);
    uint last, phases;
    float before = float.nan;
    foreach (step; 0 .. 60 * 6)
    {
        if (step == 60 * 4)
            t.guests[0].send(Forfeit());
        t.guests[2].send(MoveInput(++t.guests[2].steps, 0, [Input(ahead, 0)]));
        if (step % 60 == 0)
            foreach (ref guest; t.guests)
                guest.send(Ping(1, 1));
        const heard = t.guests[0].got(Opcode.watchedMoves);
        t.run(1 / 60.0);
        phases |= 1 << t.guests[0].match.phase;
        if (t.guests[0].got(Opcode.watchedMoves) == heard)
            continue;
        const now = t.guests[0].moves, carl = now.movers.find!(one => isCrowd(one.unit))[0];
        const x = decodePosition(carl.position, t.guests[0].area.origin)[0];
        if (step > 30)
            assert(now.tick - last == 3 && abs(x - before - 0.35f) < 0.03f, text(step, " ", last, " ", now.tick, " ", before, " ", x));     // 7 yards a second
        last = now.tick;
        before = x;
    }
    assert(phases == (1 << MatchPhase.waiting | 1 << MatchPhase.running | 1 << MatchPhase.over), text(phases));
}

unittest // A word is heard over the edge of a duel, within 25 yards, by the number that the listener has for the speaker. So is that of whoever has lost and kneels
{
    auto t = Village(3);
    t.begin;
    void hears(size_t speaker, SpeakKind kind, bool[3] who)
    {
        foreach (ref guest; t.guests)
            guest.heard = null;
        t.guests[speaker].send(Speak(kind, null, "hej"));
        t.run(0.1);
        foreach (i, ref guest; t.guests)
        {
            assert(guest.heard.length == who[i], text(speaker, " ", i, " ", guest.heard));
            if (who[i])
                assert(guest.units[guest.heard[0].unit].name == names[speaker]);
        }
    }
    hears(0, SpeakKind.say, [true, true, true]);
    hears(2, SpeakKind.say, [true, true, true]);
    t.guests[1].send(Forfeit());
    t.run(0.2);
    assert(t.guests[0].match.phase == MatchPhase.over);
    hears(1, SpeakKind.say, [true, true, true]);
    t.run(3.5);
    t.walk(2, ahead, 60 * 5);                               // 35 yards
    t.challenge(0, "bodil");
    t.answer(1, true);
    hears(2, SpeakKind.say, [false, false, true]);
    hears(2, SpeakKind.yell, [true, true, true]);
}

/// 60 yards to the left of where they stand, for whoever is within 15 yards of its middle.
private AreaPlan ring()
{
    import engine.server.duelrows : DuelPlaceDef;
    auto rows = areaRows;
    auto area = rows.areas.find!(row => row.id == AreaId(8))[0], kind = rows.kinds.find!(row => row.id == area.kind)[0];
    area.map = rows.areas[1].map;
    return AreaPlan(area, kind, flatGround, [Body(Vec3(0, 60, 0), 0), Body(Vec3(20, 60, 0), PI)], null, null, DuelPlace(DuelPlaceDef(1, area.id, "ring", 15), Body(Vec3(5, 60, 0))));
}

unittest // A duel in the ring is seen from the flag, whichever begins first
{
    foreach (ringFirst; [true, false])
    {
        auto t = Village(5, [ring]);
        foreach (i; 2 .. 4)
            t.walk(i, left, 60 * 8 + 20);                   // 58 yards
        foreach (isRing; [ringFirst, !ringFirst])
        {
            t.challenge(isRing ? 2 : 0, isRing ? "Doris" : "Bodil");
            t.answer(isRing ? 3 : 1, true);
        }
        t.run(4);
        assert(t.atFlag(0) && t.guests[2].area.mode && !t.atFlag(2), text(t.results(2)));
        foreach (i; [0, 1, 4])
            assert(t.guests[i].units.byValue.map!(unit => unit.name).array.sort.equal(names[0 .. 5]), text(ringFirst, i, t.guests[i].units.byValue.map!(unit => unit.name)));
    }
}
