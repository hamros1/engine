/// From one area to another, the same way for every kind: a place is reserved, the old one let go, and the new one entered.
module engine.server.travel;

import engine.game.arriving : feetIn, isFree, placeBeside;
import engine.game.defs : ClassId;
import engine.game.unit : Body, UnitId;
import engine.server.areamaker : AreaMaker, Character, Running;
import engine.server.arearows : AreaPlan;

/// Where somebody belongs, also while they are elsewhere.
package struct WayBack
{
    Running where;              /// the last area without an end. It keeps a place for them
    bool stood;                 /// they are away, and stood here when they left
    Body place;
    bool isShared;              /// it is where everybody comes back to, so one stands beside whoever is there
    ubyte side;
}

/// One account that is in an area, on the way to one, or waits for one. Nobody is ever in two.
package final class Person
{
    const ulong account;
    uint session;               /// 0 while there is no connection
    double lostAt;              /// since when
    bool loading;               /// logged in, and not in the world yet: characters has not answered, or they still choose
    bool isListed;              /// they were told whom they have
    bool makes;                 /// a new character, and characters has not answered yet
    bool wants;                 /// to go in as soon as it can be, as this class, by this request
    ClassId wish;
    uint request;
    Character character;
    ClassId toldAs;             /// for whom they were last told what they wear
    Running where;              /// null on the way: nothing that they send counts then
    UnitId unit;
    Running goal;               /// where they are on the way to. Their unit stands there already
    UnitId seat;
    WayBack home;

    this(ulong account)
    {
        this.account = account;
    }

    /// Whoever still chooses whom to play is not, though they have a connection.
    bool isHere() const
    {
        return session && !(loading && isListed && !wants);
    }
}

package struct Travel
{
    private AreaMaker maker;

    /// A place in an area that never ends: the one where they belong, or another like it with room, or a new one.
    void reserve(Person person, const(AreaPlan)* plan)
    {
        const character = person.character;
        auto to = person.home.where;
        const returns = to && to.plan is plan;
        if (!returns)
            to = maker.withRoom(plan);
        if (!to)
        {
            to = maker.open(plan, [character]);
            person.seat = UnitId(1);
        }
        else if (returns && person.home.stood)
        {
            Body place = person.home.place;
            const map = to.area.state.map, movement = maker.movement;
            if (person.home.isShared)
                place.position = placeBeside(map, movement, place, feetIn(to.area.state), (at) => isFree(map, movement, at));
            person.seat = to.area.join(maker.seatAt(to, character, person.home.side, place));
        }
        else
            person.seat = to.area.join(maker.seatOf(to, character));
        person.goal = to;
        keep(person, to);
    }

    /// Places for all of them, in a new area.
    void reserve(Person[][] sides, const(AreaPlan)* plan, ubyte form = 1)
    {
        import std.algorithm : map;
        import std.array : array;

        UnitId[][] seats;
        auto to = maker.open(plan, sides.map!(side => side.map!(person => person.character).array).array, seats, form);
        foreach (i, side; sides)
            foreach (j, person; side)
            {
                person.goal = to;
                person.seat = seats[i][j];
            }
    }

    /// Out of the old area for good. Whoever leaves the place where they belong will come back to where they stood, as in TrinityCore's
    /// Player::SetBattlegroundEntryPoint.
    void letGo(Person person)
    {
        auto old = person.where;
        if (old && !old.area.isOver)
        {
            if (person.goal && old is person.home.where && person.goal !is old)
            {
                const unit = &old.area.state.unit(person.unit);
                person.home.stood = true;
                person.home.isShared = false;
                person.home.place = Body(unit.body_.position, unit.body_.facing);
                person.home.place.medium = unit.body_.medium;      // whoever was in the air goes on falling
                person.home.side = unit.side;
            }
            old.area.remove(person.unit);
        }
        person.where = null;
        person.unit = UnitId.init;
    }

    /// Out of an area in which their unit stays.
    void stepOut(Person person)
    {
        person.where = null;
        person.unit = UnitId.init;
    }

    /// If the line was lost on the way, the unit stands there and waits as anywhere else.
    void enter(Person person)
    in (person.goal && !person.where)
    {
        person.where = person.goal;
        person.unit = person.seat;
        person.goal = null;
        person.seat = UnitId.init;
        if (person.where is person.home.where)
            person.home.stood = false;
        if (person.session)
            person.where.area.enter(person.unit);
    }

    /// The area that keeps a place for them, or none any more.
    void keep(Person person, Running area)
    {
        if (person.home.where is area)
            return;
        if (person.home.where)
            person.home.where.kept--;
        if (area)
            area.kept++;
        person.home = WayBack(area);
    }
}
