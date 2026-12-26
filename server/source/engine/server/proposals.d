/// From the wish for a match to its first step. Whoever is found one together with others is asked whether they are ready, and it begins when all have said
/// yes. It knows who looks and who was asked, and nothing of what is fought about.
module engine.server.proposals;

import engine.game.defs : ModeId;
import engine.protocol;
import engine.server.arearows : AreaEntry;
import engine.server.characters : Storage;
import engine.server.queue : Queue;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : all, any, canFind, count, countUntil, filter, map, remove, sum;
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

    /// Who hears in words that a search is over: nobody, those who did not end it themselves, or everybody.
    enum Told : ubyte { nobody, others, all }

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
        const plan = all.maker.arenaFor(ModeId(wish.mode), wish.size, wish.rated);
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
        stop(person, Told.nobody);          // what they looked for before, with the same people
        Queue.Ticket ticket = {together, plan, now};
        if (wish.rated)
            ticket.rating = together.map!(one => all.characters.rating(one.account, wish.size)).sum / together.length;
        queue.add(ticket);
        tell(ticket);
    }

    /// Everybody on it what they look for. Ready of so many have entered, if a match waits for them.
    private void tell(const ref Queue.Ticket ticket, size_t ready = 0, size_t asked = 0)
    {
        const plan = ticket.plan;
        foreach (one; ticket.people)
            all.presence.send(one.account, SeekState(true, cast(ubyte) ticket.people.length, plan.area.mode.value, cast(ubyte) plan.area.perSide, plan.kind.rated,
                cast(ubyte) ready, cast(ubyte) asked));
    }

    private void tell(const ref Open one)
    {
        foreach (ref ticket; one.found.tickets)
            tell(ticket, one.asked.count!(asked => asked.isReady), one.asked.length);
    }

    /// These look no more. Gone are those of them for whom it ended.
    private void end(const Person[] people, const Person[] gone, Told told, SocialResult why = SocialResult.searchOver)
    {
        foreach (one; people)
        {
            all.presence.send(one.account, SeekState(false));
            const isGone = gone.canFind!(other => other is one);
            if (told == Told.all || told == Told.others && !isGone)
                all.presence.notify(one.account, isGone ? why : SocialResult.searchOver);
        }
    }

    /// Whoever has no other place to be looks for a match by itself: the first one that there is.
    void enter(Person person)
    {
        if (const plan = all.maker.first(AreaEntry.queue))
            queue.add(Queue.Ticket([person], plan, now));
    }

    /// For everybody on their ticket, also when a match waits for them. The others whom it waited for look on.
    void stop(Person person, Told told = Told.others)
    {
        end(queue.remove(person), [person], told);
        const at = open.countUntil!(one => one.asked.any!(asked => asked.person is person));
        if (at >= 0)
            giveUp(at, [person], told);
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
            giveUp(at, open[at].asked.filter!(one => !one.isReady).map!(one => one.person).array, Told.all, SocialResult.unanswered);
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
            return tell(open[at]);
        if (all.characters.storage == Storage.away)     // nothing begins now, and nobody is to blame
            return giveUp(at, null, Told.nobody);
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
        tell(one);
    }

    /// It does not begin. Whoever is on a ticket with one of the gone looks no more. The others look on, and are still the ones who have waited longest.
    private void giveUp(size_t at, const Person[] gone, Told told, SocialResult why = SocialResult.searchOver)
    {
        auto off = open[at];
        open = open.remove(at);
        foreach (ref one; off.asked)
            if (!one.isReady)
                all.presence.send(one.person.account, QuestionGone(one.number));
        foreach (ref ticket; off.found.tickets)
        {
            if (ticket.people.any!(one => gone.canFind!(other => other is one)))
            {
                end(ticket.people, gone, told, why);
                continue;
            }
            queue.add(ticket);
            tell(ticket);
            foreach (one; ticket.people)
                all.presence.notify(one.account, SocialResult.matchOff);
        }
    }

    private void begin(Queue.Found found)
    {
        foreach (side; found.sides)
            foreach (person; side)
                person.character = all.characters.of(person.account);
        foreach (side; found.sides)
            end(side, null, Told.nobody);       // it has been found
        all.travel.reserve(found.sides, found.plan);
        foreach (side; found.sides)
            foreach (person; side)
            {
                all.seats.giveUp(person);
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
