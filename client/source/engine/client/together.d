/// The player's party as the server told it, what they are asked, and whether a match is looked for.
module engine.client.together;

import engine.core.time : ticksPerSecond;
import engine.protocol.matches : RatingRow;
import engine.protocol.party;
import engine.protocol.seats : SeatNews;
import std.algorithm : countUntil, max, remove;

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
    private Asked[] questions;      /// the oldest first, but before all others whether a mission goes on or a match begins: the others wait for it

    /// Once in every step. The server says too when nobody asks any more.
    void step()
    {
        foreach (ref one; questions)
            one.left--;
        questions = questions.remove!(one => one.left <= 0);
    }

    void ask(const Question question)
    {
        auto one = Asked(Question(question.number, question.kind, question.from.idup, question.seconds, question.mission, question.form), question.seconds * float(ticksPerSecond));
        questions = question.kind == QuestionKind.onwards || question.kind == QuestionKind.match ? one ~ questions : questions ~ one;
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

    /// The first of them. False without any.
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

unittest // the oldest question first, for as long as it is asked
{
    Together one;
    one.ask(Question(4, QuestionKind.party, "Bo", 2));
    one.ask(Question(5, QuestionKind.party, "Åsa", 60));
    foreach (_; 0 .. 60)
        one.step();
    Question asked;
    float share;
    assert(one.asks(asked, share) && asked.number == 4 && share == 0.5f);
    foreach (_; 0 .. 60)
        one.step();
    assert(one.asks(asked, share) && asked.number == 5 && asked.from == "Åsa");
    one.end(5);
    assert(!one.asks(asked, share));
}

unittest // whether a mission goes on is asked before an older invitation, which is still there afterwards
{
    Together one;
    one.ask(Question(4, QuestionKind.party, "Bo", 60));
    one.ask(Question(5, QuestionKind.onwards, "Hotaru", 30));
    Question asked;
    float share;
    assert(one.asks(asked, share) && asked.number == 5);
    one.end(5);
    assert(one.asks(asked, share) && asked.number == 4);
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
