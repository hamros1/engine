/// The player's party as the server told it, what they are asked, and whether a match is looked for.
module engine.client.together;

import engine.core.time : ticksPerSecond;
import engine.protocol.matches : RatingRow;
import engine.protocol.party;
import engine.protocol.seats : SeatNews;
import std.algorithm : countUntil, max, remove;
import std.array : insertInPlace;

struct Together
{
    private static struct Asked
    {
        Question question;
        float left;                 /// steps
    }

    PartyState party;
    PartyNews news;
    SeekState seeks;
    RatingRow[ubyte] ratings;       /// by the size of the match
    bool isRated;                   /// a match for one of them has ended here
    RatingRow rated;                /// and that is what became of it
    SeatNews seat;                  /// whether this match lets one go, or one that was left waits
    private Asked[] questions;      /// the first is seen, and the others wait behind it: a match that is ready, how a mission goes on, and then whatever was asked last

    /// Once in every step. The server says too when nobody asks any more.
    void step()
    {
        foreach (ref one; questions)
            one.left--;
        questions = questions.remove!(one => one.left <= 0);
    }

    void ask(const Question question)
    {
        const at = questions.countUntil!(one => rankOf(one.question.kind) >= rankOf(question.kind));
        questions.insertInPlace(at < 0 ? questions.length : at,
            Asked(Question(question.number, question.kind, question.from.idup, question.seconds, question.mission, question.form), question.seconds * float(ticksPerSecond)));
    }

    private static int rankOf(QuestionKind kind)
    {
        return kind == QuestionKind.match ? 0 : kind == QuestionKind.onwards ? 1 : 2;
    }

    /// Whoever misses that loses the match, so nothing else is asked meanwhile.
    bool hasMatch() const
    {
        return questions.length && questions[0].question.kind == QuestionKind.match;
    }

    size_t waiting() const
    {
        return questions.length;
    }

    /// Those that the server knows. The result of a match is told also when the number is the same.
    void rate(const RatingRow[] all, bool isResult)
    {
        foreach (one; all)
        {
            ratings[one.size] = one;
            if (!isResult)
                continue;
            rated = one;
            isRated = true;
        }
    }

    /// In another area. The numbers of units there are others, so nobody is in sight before the next news.
    void arrive()
    {
        MemberNews[] all;
        foreach (one; news.all)
        {
            one.unit = 0;
            all ~= one;
        }
        news = PartyNews(all);
        isRated = false;
    }

    /// It is answered, or nobody asks any more.
    void end(uint number)
    {
        questions = questions.remove!(one => one.question.number == number);
    }

    /// The highest number of those that wait, or 0. Whatever is asked later has a higher one.
    uint latest() const
    {
        uint number;
        foreach (ref one; questions)
            number = max(number, one.question.number);
        return number;
    }

    /// The one that is seen. False without any.
    bool asks(out Question question, out float share) const
    {
        if (!questions.length)
            return false;
        question = questions[0].question;
        share = questions[0].left / (question.seconds * float(ticksPerSecond));
        return true;
    }

    /// What was last heard of a member. Of oneself, of whoever is away and before the first news it is nothing.
    MemberNews newsOf(size_t member) const
    {
        const at = news.all.countUntil!(one => one.member == member);
        return at < 0 ? MemberNews.init : news.all[at];
    }

    void set(const PartyState told)
    {
        party = PartyState(told.you, told.leader);
        foreach (ref one; told.members)
            party.members ~= PartyMember(one.name.idup, one.class_, one.isHere);
        news = PartyNews.init;      // its numbers are places in the old list
    }
}

unittest // a match that is ready before all others and how a mission goes on after it, whenever the others came
{
    Together one;
    foreach (i, kind; [QuestionKind.party, QuestionKind.match, QuestionKind.duel, QuestionKind.onwards, QuestionKind.journey])
        one.ask(Question(cast(uint) i + 1, kind, "Bo", 60));
    assert(one.hasMatch && one.waiting == 5 && one.latest == 5);
    foreach (number; [2, 4, 5, 3, 1])
    {
        Question asked;
        float share;
        assert(one.asks(asked, share) && asked.number == number && one.hasMatch == (number == 2));
        one.end(number);
    }
    assert(!one.waiting);
}

unittest // of the rest the last question first, and after it the others with the time they have left
{
    Together one;
    one.ask(Question(4, QuestionKind.journey, "Hotaru", 10));
    foreach (_; 0 .. 5 * 60)
        one.step();
    one.ask(Question(5, QuestionKind.party, "Åsa", 2));
    one.ask(Question(6, QuestionKind.duel, "Bo", 60));
    Question asked;
    float share;
    assert(one.asks(asked, share) && asked.number == 6 && asked.from == "Bo" && share == 1 && one.latest == 6);
    one.end(6);
    foreach (_; 0 .. 60)
        one.step();
    assert(one.asks(asked, share) && asked.number == 5 && share == 0.5f);
    foreach (_; 0 .. 60)
        one.step();
    assert(one.asks(asked, share) && asked.number == 4 && share == 0.3f && one.latest == 4);
    one.end(4);
    assert(!one.asks(asked, share) && !one.latest);
}

unittest // a match that was worth less than half a point has a result too, and what is told after the login is none
{
    Together one;
    one.rate([RatingRow(2, 1500, 1500, 9, 5)], false);
    assert(!one.isRated && one.ratings[2].rating == 1500);
    one.rate([RatingRow(2, 1500, 1500, 10, 6)], true);
    assert(one.isRated && one.rated.played == 10);
}

unittest // after a journey the health is still known, and the unit is not
{
    Together one;
    one.news = PartyNews([MemberNews(1, 2, 7, 128, false)]);
    one.arrive();
    assert(one.newsOf(1) == MemberNews(1, 2, 0, 128, false));
}
