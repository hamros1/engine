/// Who looks for a match. A ticket is people who stay together, and each goes to the smallest arena where they all have room on one side.
module engine.server.queue;

import engine.game.defs : ModeId;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.travel : Person;
import std.algorithm : all, canFind, filter, joiner, remove, sort;
import std.array : array;
import std.range : iota, take;

package struct Queue
{
    /// Everybody has been found: who fights on which side, and where. A side can have empty seats, for computers.
    static struct Found
    {
        const(AreaPlan)* plan;
        Person[][] sides;
    }

    private static struct Ticket
    {
        Person[] people;
        const(AreaPlan)* plan;
        double since;
    }

    private AreaMaker maker;
    private Ticket[] tickets;           /// the oldest first

    /// Whether there is an arena for so many, in this mode if they ask for one.
    bool add(Person[] together, double now, ModeId mode = ModeId.init)
    {
        const plan = maker.arenaFor(together.length, mode);
        if (!plan)
            return false;
        tickets ~= Ticket(together, plan, now);
        return true;
    }

    /// Takes away the whole ticket that they are on, and gives everybody who was on it.
    Person[] remove(const Person person)
    {
        foreach (i, ref ticket; tickets)
            if (ticket.people.canFind!(one => one is person))
            {
                auto people = ticket.people;
                tickets = tickets.remove(i);
                return people;
            }
        return null;
    }

    /// Those who can begin now, one match after the other.
    Found[] take(double now)
    {
        Found[] found;
        for (;;)
        {
            const before = found.length;
            foreach (plan; maker.arenas)
                for (auto one = match(plan, now); one.sides.length; one = match(plan, now))
                    found ~= one;
            if (found.length == before)
                return found;
        }
    }

    /// Those who fill every seat, or else after a while the oldest with computers. Nobody is divided.
    private Found match(const(AreaPlan)* plan, double now)
    {
        size_t[][] those = new size_t[][](plan.starts.length);
        if (fill(plan, those))
        {
            Found found = {plan: plan};
            foreach (side; those)
            {
                found.sides ~= null;
                foreach (i; side)
                    found.sides[$ - 1] ~= tickets[i].people;
            }
            size_t[] all = those.joiner.array.sort.release;
            foreach_reverse (i; all)
                tickets = tickets.remove(i);
            return found;
        }
        return maker.hasOpponents && plan.kind.aloneMs ? withComputers(plan, now) : Found.init;
    }

    /// Whether some tickets fill all sides exactly, the oldest rather than others. Only so many of each size can be of use.
    private bool fill(const(AreaPlan)* plan, size_t[][] sides) const
    {
        size_t[] use;
        foreach (size; 1 .. plan.area.perSide + 1)
            use ~= tickets.length.iota.filter!(i => tickets[i].plan is plan && tickets[i].people.length == size).take(plan.area.perSide / size * sides.length).array;
        use.sort;
        bool[const(size_t)[]] hopeless;             // the next ticket, and the room on each side
        auto room = new size_t[](sides.length);
        room[] = plan.area.perSide;
        bool from(size_t next)
        {
            if (room.all!(left => !left))
                return true;
            const state = (next ~ room).idup;
            if (next == use.length || state in hopeless)
                return false;
            const size = tickets[use[next]].people.length;
            // The side with the most room first. One with as much as another is the same
            auto order = room.length.iota.filter!(side => room[side] >= size && !room[0 .. side].canFind(room[side])).array;
            order.sort!((a, b) => room[a] > room[b]);
            foreach (side; order)
            {
                room[side] -= size;
                sides[side] ~= use[next];
                if (from(next + 1))
                    return true;
                room[side] += size;
                sides[side] = sides[side][0 .. $ - 1];
            }
            if (from(next + 1))
                return true;
            hopeless[state] = true;
            return false;
        }
        return from(0);
    }

    /// The oldest tickets first, each on the side with the most room, once the oldest has waited for long enough.
    private Found withComputers(const(AreaPlan)* plan, double now)
    {
        auto sides = new Person[][](plan.starts.length);
        size_t[] used;
        const(double)[] since;
        foreach (i, ref ticket; tickets)
        {
            if (ticket.plan !is plan)
                continue;
            size_t least;
            foreach (side, there; sides)
                if (there.length < sides[least].length)
                    least = side;
            if (sides[least].length + ticket.people.length > plan.area.perSide)
                continue;
            sides[least] ~= ticket.people;
            used ~= i;
            since ~= ticket.since;
        }
        if (!used.length || (now - since[0]) * 1000 < plan.kind.aloneMs)
            return Found.init;
        foreach_reverse (i; used)
            tickets = tickets.remove(i);
        return Found(plan, sides);
    }
}

unittest // of a four, two fives and three ones two sides of five are filled at once with the fives. Four and one against three, one and one needs all of them
{
    import engine.server.arearows : AreaDef, AreaId, AreaKindDef;
    import engine.game.unit : Body;

    AreaPlan plan = {starts: [Body.init, Body.init]};
    plan.area.perSide = 5;
    size_t[] taken(size_t[] sizes)
    {
        Queue queue;
        foreach (size; sizes)
            queue.tickets ~= Queue.Ticket(new Person[](size), &plan, 0);
        auto sides = new size_t[][](2);
        if (!queue.fill(&plan, sides))
            return null;
        foreach (side; sides)
        {
            size_t seats;
            foreach (i; side)
                seats += sizes[i];
            assert(seats == 5);
        }
        return sides.joiner.array.sort.release;
    }
    assert(taken([4, 5, 5]) == [1, 2]);
    assert(taken([4, 3, 1, 1, 1]) == [0, 1, 2, 3, 4]);
    assert(taken([5, 2, 2, 5]) == [0, 3] && !taken([4, 4]).length && !taken([4, 4, 2]).length && !taken(null).length);
    const size_t[] one = [1], two = [2];
    size_t[] many;
    foreach (_; 0 .. 500)
        many ~= [4, 3];
    assert(!taken(many).length && taken(many ~ one ~ two).length == 4);
}
