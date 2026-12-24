/// Who looks for a match. A ticket is people who stay together, and each goes to the smallest arena where they all have room on one side.
module engine.server.queue;

import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.travel : Person;
import std.algorithm : all, canFind, remove, sum, map;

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

    /// Whether there is an arena for so many.
    bool add(Person[] together, double now)
    {
        const plan = maker.arenaFor(together.length);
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

    /// The oldest tickets first, each on the side with the most room. Nobody is divided.
    private Found match(const(AreaPlan)* plan, double now)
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
        const isFull = sides.all!(side => side.length == plan.area.perSide);
        const isAlone = used.length && maker.hasOpponents && plan.kind.aloneMs && (now - since[0]) * 1000 >= plan.kind.aloneMs;
        if (!isFull && !isAlone)
            return Found.init;
        foreach_reverse (i; used)
            tickets = tickets.remove(i);
        return Found(plan, sides);
    }
}
