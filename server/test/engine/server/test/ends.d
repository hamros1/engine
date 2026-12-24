/// The end of a match is told once, and counts once for everybody who took part. The receipt is (run, area) and the account.
module engine.server.test.ends;

import engine.game.world : Verdict, World;
import engine.protocol;
import engine.server.arearows : AreaEntry;
import engine.server.characters;
import engine.server.characters : Characters;       // and not the message
import engine.server.characters.memory : Memory;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : filter, map;
import std.array : array;

private const(AreaEnd)[] endsIn(ref House house)
{
    return house.records.asked.filter!(one => one.kind == Request.Kind.matchEnded).map!(one => one.end).array;
}

unittest // Two play, and one wins. It is told when it ends and not when they go, whether the other stays, comes back in the 10 s after it, or is gone.
{
    enum Loser { stays, returns, isGone }
    foreach (loser; [Loser.stays, Loser.returns, Loser.isGone])
    {
        auto house = House.open(GateRules.init, true);
        auto one = house.login(1), other = house.login(2);
        void pass(uint seconds)
        {
            foreach (_; 0 .. seconds)
            {
                one.send(Ping(1, 0));                       // or the gate thinks that nobody is there
                if (loser != Loser.isGone)
                    other.send(Ping(1, 0));
                house.run(1, &one, &other);
            }
        }
        house.run(0.5, &one, &other);
        const home = one.area.matchId;
        one.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(true, 1, 1));
        house.run(0.5, &one, &other);
        const match = one.area.matchId;
        assert(match != home && other.area.matchId == match && !endsIn(house).length);
        auto world = cast(World) house.matches.stateOf(1);
        world.unit(second).health = 1;
        world.verdicts = [Verdict.won, Verdict.home];           // nothing asks for them in this mode, but they are told
        if (loser != Loser.stays)
        {
            other.send(Goodbye(GoodbyeReason.leaving));
            house.run(0.1, &one);
        }
        one.send(CastSpell(1, spell("ice_lance"), cast(ushort)(3 - one.area.you), 0));
        house.run(3, &one, &other);
        assert(one.match.phase == MatchPhase.over);
        const run = house.characters.run;
        const AreaEnd expected = {area: RunArea(run, match), entry: AreaEntry.queue, size: 1, winner: 0, verdicts: [Verdict.won, Verdict.home],
            parts: [AreaEnd.Part(1, 0, mage), AreaEnd.Part(2, 1, rogue)]};
        assert(run && endsIn(house) == [expected]);
        assert(house.characters.played(1) == 1 && house.characters.played(2) == 1);
        if (loser == Loser.returns)
        {
            other = house.login(2);
            pass(1);
            assert(other.area.matchId == home && house.characters.played(2) == 1);
        }
        pass(9);
        assert(one.area.matchId == home && endsIn(house).length == 1 && house.characters.played(1) == 1);

        // Whoever comes anew has played nothing since then, but what is kept of them knows better.
        if (loser == Loser.isGone)
        {
            other = house.login(2);
            house.run(1, &one, &other);
            assert(house.characters.played(2) == 0 && house.characters.of(2).played == 1);
        }
    }
}

package AreaEnd endOf(uint run, uint area, const ulong[] accounts, AreaEntry entry = AreaEntry.queue)
{
    AreaEnd end = {area: RunArea(run, area), entry: entry, winner: 255};
    foreach (i, account; accounts)
        end.parts ~= AreaEnd.Part(account, cast(ubyte)(i % 2), mage);
    return end;
}

/// For a rating. Whoever stands at an even place is on side 0.
package AreaEnd ratedEnd(uint run, uint area, const ulong[] accounts, ubyte winner)
{
    auto end = endOf(run, area, accounts);
    end.size = cast(ubyte)(accounts.length / 2);
    end.rated = true;
    end.winner = winner;
    return end;
}

unittest // Memory by itself. The same change twice, the same area of another run, and one more account for an area that is known
{
    auto memory = new Memory;
    foreach (account; 1 .. 4)
        memory.add(account, "Erna");
    ulong number;
    Answer tell(AreaEnd end)
    {
        Request request = {kind: Request.Kind.matchEnded, number: ++number, end: end};
        memory.ask(request);
        Answer answer, none;
        assert(memory.next(answer) && !memory.next(none) && answer.request.number == number);
        return answer;
    }
    auto answer = tell(endOf(1, 5, [1, 2]));
    assert(answer.result == Result.done && answer.played == [1, 1]);
    answer = tell(endOf(1, 5, [1, 2]));
    assert(answer.result == Result.already && answer.played == [1, 1]);
    answer = tell(endOf(2, 5, [1, 2]));
    assert(answer.result == Result.done && answer.played == [2, 2]);
    answer = tell(endOf(1, 5, [3, 1]));
    assert(answer.result == Result.done && answer.played == [1, 2]);
}

unittest // Nobody learns of it in the step in which it ends, only of the answer in the next. What is no match does not count, nor who has gone
{
    auto memory = new Memory;
    foreach (account; 1 .. 4)
        memory.add(account, "Erna");
    auto characters = new Characters(memory, 80);
    foreach (account; 1 .. 4)
        characters.load(account);
    assert(characters.step(0) == [1UL, 2, 3]);
    characters.ended(endOf(1, 1, [1, 2]));
    characters.ended(endOf(1, 2, [1, 2, 3], AreaEntry.gate));
    characters.forget(2);
    assert(characters.played(1) == 0);
    characters.step(0);
    assert(characters.played(1) == 1 && characters.played(3) == 0);
    characters.load(1);
    characters.load(2);
    characters.step(0);
    assert(characters.played(1) == 1 && characters.played(2) == 0 && characters.of(2).played == 1);
}
