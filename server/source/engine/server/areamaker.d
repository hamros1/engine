/// Makes areas from the rows. Gives each player a side and a place to start, and each area a number and a seed.
module engine.server.areamaker;

import engine.game.defs : TalentId;
import engine.game.practiceways : anyVow;
import engine.game.rules : Rules;
import engine.game.talents : isVow;
import engine.game.unit : Body, UnitId;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaEntry, AreaPlan;
public import engine.server.characters.records : Character, RunArea;
import engine.server.computers : Opponent;
import engine.core.random : Random;
import std.algorithm : remove;
import std.conv : text;

/// An area while it exists.
final class Running
{
    package const(AreaPlan)* plan;
    package Area area;
    package RunArea number;
    package double endedAt;         /// not a number while it goes on
    package uint kept;              /// so many people belong here, also those who are away
    package bool isNeeded;          /// somebody is in it, or may come back
    private uint came;              /// for the next place to start

    const(AreaPlan) row() const { return *plan; }
}

final class AreaMaker
{
    private const Rules rules;
    private const uint rulesNumber;
    private const(AreaPlan)*[] plans;
    private ulong seed;
    private uint last;
    package uint run;               /// of the server, before the first area opens
    private const Opponent[] opponents;
    Running[] running;

    this(const Rules rules, uint rulesNumber, const AreaPlan[] plans, ulong seed, const Opponent[] opponents = null)
    {
        this.opponents = opponents;
        this.rules = rules;
        this.rulesNumber = rulesNumber;
        this.seed = seed;
        foreach (ref plan; plans)
        {
            if (const wrong = plan.problem)
                throw new Exception(wrong);
            if (plan.kind.ends == (plan.kind.entry == AreaEntry.login))
                throw new Exception(text("area kind ", plan.kind.id.value, ": exactly where one logs in it never ends"));
            this.plans ~= &plan;
        }
    }

    /// The first one that is entered so. Null if there is none.
    const(AreaPlan)* first(AreaEntry entry) const
    {
        foreach (plan; plans)
            if (plan.kind.entry == entry)
                return plan;
        return null;
    }

    size_t playersFor(const(AreaPlan)* plan) const
    {
        return plan.starts.length * plan.area.perSide;
    }

    bool isVow(TalentId id) const { return .isVow(rules, id); }

    bool hasOpponents() const { return opponents.length > 0; }

    /// The units are numbered from 1, in this order. Seats that nobody takes are for computers, where sides are matched.
    Running open(const(AreaPlan)* plan, const Character[] characters)
    in (run)
    {
        auto made = new Running;
        made.plan = plan;
        Seat[] seats;
        foreach (ref character; characters)
            seats ~= seatOf(made, character);
        last++;
        made.number = RunArea(run, last);
        auto random = Random(seed + last);
        auto oaths = Random(seed + last, uint.max);     // dice of their own, so nobody else comes because of a vow
        const(Opponent)[] computers;
        while (opponents.length && plan.kind.entry == AreaEntry.queue && seats.length < playersFor(plan))
        {
            computers ~= opponents[random.below(cast(uint) opponents.length)];
            Character computer = {name: "Computer", class_: computers[$ - 1].class_, level: characters[0].level, vow: anyVow(rules, oaths)};
            seats ~= seatOf(made, computer);
        }
        made.area = new Area(plan.kind, rules, plan.map, plan.area.mode, last, rulesNumber, seats, seed + last, plan.area.map);
        foreach (i, ref one; computers)
            made.area.seat(UnitId(cast(uint)(characters.length + i + 1)), one.made(Random(seed + last, 1 + i)));
        foreach (ref person; plan.people)
            made.area.add(&person);
        running ~= made;
        return made;
    }

    /// The first of these areas where not everybody's place is taken or kept, or null.
    package Running withRoom(const(AreaPlan)* plan)
    {
        foreach (one; running)
            if (one.plan is plan && (!plan.kind.most || one.kept < plan.kind.most))
                return one;
        return null;
    }

    void close(scope bool delegate(Running) isDone)
    {
        running = running.remove!(one => isDone(one));
    }

    /// The first of its rows is always kept, also when nobody is there.
    bool isSpare(const Running one) const
    {
        foreach (other; running)
            if (other.plan == one.plan)
                return other !is one;
        return false;
    }

    /// The next place to start, and its side.
    package Seat seatOf(Running where, const Character character)
    {
        const plan = where.plan;
        const start = where.came++ % plan.starts.length;
        return seatAt(character, plan.kind.oneSide ? 0 : cast(ubyte) start, plan.starts[start]);
    }

    /// The only place where the server makes a seat: whatever a character brings into an area goes through here.
    package static Seat seatAt(const Character character, ubyte side, Body start)
    {
        return Seat(character.name, character.class_, character.level, side, start, character.vow);
    }
}
