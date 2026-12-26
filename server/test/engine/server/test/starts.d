/// How a match begins, with the real rows: it waits 10 s for whoever still loads, counts down for 3 s, and after 15 s alone a computer comes.
module engine.server.test.starts;

import engine.core.random : Random;
import engine.game.mind : Mind;
import engine.game.rules : Rules;
import engine.game.step : Command, StartAttack;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.computers : Opponent;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import std.conv : text;

unittest // Nobody can do anything in the countdown, and it is 180 steps long. A little is spent on the way.
{
    auto house = House.open(countdown: true);
    auto one = house.login(1), other = house.login(2);
    house.run(0.2, &one, &other);
    assert(one.match.phase == MatchPhase.waiting && one.match.startsInMs == 3000 && other.match.startsInMs == 3000);
    one.send(CastSpell(1, spell("ice_barrier"), 0, 0));
    house.run(2.7, &one, &other);
    assert(one.match.phase == MatchPhase.waiting && !one.got(Opcode.castAnswer) && !one.got(Opcode.snapshot));
    house.run(0.3, &one, &other);
    assert(one.match.phase == MatchPhase.running && one.match.startsInMs == 0 && one.got(Opcode.snapshot));
    one.send(CastSpell(2, spell("ice_barrier"), 0, 0));
    house.run(0.2, &one);
    assert(one.got(Opcode.castAnswer) == 1);
}

unittest // Whoever comes back in the countdown is told what is left of it: 3 s but for the second and a little that are gone.
{
    auto house = House.open(countdown: true);
    auto one = house.login(1), other = house.login(2);
    house.run(1.2, &one, &other);
    auto again = house.login(1);
    const before = house.stood;
    house.run(0.2, &again, &other);
    // The countdown does not wait for the answer who they are: 30 steps are 500 ms, and after 300 it is over.
    const later = cast(uint)(house.stood - before) * 1000 / 60;
    assert(again.units.length == 2 && (again.match.phase == MatchPhase.waiting) == (later < 1700));
    if (later < 1700)
        assert(again.match.startsInMs > 1700 - later && again.match.startsInMs < 2000 - later);
}

unittest // One who never has the place: the other waits for 10 s, and then it counts down all the same.
{
    auto house = House.open(countdown: true);
    auto one = house.login(1), other = house.login(2);
    other.loads = true;
    house.run(5, &one, &other);
    one.send(Ping(1, 0));                       // or the gate thinks that nobody is there
    house.run(4.8, &one, &other);
    assert(one.match.phase == MatchPhase.waiting && !one.match.startsInMs);
    house.run(0.5, &one, &other);
    assert(one.match.startsInMs == 3000 && one.match.phase == MatchPhase.waiting);
    house.run(3, &one, &other);
    assert(one.match.phase == MatchPhase.running);
}

private final class Striker : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId self, UnitId enemy, bool)
    {
        assert(self == UnitId(2) && enemy == UnitId(1));
        return [Command(self, typeof(Command.action)(StartAttack(enemy)))];
    }
}

unittest // Alone for 15 s, and then against a computer. Two who seek meet each other. Without computers one waits for ever.
{
    foreach (computers; [false, true])
    {
        const Opponent[] all = [Opponent(rogue, (Random) => new Striker)];
        auto house = House.open(GateRules.init, true, null, true, computers ? all : null);
        auto one = house.login(1);
        house.run(0.2, &one);
        const home = one.area.matchId;
        one.send(SeekMatch(true, 1, 1));
        foreach (_; 0 .. 2)
        {
            house.run(7.4, &one);
            one.send(Ping(1, 0));                   // or the gate thinks that nobody is there
        }
        assert(one.area.matchId == home);
        house.run(0.6, &one);
        assert((one.area.matchId != home) == computers);
        if (!computers)
            continue;
        assert(one.units.length == 2 && one.units[2].name == "" && one.match.startsInMs == 3000, text(one.units, one.match));
        house.run(3.2, &one);
        assert(one.match.phase == MatchPhase.running);

        // the line is lost for a moment, and the match goes on without anybody else
        const against = one.area.matchId;
        one.link.close();
        house.run(1);
        one = house.login(1);
        house.run(0.5, &one);
        assert(one.area.matchId == against && one.units.length == 2);

        auto two = house.login(2), three = house.login(3);
        house.run(0.2, &two, &three);
        two.send(SeekMatch(true, 1, 1));
        three.send(SeekMatch(true, 1, 1));
        house.run(0.2, &two, &three);
        assert(two.area.matchId == three.area.matchId && two.units[1].name != "" && two.units[2].name != "");
    }
}
