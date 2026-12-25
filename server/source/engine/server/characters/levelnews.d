/// What Characters does with experience, which mixes it in: asks, and knows it from the answer on.
module engine.server.characters.levelnews;

package mixin template LevelNewsOf()
{
    /// What somebody got for something, and it is saved.
    static struct LevelNews
    {
        const Happened what;
        const Taker taker;
        Earned earned;
    }

    private LevelNews[] earned_;

    /// Something is over that gives experience and changes nothing else.
    void earn(const Happened what)
    {
        if (!what.takers.length)
            return;
        Request request = {kind: Request.Kind.earned, earned: what};
        ask(request);
    }

    /// How it stands with their classes now. They rest while they are here too, and only the records count the hours.
    void readLevels(ulong account)
    {
        Request request = {kind: Request.Kind.levels, account: account};
        ask(request);
    }

    /// Answered, told once in the step in which it is so.
    const(LevelNews)[] earned() const
    {
        return earned_;
    }

    private void levelsAnswered(const ref Answer answer)
    {
        foreach (i, ref one; answer.earned.earned)
            earned_ ~= LevelNews(answer.request.earned, answer.request.earned.takers[i], one);
        foreach (ref one; answer.earned.levels)
            if (auto here = one.account in online)
                here.character.levels = one.levels;     // of somebody not known yet all is overwritten when they come
    }
}
