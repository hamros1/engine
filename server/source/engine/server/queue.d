/// Who looks for a match. A ticket is people who stay together and have chosen one arena.
module engine.server.queue;

import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.characters.rating : RatingRulesDef;
import engine.server.evensides : evenSides, Looking;
import engine.server.travel : Person;
import std.algorithm : all, canFind, countUntil, filter, joiner, map, remove, sort;
import std.array : array, insertInPlace;
import std.range : iota, take;

package struct Queue
{
    static struct Ticket
    {
        Person[] people;
        const(AreaPlan)* plan;
        double since;
        double rating = 0;                  /// their average, where it counts
    }

    /// Everybody has been found: who fights on which side, and where. A side can have empty seats, for computers.
    static struct Found
    {
        const(AreaPlan)* plan;
        Person[][] sides;
        Ticket[] tickets;                   /// the same people
    }

    private AreaMaker maker;
    private const RatingRulesDef rules;
    private Ticket[] tickets;           /// the oldest first
    private bool isNew;                 /// somebody came or went since the last look
    private bool looks;                 /// also for ratings, in this step
    private double next = 0;            /// time of the next look when nobody comes or goes
    private enum double lookEvery = 0.5;    /// seconds, in which a window widens by 5 of the rating. Ours: with many people a look for even sides takes long

    /// Also somebody who was here before. They have waited since then.
    void add(Ticket ticket)
    {
        const at = tickets.countUntil!(one => one.since > ticket.since);
        tickets.insertInPlace(at < 0 ? tickets.length : at, ticket);
        isNew = true;
    }

    /// Takes away the whole ticket that they are on, and gives everybody who was on it.
    Person[] remove(const Person person)
    {
        foreach (i, ref ticket; tickets)
            if (ticket.people.canFind!(one => one is person))
            {
                auto people = ticket.people;
                tickets = tickets.remove(i);
                isNew = true;
                return people;
            }
        return null;
    }

    /// Those who can begin now, one match after the other.
    Found[] take(double now)
    {
        looks = isNew || now >= next;
        isNew = false;
        if (looks)
            next = now + lookEvery;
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
        if (plan.kind.rated)
        {
            if (!looks)
                return Found.init;
            const mine = tickets.length.iota.filter!(i => tickets[i].plan is plan).array;
            those = evenSides(mine.map!(i => Looking(tickets[i].people.length, tickets[i].rating, tickets[i].since)).array, plan.area.perSide, plan.starts.length, rules, now);
            foreach (side; those)
                foreach (ref i; side)
                    i = mine[i];
        }
        else if (!fill(plan, those))
            return maker.hasOpponents && plan.kind.aloneMs ? withComputers(plan, now) : Found.init;
        return taken(plan, those);
    }

    /// These are found, by their places in the queue.
    private Found taken(const(AreaPlan)* plan, size_t[][] those)
    {
        Found found = {plan: plan};
        foreach (side; those)
        {
            found.sides ~= null;
            foreach (i; side)
            {
                found.sides[$ - 1] ~= tickets[i].people;
                found.tickets ~= tickets[i];
            }
        }
        size_t[] all = those.joiner.array.sort.release;
        foreach_reverse (i; all)
            tickets = tickets.remove(i);
        return found;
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
        auto sides = new size_t[][](plan.starts.length);
        auto people = new size_t[](plan.starts.length);
        const oldest = tickets.countUntil!(ticket => ticket.plan is plan);
        if (oldest < 0 || (now - tickets[oldest].since) * 1000 < plan.kind.aloneMs)
            return Found.init;
        foreach (i, ref ticket; tickets)
        {
            if (ticket.plan !is plan)
                continue;
            size_t least;
            foreach (side, there; people)
                if (there < people[least])
                    least = side;
            if (people[least] + ticket.people.length > plan.area.perSide)
                continue;
            sides[least] ~= i;
            people[least] += ticket.people.length;
        }
        return taken(plan, sides);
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
