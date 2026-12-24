/// The seat of whoever leaves a match before its end: a computer plays on as their unit, and they may take it back while the match runs.
/// Which matches let one go is in the rows (area_kinds, mayLeave). It knows accounts and their seats, and nothing of what is fought about.
module engine.server.seats;

import engine.game.unit : UnitId;
import engine.protocol;
import engine.server.areamaker : computerName, Running;
import engine.server.arearows : AreaEntry;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : canFind, countUntil, filter, remove;
import std.array : array;

package final class Seats
{
    /// Of somebody who has left a match once. It is theirs until the match is over or they look for another.
    private static struct Seat
    {
        Running where;
        UnitId unit;
        uint since;                 /// the step in which they left it last
        uint away;                  /// steps before that
        bool isTaken;               /// they are back
    }

    private static struct Asked { uint number; Person person; Running where; double until; }

    private Whereabouts all;
    private const uint askMs;       /// one is asked as into a party
    private Seat[ulong] seats;      /// by account
    private Asked[] asked;
    private SeatNews[uint] told;    /// by session
    private double now = 0;

    this(Whereabouts all, uint askMs)
    {
        this.all = all;
        this.askMs = askMs;
    }

    private bool mayLeave(const Person person) const
    {
        return person.where && person.where.row.kind.mayLeave && !person.where.area.isOver && all.maker.first(AreaEntry.login);
    }

    /// They pressed it. They are asked once whether they are sure.
    void leave(Person person, const LeaveArea message)
    {
        if (!mayLeave(person) || person.where.number.area != message.matchId || asked.canFind!(one => one.person is person))
            return;
        const number = all.presence.newQuestion;
        asked ~= Asked(number, person, person.where, now + askMs / 1000.0);
        all.presence.send(person.account, Question(number, QuestionKind.leaveMatch, null, cast(ubyte)(askMs / 1000)));
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = asked.countUntil!(one => one.number == message.question && one.person is person);
        if (at < 0)
            return;                 // it was somebody else's to answer, or too late
        const isHere = asked[at].where is person.where;
        withdraw(asked[at].number);
        if (message.yes && isHere && mayLeave(person))
            go(person);
    }

    /// Only they: whoever is with them in a party stays.
    private void go(Person person)
    {
        auto where = person.where;
        const unit = person.unit;
        auto old = person.account in seats;
        if (old && old.where is where)
        {
            old.since = where.area.now;
            old.isTaken = false;
        }
        else
            seats[person.account] = Seat(where, unit, where.area.now);
        where.area.handOver(unit, computerName, &all.maker.mindFor);
        all.travel.stepOut(person);
        person.character = all.characters.of(person.account);
        all.settle(person);
    }

    /// Back as the unit is now.
    void take(Person person, const TakeSeat message)
    {
        auto seat = person.account in seats;
        if (!seat || seat.isTaken || seat.where.number.area != message.matchId || !isOpen(seat.where) || person.goal || !person.where || person.where.row.kind.ends)
            return;
        seat.away += seat.where.area.now - seat.since;
        seat.isTaken = true;
        all.stopSeeking(person);
        person.character = all.characters.of(person.account);
        seat.where.area.takeOver(seat.unit, person.character.name);
        person.goal = seat.where;
        person.seat = seat.unit;
        all.travel.letGo(person);
        all.travel.enter(person);
        all.bringKept(person);
    }

    /// They look for another match.
    void giveUp(Person person)
    {
        seats.remove(person.account);
    }

    /// Whether a match counts for them: they were there for at least half of its steps. Ours, and not agreed yet. A lost line is no leaving: the seat was theirs.
    bool wasThere(ulong account, const Running where) const
    {
        const seat = account in seats;
        return !seat || seat.where !is where || 2 * seat.away <= where.area.now;
    }

    private bool isOpen(const Running where) const
    {
        return !where.area.isOver && all.maker.running.canFind!(one => one is where);
    }

    /// Once in every step, after everybody is where they are and was told so.
    void step(double now)
    {
        this.now = now;
        foreach (account; seats.keys)
            if (!isOpen(seats[account].where))
                seats.remove(account);
        foreach (one; asked.filter!(one => now >= one.until || !one.person.session || one.person.where !is one.where || !isOpen(one.where)).array)
            withdraw(one.number);
        foreach (session; told.keys)
            if (session !in all.present)
                told.remove(session);
        foreach (session, person; all.present)
        {
            if (person.loading || !person.where)
                continue;
            const news = newsFor(person);
            if (told.get(session, SeatNews.init) == news)
                continue;
            told[session] = news;
            all.presence.send(person.account, news);
        }
    }

    private SeatNews newsFor(const Person person) const
    {
        if (mayLeave(person))
            return SeatNews(SeatState.mayLeave, person.where.number.area);
        const seat = person.account in seats;
        return seat && !seat.isTaken && !person.where.row.kind.ends ? SeatNews(SeatState.kept, seat.where.number.area) : SeatNews.init;
    }

    private void withdraw(uint number)
    {
        const at = asked.countUntil!(one => one.number == number);
        const account = asked[at].person.account;
        asked = asked.remove(at);
        all.presence.send(account, QuestionGone(number));
    }
}
