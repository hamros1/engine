/// What Characters does with deeds and missions that are done, which mixes it in: asks, and knows it from the answer on.
module engine.server.characters.deednews;

package mixin template DeedNewsOf()
{
    /// What came of something about deeds.
    static struct DeedNews
    {
        ulong account;              /// whose wish it was, or 0
        const DeedRequest asked;
        DeedAnswer answer;
        bool isRefused;             /// nothing was saved, and never will be
    }

    /// Somebody has done a mission, and it is saved.
    static struct Won
    {
        ulong account;
        MissionId mission;
        bool isNew;                 /// for the first time
    }

    private DeedNews[] deeds_;
    private Won[] won_;

    /// Something about deeds. A later step says what came of it, but what one shows counts at once.
    /// Earned: the experience for the same fight.
    void deed(ulong account, const DeedRequest what, const Happened earned = Happened.init)
    {
        if (what.kind == DeedRequest.Kind.wear)
            online[account].character.deeds.worn = what.worn;
        Request request = {kind: Request.Kind.deeds, account: account, deed: what, earned: earned};
        ask(request);
    }

    /// Answered, told once in the step in which it is so.
    const(DeedNews)[] deeds() const
    {
        return deeds_;
    }

    /// Everybody who took part has done this mission. Nobody is told before it is saved.
    void won(const AreaEnd end, MissionId mission, const Happened earned = Happened.init)
    in (end.parts.length)
    {
        Request request = {kind: Request.Kind.missionWon, end: end, mission: mission, earned: earned};
        ask(request);
    }

    /// Missions that were saved as done, told likewise.
    const(Won)[] won() const
    {
        return won_;
    }

    /// Of somebody not known yet all is overwritten when they come.
    private void done(ulong account, MissionId mission, bool isNew)
    {
        won_ ~= Won(account, mission, isNew);
        auto one = account in online;
        if (one && !one.character.done.canFind(mission))
            one.character.done ~= mission;
    }

    private void deedAnswered(const ref Answer answer)
    {
        const asked = &answer.request.deed;
        deeds_ ~= DeedNews(answer.request.account, *asked, DeedAnswer(answer.deed.tupleof));
        foreach (ref one; answer.deed.books)
            if (auto here = one.account in online)
            {
                const worn = here.character.deeds.worn;     // they may have chosen something else since
                here.character.deeds = one.book;
                here.character.deeds.worn = worn;
            }
        if (asked.kind == DeedRequest.Kind.fight && asked.fight.how.isWon)
            foreach (i, ref part; asked.fight.parts)
                done(part.account, asked.fight.how.key.mission, answer.deed.fought[i].isDone);
    }
}
