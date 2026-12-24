/// Duels: challenging somebody, the ring of the place where both stand, and those who look on. A duel is an area like a match, only smaller and entered so.
module engine.server.duels;

import engine.protocol;
import engine.server.area : Outgoing;
import engine.server.areamaker : Running;
import engine.server.arearows : AreaPlan;
import engine.server.characters : AreaEnd;
import engine.server.gate : Gate;
import engine.server.parties : PartyRulesDef;
import engine.server.travel : Person;
import engine.server.watching : Watching;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : any, canFind, countUntil, filter, remove;
import std.array : array;

package final class Duels
{
    private static struct Asked { uint number; ulong from, to; double until; }
    private static struct Refusal { ulong from, to; double until; }

    /// A duel that is fought, and who has been told of it, by session.
    private static struct Ring
    {
        Running where;
        Watching watching;
        bool[uint] told;
    }

    private Whereabouts all;
    private const PartyRulesDef rules;      /// one is asked to a duel as into a party
    private Asked[] asked;
    private Refusal[] refusals;
    private Ring[] rings;
    private double now = 0;

    this(Whereabouts all, const PartyRulesDef rules)
    {
        this.all = all;
        this.rules = rules;
    }

    /// Too late, or one of the two has gone.
    void step(double now)
    {
        this.now = now;
        refusals = refusals.remove!(one => now >= one.until);
        foreach (one; asked.filter!(one => now >= one.until || !standsWith(one.from, one.to)).array)
        {
            withdraw(one);
            if (now >= one.until)
                refuse(one);
            all.presence.notify(one.from, SocialResult.duelOff);
        }
    }

    // ---- the challenge

    void challenge(Person person, const Challenge message)
    {
        void say(SocialResult why, string name = null) { all.presence.notify(person.account, why, name); }
        const name = tidyName(message.name), other = all.presence.accountOf(name);
        if (!other)
            return say(SocialResult.notPlaying, name);
        if (other == person.account)
            return say(SocialResult.yourself);
        if (all.presence.ignores(other, person.account))
            return say(SocialResult.ignoresYou, name);
        if (all.presence.ignores(person.account, other))
            return say(SocialResult.youIgnore, name);
        const both = asked.countUntil!(one => one.from == other && one.to == person.account);
        if (both >= 0)                          // they have asked each other
            return answer(person, AnswerQuestion(asked[both].number, true));
        SocialResult why;
        if (!mayFight(person.account, other, why))
            return say(why, name);
        if (asked.any!(one => one.from == person.account || one.to == person.account || one.from == other || one.to == other))
            return say(SocialResult.isAsked);
        if (refusals.canFind!(one => one.from == person.account && one.to == other))
            return say(SocialResult.saidNo, name);
        const number = all.presence.newQuestion;
        asked ~= Asked(number, person.account, other, now + rules.inviteMs / 1000.0);
        say(SocialResult.challenged, all.presence.nameOf(other));
        all.presence.send(other, Question(number, QuestionKind.duel, all.presence.nameOf(person.account), cast(ubyte)(rules.inviteMs / 1000)));
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = asked.countUntil!(one => one.number == message.question && one.to == person.account);
        if (at < 0)
            return;                             // too late, or it was not theirs to answer
        const one = asked[at];
        withdraw(one);
        if (!message.yes)
        {
            refuse(one);
            return all.presence.notify(one.from, SocialResult.declined, all.presence.nameOf(one.to));
        }
        SocialResult why;
        if (!mayFight(one.from, one.to, why))
        {
            all.presence.notify(one.from, why, all.presence.nameOf(one.to));
            return all.presence.notify(one.to, why, all.presence.nameOf(one.from));
        }
        begin(all.people[one.from], person);
    }

    /// Both are in the same place, and nowhere else soon.
    private bool standsWith(ulong a, ulong b) const
    {
        bool isFree(const Person person) { return person.session && !person.loading && !person.goal && person.where && !person.where.row.kind.ends; }
        const one = a in all.people, other = b in all.people;
        return one && other && isFree(*one) && isFree(*other) && one.where is other.where;
    }

    private bool mayFight(ulong from, ulong to, out SocialResult why) const
    {
        bool no(SocialResult reason) { why = reason; return false; }
        if (!standsWith(from, to))
            return no(SocialResult.memberAway);
        const one = all.people[from], other = all.people[to];
        const plan = ringOf(one);
        if (!plan)
            return no(SocialResult.noRing);
        if (!one.where.area.isNear(one.unit, other.unit, plan.kind.challengeYards))
            return no(SocialResult.tooFar);
        return !all.maker.running.any!((const ring) => ring.around is one.where) || no(SocialResult.ringTaken);
    }

    private const(AreaPlan)* ringOf(const Person person) const
    {
        return all.maker.ringOn(person.where.row.area.map);
    }

    private void begin(Person one, Person other)
    {
        auto around = one.where;
        foreach (person; [one, other])
        {
            all.stopSeeking(person);
            person.character = all.characters.of(person.account);
        }
        all.travel.reserve([[one], [other]], ringOf(one));
        auto ring = one.goal;
        ring.around = around;
        rings ~= Ring(ring, new Watching(ring.area, around.area, ring.row.kind.sendEvery));
        foreach (person; [one, other])
        {
            all.travel.letGo(person);
            all.travel.enter(person);
        }
    }

    private void withdraw(const Asked gone)
    {
        asked = asked.remove!(one => one.number == gone.number);
        all.presence.send(gone.to, QuestionGone(gone.number));
    }

    private void refuse(const Asked one)
    {
        refusals ~= Refusal(one.from, one.to, now + rules.askAgainMs / 1000.0);
    }

    // ---- those who look on

    /// After everybody has heard of their own place, so that a newcomer knows already where they are.
    void tell(Gate gate)
    {
        Ring[] left;
        foreach (ref ring; rings)
        {
            const isThere = all.maker.running.canFind!(one => one is ring.where);
            const news = isThere ? ring.watching.take : ring.watching.farewell;
            const(Outgoing)[] whole;
            bool[uint] here;
            foreach (session, person; all.present)
            {
                if (person.loading || person.where !is ring.where.around)
                    continue;
                const knows = session in ring.told;
                if (!knows && !isThere)
                    continue;
                if (!knows && !whole.length)
                    whole = ring.watching.introduction;
                foreach (ref message; knows ? news : whole)
                    gate.send(session, message.op, message.channel, message.body_);
                here[session] = true;
            }
            ring.told = here;
            if (isThere)
                left ~= ring;
        }
        rings = left;
    }

    /// It is decided. Whoever stands around hears it in words too, and so do the two.
    void ended(const Running one, const AreaEnd end)
    {
        if (!one.around)
            return;
        const won = end.parts.countUntil!(part => part.side == end.winner);
        foreach (person; all.present)
            if (!person.loading && (person.where is one || person.where is one.around))
                all.presence.notify(person.account, won < 0 ? SocialResult.evenDuel : SocialResult.wonDuel, won < 0 ? null : all.presence.nameOf(end.parts[won].account));
    }
}
