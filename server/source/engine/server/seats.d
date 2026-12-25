/// The seat of whoever leaves a match before its end: a computer plays on as their unit, and they may take it back while the match runs.
/// Which matches let one go is in the rows (area_kinds, mayLeave). It knows accounts and their seats, and nothing of what is fought about.
module engine.server.seats;

import engine.game.changing : classToBe;
import engine.game.unit : UnitId;
import engine.protocol;
import engine.server.areamaker : computerName, Running;
import engine.server.arearows : AreaEntry;
import engine.server.characters : AreaEnd;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : canFind, countUntil, filter, remove, sort;
import std.array : array;

package final class Seats
{
    /// Of somebody in a match that lets one go, from their first step in it to its end.
    private static struct Seat
    {
        Running where;
        UnitId unit;
        uint there;                 /// steps in which they had it, and a line
        uint counted;               /// the last step that was looked at
        bool isLeft;                /// a computer has it
        bool isGivenUp;             /// for good
    }

    private static struct Asked
    {
        uint number;
        Person person;
        uint session;               /// another line has not heard the question
        Running where;
        double until;
        QuestionKind kind;
    }

    private Whereabouts all;
    private const uint askMs;       /// one is asked as into a party
    private Seat[ulong][uint] seats;    /// by area and account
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

    /// Without anybody else there is no match any more, and that is what they are asked.
    private QuestionKind kindFor(const Person person) const
    {
        foreach (other; all.people)
            if (other !is person && other.where is person.where)
                return QuestionKind.leaveMatch;
        return QuestionKind.endMatch;
    }

    /// They pressed it. They are asked once whether they are sure.
    void leave(Person person, const LeaveArea message)
    {
        if (!mayLeave(person) || person.where.number.area != message.matchId || asked.canFind!(one => one.person is person && one.session == person.session))
            return;
        ask(person, now + askMs / 1000.0);
    }

    private void ask(Person person, double until)
    {
        import std.math : ceil;
        const number = all.presence.newQuestion, kind = kindFor(person);
        asked ~= Asked(number, person, person.session, person.where, until, kind);
        all.presence.send(person.account, Question(number, kind, null, cast(ubyte) ceil(until - now)));
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = asked.countUntil!(one => one.number == message.question && one.person is person);
        if (at < 0)
            return;                 // it was somebody else's to answer, or too late
        const isHere = asked[at].where is person.where;
        withdraw(asked[at].number);
        if (message.yes && isHere && mayLeave(person))
        {
            go(person);
            person.character = all.characters.of(person.account);
            all.settle(person);
        }
    }

    /// Only they: whoever is with them in a party stays.
    private void go(Person person)
    {
        auto where = person.where;
        seatOf(person).isLeft = true;
        where.area.handOver(person.unit, computerName, &all.maker.mindFor);
        all.travel.stepOut(person);
    }

    /// Back as the unit is now. The computer plays it until they do.
    void take(Person person, const TakeSeat message)
    {
        auto seat = kept(person.account);
        if (!seat || seat.where.number.area != message.matchId || person.goal || !person.where || person.where.row.kind.ends)
            return;
        seat.isLeft = false;
        all.stopSeeking(person);
        person.character = all.characters.of(person.account);
        seat.where.area.takeOver(seat.unit, person.character.name);
        person.goal = seat.where;
        person.seat = seat.unit;
        all.travel.letGo(person);
        all.travel.enter(person);
        all.bringKept(person);
    }

    /// Another match begins for them.
    void giveUp(const Person person)
    {
        foreach (ref those; seats)
            if (auto seat = person.account in those)
                seat.isGivenUp |= seat.isLeft;
    }

    /// For whom this match counts, which is over now: whoever was there for at least half of its steps, wherever they are by now. Half is ours, and not agreed yet.
    AreaEnd.Part[] partsOf(const Running where) const
    {
        AreaEnd.Part[] parts;
        const those = where.number.area in seats;
        if (!those)
            return parts;
        foreach (account; (*those).keys.sort!((a, b) => (*those)[a].unit.value < (*those)[b].unit.value))
            if (2 * ((*those)[account].there + 1) >= where.area.now)        // the last step is not counted yet
            {
                const unit = &where.area.state.unit((*those)[account].unit);
                parts ~= AreaEnd.Part(account, unit.side, classToBe(*unit));
            }
        return parts;
    }

    /// As whom they were in this match, wherever they are by now. None: nobody could leave it.
    UnitId unitOf(ulong account, const Running where) const
    {
        const those = where.number.area in seats;
        const seat = those ? account in *those : null;
        return seat ? seat.unit : UnitId.init;
    }

    private ref Seat seatOf(const Person person)
    {
        return seats.require(person.where.number.area).require(person.account, Seat(cast() person.where, person.unit));
    }

    private Seat* kept(ulong account)
    {
        foreach (ref those; seats)
            if (auto seat = account in those)
                if (seat.isLeft && !seat.isGivenUp && isOpen(seat.where))
                    return seat;
        return null;
    }

    private bool isOpen(const Running where) const
    {
        return !where.area.isOver && all.maker.running.canFind!(one => one is where);
    }

    /// Once in every step, after everybody is where they are and was told so.
    void step(double now)
    {
        this.now = now;
        foreach (area; seats.keys)
            if (!seats[area].length || !isOpen(seats[area].byValue.front.where))
                seats.remove(area);
        Person[] lost;
        foreach (person; all.people)
        {
            if (!mayLeave(person))
                continue;
            auto seat = &seatOf(person);
            const hasLine = person.session && !person.loading;
            seat.there += hasLine && seat.counted != person.where.area.now;
            seat.counted = person.where.area.now;
            const after = person.where.row.kind.standInMs;
            if (!hasLine && after && (now - person.lostAt) * 1000 >= after)
                lost ~= person;
        }
        foreach (person; lost)
            go(person);             // as if they had left
        foreach (one; asked.filter!(one => now >= one.until || one.session != one.person.session || one.person.where !is one.where || !isOpen(one.where)).array)
            withdraw(one.number);
        foreach (one; asked.filter!(one => one.kind != kindFor(one.person)).array)
        {
            withdraw(one.number);   // others have come or gone, and what they were asked is not true any more
            ask(one.person, one.until);
        }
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

    private SeatNews newsFor(const Person person)
    {
        if (mayLeave(person))
            return SeatNews(SeatState.mayLeave, person.where.number.area);
        const seat = person.where.row.kind.ends ? null : kept(person.account);
        return seat ? SeatNews(SeatState.kept, seat.where.number.area) : SeatNews.init;
    }

    private void withdraw(uint number)
    {
        const at = asked.countUntil!(one => one.number == number);
        const account = asked[at].person.account;
        asked = asked.remove(at);
        all.presence.send(account, QuestionGone(number));
    }
}
