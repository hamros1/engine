/// Leaving a match before its end, with the real row of its kind: a computer takes the seat, and one can come back. The first round is fought from step 481.
module engine.server.test.seats;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.cast_ : cooldownEnds;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.mind : Mind;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.arearows : AreaPlan;
import engine.server.characters : Request;
import engine.server.computers : Opponent;
import engine.server.gate : GateRules;
import engine.server.honourrows : HonourRows;
import engine.server.levelrows : LevelRows;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : filter, find, map, sort;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.range : iota;

package enum hold = ModeId(4);

/// Does nothing, but one can see for which class it was made.
private final class Idle : Mind
{
    static ClassId[] made;

    this(ClassId class_) { made ~= class_; }
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

/// So many people in the village, and a place to fight over.
package struct Field
{
    House house;
    Guest[] guests;
    uint perSide;

    @disable this(this);

    this(uint count, uint perSide, const LevelRows levels = LevelRows.init)
    {
        this.perSide = perSide;
        auto rows = areaRows;
        auto area = rows.areas.find!(row => row.mode == hold)[0];
        const kind = rows.kinds.find!(row => row.id == area.kind)[0];
        assert(kind.mayLeave);
        area.perSide = perSide;
        const AreaPlan beyond = {area: area, kind: kind, map: flatGround, starts: [Body(Vec3(-50, 0, 0), 0), Body(Vec3(50, 0, 0), PI)]};
        assert(!beyond.problem, beyond.problem);
        const Opponent[] opponents = [Opponent(mage, (Random _) => new Idle(mage)), Opponent(rogue, (Random _) => new Idle(rogue))];
        house = House.open(GateRules.init, true, null, false, opponents, ["Anna", "Bodil", "Carl", "Doris"], [beyond], null, null, HonourRows.init, levels);
        foreach (i; 0 .. count)
            guests ~= house.login(cast(ubyte)(i + 1));
        run(0.3);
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

    void seek(size_t who)
    {
        guests[who].send(SeekMatch(true, hold.value, cast(ubyte) perSide));
    }

    /// Both seek it, and the first round has just begun.
    void begin()
    {
        foreach (i; 0 .. guests.length)
            seek(i);
        run(9);
        foreach (ref guest; guests)
            assert(guest.area.mode == hold.value && guest.seat == SeatNews(SeatState.mayLeave, guest.area.matchId), text(guest.seat));
        assert(world(0).now.number > 481);
    }

    World world(size_t who) { return cast(World) house.matches.people[who + 1].where.area.state; }

    void ask(size_t who)
    {
        guests[who].send(LeaveArea(guests[who].area.matchId));
    }

    void leave(size_t[] those...)
    {
        foreach (who; those)
            ask(who);
        run(0.05);
        foreach (who; those)
        {
            assert(guests[who].questions.length == 1 && guests[who].questions[0].kind == QuestionKind.leaveMatch, text(guests[who].questions));
            guests[who].send(AnswerQuestion(guests[who].questions[0].number, true));
        }
        run(0.05);
        foreach (who; those)
            assert(!guests[who].questions.length && !guests[who].area.mode, text(guests[who].area));
    }

    /// The accounts for which a match counted, one list for each that ended.
    ulong[][] counted()
    {
        ulong[][] all;
        foreach (ref one; house.records.asked.filter!(one => one.kind == Request.Kind.matchEnded))
            all ~= one.end.parts.map!(part => cast(ulong) part.account).array.sort.array;
        return all;
    }

    /// The first side has won one round and nearly the second.
    void end(World world)
    {
        world.rounds.won = [1];
        world.holding.holder = 0;
        world.holding.held = [5_999];
        run(0.1);
        assert(world.ended);
    }
}

unittest // In the middle of a cast, on the point: everything stays as it is and only the name is another. The cast lands, the point is still held, and the way back leads into the unit as it is then
{
    auto t = Field(2, 1);
    const yard = t.guests[0].area.matchId;
    t.begin;
    auto world = t.world(0);
    const match = t.guests[0].area.matchId, number = t.guests[0].area.you, foe = t.guests[1].area.you;
    Unit* unit() { return &world.unit(world.at(number)); }
    unit.body_.position = Vec3.init;
    unit.body_.facing = 0;
    world.unit(world.at(foe)).body_.position = Vec3(20, 0, 0);
    t.guests[0].send(CastSpell(1, spell("ice_barrier"), number, t.guests[0].area.tick));
    t.run(2);
    const barrier = cooldownEnds(world, *unit, world.rules.spell(SpellId(spell("ice_barrier"))));
    unit.health = 12_345;
    t.guests[0].send(CastSpell(2, spell("fireball"), foe, t.guests[0].area.tick));
    t.run(0.1);
    assert(unit.isCasting && barrier > world.now && world.holding.bar);
    const cast_ = unit.cast_.ends, bar = world.holding.bar, whole = world.unit(world.at(foe)).health;
    t.leave(0);
    assert(t.guests[0].area.matchId == yard && t.guests[0].seat == SeatNews(SeatState.kept, match));
    assert(unit.cast_.ends == cast_ && unit.body_.position == Vec3.init && unit.health >= 12_345 && unit.health < 14_000, text(unit.health));
    assert(unit.class_ == mage && Idle.made[$ - 1] == mage && cooldownEnds(world, *unit, world.rules.spell(SpellId(spell("ice_barrier")))) == barrier);
    assert(t.guests[1].units[number].name == "" && t.guests[1].units.length == 2);
    t.run(4);
    assert(world.unit(world.at(foe)).health < whole && world.holding.bar > bar);

    t.guests[0].send(TakeSeat(match + 1));
    t.run(0.1);
    assert(t.guests[0].area.matchId == yard);
    unit.health = 23_456;
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].area.matchId == match && t.guests[0].area.you == number && t.guests[0].units[number].health >= 23_456 && t.guests[0].units[number].health < 25_000);
    assert(t.guests[1].units[number].name == "Anna" && t.guests[0].units[number].name == "Anna" && t.guests[0].seat == SeatNews(SeatState.mayLeave, match));
    t.guests[0].send(CastSpell(1, spell("ice_lance"), foe, t.guests[0].area.tick));
    t.run(0.1);
    assert(unit.lastUsed.value == spell("ice_lance"));
}

unittest // Dead, and chosen to be somebody else: the seat comes back to life as that, and somebody who knows that class plays it
{
    auto t = Field(2, 1);
    t.begin;
    auto world = t.world(0);
    const number = t.guests[0].area.you, match = t.guests[0].area.matchId;
    const who = world.at(number);
    Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e8};
    apply(world, hit);
    t.run(0.1);
    t.guests[0].send(ChooseClass(rogue.value));
    t.run(0.1);
    t.leave(0);
    assert(!world.unit(who).alive && Idle.made[$ - 1] == mage);
    t.run(10);
    assert(world.unit(who).alive && world.unit(who).class_ == rogue && Idle.made[$ - 1] == rogue);
    assert(t.guests[1].units[number].name == "" && t.guests[1].units[number].definition == rogue.value);
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].units[number].definition == rogue.value && t.guests[0].units[number].name == "Anna");
}

unittest // Two of a party and a third. One of the party goes and the other stays. Then she is back, the others go in the same step. It counts for all three, for they were there nearly all the time
{
    auto t = Field(3, 2);
    t.guests[0].send(PartyWish(PartyAct.invite, "Carl"));
    t.run(0.1);
    t.guests[2].send(AnswerQuestion(t.guests[2].questions[0].number, true));
    t.run(0.1);
    assert(t.guests[0].party.members.length == 2);
    t.seek(0);
    t.seek(1);
    t.run(25);                                              // 15 s until a computer comes, and the break
    auto world = t.world(0);
    const match = t.guests[0].area.matchId;
    assert(world.units.length == 4 && world.now.number > 481);
    t.leave(0);
    assert(t.guests[2].area.matchId == match && t.guests[1].area.matchId == match && t.guests[0].party.members.length == 2 && t.house.matches.count == 1);
    t.run(1);
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].area.matchId == match);
    t.leave(1, 2);
    assert(t.guests[0].area.matchId == match && t.house.matches.count == 1 && t.guests[1].seat.state == SeatState.kept && t.guests[2].seat.state == SeatState.kept);
    t.end(world);
    assert(t.counted == [[1UL, 2, 3]], text(t.counted));
    assert(t.guests[1].seat == SeatNews.init && t.guests[0].seat == SeatNews.init);       // it is over, and there is no way back
}

unittest // When everybody has left there is no match any more, and it counted for nobody
{
    auto t = Field(2, 1);
    t.begin;
    t.leave(0, 1);
    t.run(0.1);
    assert(!t.house.matches.count && t.guests[0].seat == SeatNews.init && t.guests[1].seat == SeatNews.init);
    t.run(2);
    assert(!t.counted.length);
}

unittest // Away for 5 s of about 21 it counts, and for 11 of about 21 it does not
{
    foreach (away; [5, 11])
    {
        auto t = Field(2, 1);
        t.begin;
        auto world = t.world(0);
        const match = t.guests[0].area.matchId;
        t.leave(0);
        t.run(away);
        t.guests[0].send(TakeSeat(match));
        t.run(12 - away);
        assert(t.guests[0].area.matchId == match);
        t.end(world);
        assert(t.counted == (away == 5 ? [[1UL, 2]] : [[2UL]]), text(away, " ", world.now, t.counted));
    }
}

unittest // Whoever looks for another match can still go back, and does not look any more then
{
    auto t = Field(2, 1);
    t.begin;
    const match = t.guests[0].area.matchId;
    t.leave(0);
    t.seek(0);
    t.run(0.1);
    assert(t.guests[0].seeks.on && t.guests[0].seat == SeatNews(SeatState.kept, match));
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].area.matchId == match && !t.guests[0].seeks.on);
}

unittest // A line that is lost in the match leads back into it, and one that is lost in the village back there, where the seat still waits, also after the minute in which they are forgotten
{
    auto t = Field(2, 1);
    t.begin;
    const match = t.guests[0].area.matchId;
    void again(double seconds)
    {
        t.guests[0].link.close();
        t.run(seconds);
        t.guests[0] = t.house.login(1);
        t.run(0.3);
    }
    again(1);
    assert(t.guests[0].area.matchId == match && t.guests[0].seat == SeatNews(SeatState.mayLeave, match));
    t.leave(0);
    foreach (seconds; [1, 70])
    {
        again(seconds);
        assert(!t.guests[0].area.mode && t.guests[0].seat == SeatNews(SeatState.kept, match), text(seconds, t.guests[0].seat));
    }
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].area.matchId == match);
}

unittest // Whoever says no stays. A match of a kind that does not let one go asks nothing
{
    auto t = Field(2, 1);
    t.begin;
    t.ask(0);
    t.run(0.05);
    t.guests[0].send(AnswerQuestion(t.guests[0].questions[0].number, false));
    t.run(0.1);
    assert(t.guests[0].area.mode == hold.value && !t.guests[0].questions.length);

    auto other = Field(2, 1);
    foreach (ref guest; other.guests)
        guest.send(SeekMatch(true, 1, 1));
    other.run(0.3);
    assert(other.guests[0].area.mode == 1 && other.guests[0].seat == SeatNews.init);
    other.ask(0);
    other.run(0.1);
    assert(other.guests[0].area.mode == 1 && !other.guests[0].questions.length);
}