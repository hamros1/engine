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

    /// Something about deeds. A later step says what came of it, but what one shows counts at once: however often that changes, only one choice is being saved
    /// at a time, and then the last.
    void deed(ulong account, const DeedRequest what)
    {
        if (what.kind == DeedRequest.Kind.wear)
        {
            online[account].character.deeds.worn = what.worn;
            if (!online[account].wears)
                saveWorn(account);
            return;
        }
        Request request = {kind: Request.Kind.deeds, account: account, deed: what};
        ask(request);
    }

    private void saveWorn(ulong account)
    {
        auto one = &online[account];
        one.wears = true;
        one.wearing = one.character.deeds.worn;
        Request request = {kind: Request.Kind.deeds, account: account, deed: DeedRequest(DeedRequest.Kind.wear, Fight.init, one.wearing)};
        ask(request);
    }

    /// An answer, or a refusal. The same is not asked again.
    private void wornSaved(ulong account)
    {
        auto one = account in online;
        if (!one || !one.wears)
            return;
        one.wears = false;
        if (one.wearing != one.character.deeds.worn)
            saveWorn(account);
    }

    /// Answered, told once in the step in which it is so.
    const(DeedNews)[] deeds() const
    {
        return deeds_;
    }

    /// Everybody who took part has done this mission. Nobody is told before it is saved.
    void won(const AreaEnd end, MissionId mission)
    in (end.parts.length)
    {
        Request request = {kind: Request.Kind.missionWon, end: end, mission: mission};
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
        if (asked.kind == DeedRequest.Kind.wear)
            wornSaved(answer.request.account);
        if (asked.kind == DeedRequest.Kind.fight && asked.fight.how.isWon)
            foreach (i, ref part; asked.fight.parts)
                done(part.account, asked.fight.how.key.mission, answer.deed.fought[i].isDone);
    }
}
