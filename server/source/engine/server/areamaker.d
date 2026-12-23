/// Makes areas from the rows. Gives each player a side and a place to start, and each area a number and a seed.
module engine.server.areamaker;

import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaPlan;
public import engine.server.characters.records : Character, RunArea;
import engine.server.computers : Opponent;
import engine.core.random : Random;
import std.algorithm : canFind, remove;

/// An area while it exists.
final class Running
{
    package const(AreaPlan)* plan;
    package Area area;
    package RunArea number;
    package double endedAt;         /// not a number while it goes on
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
            this.plans ~= &plan;
        }
    }

    /// The first one whose kind ends, or else the first whose does not. Null if there is none.
    const(AreaPlan)* first(bool ends) const
    {
        foreach (plan; plans)
            if (plan.kind.ends == ends)
                return plan;
        return null;
    }

    size_t playersFor(const(AreaPlan)* plan) const
    {
        return plan.starts.length * plan.area.perSide;
    }

    bool hasOpponents() const { return opponents.length > 0; }

    /// The units are numbered from 1, in this order. Seats of a match that nobody takes are for computers.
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
        const(Opponent)[] computers;
        while (opponents.length && plan.kind.ends && seats.length < playersFor(plan))
        {
            computers ~= opponents[random.below(cast(uint) opponents.length)];
            seats ~= seatOf(made, Character("Computer", computers[$ - 1].class_, characters[0].level));
        }
        made.area = new Area(plan.kind, rules, plan.map, plan.area.mode, last, rulesNumber, seats, seed + last, plan.area.map);
        foreach (i, ref one; computers)
            made.area.seat(UnitId(cast(uint)(characters.length + i + 1)), one.made(Random(seed + last, 1 + i)));
        foreach (ref person; plan.people)
            made.area.add(&person);
        running ~= made;
        return made;
    }

    /// In an area that does not end: this one if it still has room, or else another like it.
    Running join(const(AreaPlan)* plan, Running wanted, const Character character, out UnitId unit)
    {
        bool fits(Running one) { return one && one.plan == plan && (!plan.kind.most || one.area.count < plan.kind.most); }
        if (!fits(wanted) || !running.canFind!(one => one is wanted))
        {
            wanted = null;
            foreach (one; running)
                if (!wanted && fits(one))
                    wanted = one;
        }
        if (!wanted)
        {
            wanted = open(plan, [character]);
            unit = UnitId(1);
        }
        else
            unit = wanted.area.join(seatOf(wanted, character));
        return wanted;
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

    private Seat seatOf(Running where, const Character character)
    {
        const plan = where.plan;
        const start = where.came++ % plan.starts.length;
        return Seat(character.name, character.class_, character.level, plan.kind.oneSide ? 0 : cast(ubyte) start, plan.starts[start]);
    }
}
