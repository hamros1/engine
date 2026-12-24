/// From the wish for a match to its first step. Whoever is found one together with others is asked whether they are ready, and it begins when all have said
/// yes. It knows who looks and who was asked, and nothing of what is fought about.
module engine.server.proposals;

import engine.protocol;
import engine.server.arearows : AreaEntry;
import engine.server.characters : Storage;
import engine.server.queue : Queue;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : all, any, canFind, countUntil, filter, map, remove, sum;
import std.array : array;

package final class Proposals
{
    private static struct Asked
    {
        uint number;
        Person person;
        bool isReady;
    }

    /// A match that waits for its people.
    private static struct Open
    {
        Queue.Found found;
        Asked[] asked;
        double until;
    }

    private Whereabouts all;
    private Queue queue;
    private Open[] open;
    private double now = 0;

    this(Whereabouts all)
    {
        this.all = all;
        queue = Queue(all.maker, all.characters.ratingRules);
    }

    /// Alone or with the whole party, for which its leader asks.
    void seek(Person person, const SeekMatch wish)
    {
        if (person.goal || !person.where || person.where.row.kind.ends)
            return;                 // they pressed it on their way to a match
        void say(SocialResult why, string name = null) { all.presence.notify(person.account, why, name); }
        const members = all.parties.membersOf(person.account);
        if (members.length && !all.parties.leads(person.account))
            return say(SocialResult.notLeader);
        stop(person);
        const plan = all.maker.arenaFor(wish.size, wish.rated);
        if (!plan)
            return say(SocialResult.noSuchMatch);
        if (members.length > plan.area.perSide)
            return say(SocialResult.partyTooLarge);
        Person[] together = members.length ? null : [person];
        foreach (account; members)
        {
            auto found = account in all.people;
            if (!found || !isFree(*found))
                return say(SocialResult.memberAway, all.parties.nameOf(person.account, account));
            together ~= *found;
        }
        Queue.Ticket ticket = {together, plan, now};
        if (wish.rated)
            ticket.rating = together.map!(one => all.characters.rating(one.account, wish.size)).sum / together.length;
        queue.add(ticket);
        foreach (one; together)
            all.presence.send(one.account, SeekState(true, cast(ubyte) together.length, wish.size, wish.rated));
    }

    /// Whoever has no other place to be looks for a match by itself: the first one that there is.
    void enter(Person person)
    {
        if (const plan = all.maker.first(AreaEntry.queue))
            queue.add(Queue.Ticket([person], plan, now));
    }

    /// For everybody on their ticket, also when a match waits for them. The others whom it waited for look on.
    void stop(Person person)
    {
        foreach (one; queue.remove(person))
            all.presence.send(one.account, SeekState(false));
        const at = open.countUntil!(one => one.asked.any!(asked => asked.person is person));
        if (at >= 0)
            giveUp(at, (const ref Queue.Ticket ticket) => !ticket.people.canFind!(one => one is person));
    }

    /// Once in every step, after what players sent.
    void step(double now)
    {
        this.now = now;
        for (;;)
        {
            const at = open.countUntil!(one => now >= one.until);
            if (at < 0)
                break;
            const silent = open[at].asked.filter!(one => !one.isReady).map!(one => one.person.account).array;
            giveUp(at, (const ref Queue.Ticket ticket) => !ticket.people.canFind!(one => silent.canFind(one.account)));
        }
        if (all.characters.storage == Storage.away)
            return;                 // whoever seeks one goes on seeking
        foreach (found; queue.take(now))
            if (found.plan.kind.readyMs && found.tickets.length > 1 && found.tickets.all!(ticket => ticket.people.all!(one => one.where !is null)))
                ask(found);
            else
                begin(found);
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = open.countUntil!(one => one.asked.any!(asked => asked.number == message.question && asked.person is person));
        if (at < 0)
            return;                 // it was somebody else's to answer, or too late
        if (!message.yes)
            return stop(person);
        foreach (ref one; open[at].asked)
            if (one.person is person && !one.isReady)
            {
                one.isReady = true;
                all.presence.send(person.account, QuestionGone(one.number));
            }
        if (!open[at].asked.all!(one => one.isReady))
            return;
        if (all.characters.storage == Storage.away)     // nothing begins now, and nobody is to blame
            return giveUp(at, (const ref Queue.Ticket _) => true);
        auto found = open[at].found;
        open = open.remove(at);
        begin(found);
    }

    private void ask(Queue.Found found)
    {
        const ms = found.plan.kind.readyMs;
        Open one = {found: found, until: now + ms / 1000.0};
        foreach (ref ticket; found.tickets)
            foreach (person; ticket.people)
            {
                one.asked ~= Asked(all.presence.newQuestion, person);
                all.presence.send(person.account, Question(one.asked[$ - 1].number, QuestionKind.match, null, cast(ubyte)(ms / 1000)));
            }
        open ~= one;
    }

    /// It does not begin. Those who stay look on as if nothing had been, and are still the ones who have waited longest.
    private void giveUp(size_t at, scope bool delegate(const ref Queue.Ticket) stays)
    {
        auto gone = open[at];
        open = open.remove(at);
        foreach (ref one; gone.asked)
            if (!one.isReady)
                all.presence.send(one.person.account, QuestionGone(one.number));
        foreach (ref ticket; gone.found.tickets)
            if (stays(ticket))
                queue.add(ticket);
            else
                foreach (person; ticket.people)
                    all.presence.send(person.account, SeekState(false));
    }

    private void begin(Queue.Found found)
    {
        foreach (side; found.sides)
            foreach (person; side)
                person.character = all.characters.of(person.account);
        all.travel.reserve(found.sides, found.plan);
        foreach (side; found.sides)
            foreach (person; side)
            {
                all.travel.letGo(person);
                all.travel.enter(person);
            }
    }

    /// Whoever is in the world, where nothing is decided, and stays there for now.
    private static bool isFree(const Person person)
    {
        return person.session && !person.loading && !person.goal && person.where && !person.where.row.kind.ends;
    }
}
