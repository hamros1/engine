/// The way to a match and back to where one stood, with the real rows: a yard keeps 40 places, a match is over for 10 s and waits 30 s for the last one.
module engine.server.test.travel;

import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.game.mind : Mind;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : Body, Medium, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.areamaker : AreaMaker, Character;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.computers : Opponent;
import engine.server.gate : GateRules;
import engine.server.test.house;
import engine.server.test.support;
import engine.server.travel : Person, Travel;
import std.math : abs;

private final class Idle : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

private const(Opponent)[] idle()
{
    return [Opponent(rogue, (Random) => new Idle)];
}

unittest // 40 in the yard. One goes to a match, and a 41st finds no room there: that place is kept. The one who fought comes back to it, to where they stood
{
    foreach (returns; [true, false])
    {
        auto house = House.open(GateRules.init, true, null, false, idle);
        Guest[] guests;
        foreach (ubyte account; 1 .. 41)
            guests ~= house.login(account);
        void run(uint seconds)
        {
            foreach (_; 0 .. seconds)
            {
                foreach (ref guest; guests)
                {
                    guest.send(Ping(1, 0));
                    guest.read();
                }
                house.run(1);
            }
            foreach (ref guest; guests)
                guest.read();
        }
        run(1);
        const home = guests[0].area.matchId;
        assert(guests[39].area.matchId == home && guests[0].units.length == 40);
        const stood = Vec3(7.3f, -4.1f, 0);
        auto own = &(cast(World) house.matches.stateOf(1)).unit(UnitId(guests[0].area.you));
        own.body_.position = stood;
        own.body_.facing = 2;

        guests[0].send(SeekMatch(true, 1, 1));
        run(16);                                            // 15 s alone, and then against a computer
        const match = guests[0].area.matchId;
        assert(match != home && house.matches.count == 1 && guests[1].units.length == 39);
        guests ~= house.login(41);
        run(1);
        assert(guests[40].area.matchId != home && guests[40].area.matchId != match && guests[40].units.length == 1);

        if (!returns)
        {
            // the line is lost: 30 s later the match is thrown away, and with it the place that was kept
            guests[0].send(Goodbye(GoodbyeReason.leaving));
            guests = guests[1 .. $];
            run(28);
            assert(house.matches.count == 1);
            run(4);
            assert(house.matches.count == 0);
            guests ~= house.login(42);
            run(1);
            assert(guests[$ - 1].area.matchId == home && guests[0].units.length == 40);
            continue;
        }
        (cast(World) house.matches.stateOf(1)).unit(UnitId(2)).health = 1;
        guests[0].send(CastSpell(1, spell("ice_lance"), 2, 0));
        run(9);
        assert(guests[0].match.phase == MatchPhase.over && guests[0].area.matchId == match);
        run(3);
        assert(guests[0].area.matchId == home && house.matches.count == 0 && guests[1].units.length == 40 && guests[40].units.length == 1);
        const back = &house.matches.stateOf(1).unit(UnitId(guests[0].area.you)).body_;
        assert(length(back.position - stood) < 0.1f && abs(back.facing - 2) < 0.01f);
    }
}

unittest // One step after the other. On the way one is in no area, but the place is taken, and a line that is lost there changes nothing
{
    auto rows = areaRows;
    rows.kinds[1].most = 2;
    const Body[] starts = [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), 0)];
    auto maker = new AreaMaker(new Rules(withoutLuck), 8, [AreaPlan(rows.areas[0], rows.kinds[0], flatGround, starts),
        AreaPlan(rows.areas[1], rows.kinds[1], flatGround, starts)], 1, idle);
    maker.run = 1;
    auto travel = Travel(maker);
    Person arrive(ulong account)
    {
        auto person = new Person(account);
        person.session = cast(uint) account;
        person.character = Character("Erna", mage, 80);
        travel.reserve(person, maker.first(AreaEntry.login));
        travel.letGo(person);
        travel.enter(person);
        return person;
    }
    auto one = arrive(1), other = arrive(2);
    auto home = one.where;
    assert(other.where is home && home.kept == 2 && one.unit == UnitId(1) && other.unit == UnitId(2));
    auto own = &(cast(World) home.area.state).unit(one.unit);
    own.body_.position = Vec3(7, 3, 1.5f);         // in a jump
    own.body_.velocity = Vec3(5, 0, 0);
    own.body_.medium = Medium.air;

    travel.reserve([[one], null], maker.first(AreaEntry.queue));
    assert(one.where is home && home.area.count == 2 && one.goal.area.count == 2);       // nobody has moved, and the computer is there
    travel.letGo(one);
    assert(!one.where && one.goal && home.area.count == 1 && home.kept == 2);
    one.session = 0;
    travel.enter(one);
    auto match = one.where;
    assert(match !is home && !one.goal && one.unit == UnitId(1) && !match.area.take(one.unit).length);
    one.session = 1;
    match.area.enter(one.unit);
    assert(match.area.take(one.unit).length);

    auto third = arrive(3);
    assert(third.where !is home && third.where.kept == 1);
    travel.reserve(one, maker.first(AreaEntry.login));
    travel.letGo(one);
    travel.enter(one);
    assert(one.where is home && home.area.count == 2 && home.kept == 2 && one.unit == UnitId(3));   // the old place rests
    const back = home.area.state.unit(one.unit).body_;
    assert(back.position == Vec3(7, 3, 1.5f) && back.velocity == Vec3(0, 0, 0));
    foreach (_; 0 .. 30)                            // 1.5 yards take 0.4 s, 24 steps
        home.area.advance();
    const landed = &home.area.state.unit(one.unit).body_;
    assert(landed.medium == Medium.ground && length(landed.position - Vec3(7, 3, 0)) < 0.05f);

    // somebody who does not come back makes room
    travel.letGo(one);
    travel.keep(one, null);
    assert(home.kept == 1 && arrive(4).where is home);
}
