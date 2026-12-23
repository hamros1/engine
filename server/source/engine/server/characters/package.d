/// Everything that players keep, and the only one who writes it. Its memory of who is online changes when an answer comes, never before.
module engine.server.characters;

public import engine.server.characters.records;

import engine.game.defs : ClassId;
import engine.server.arearows : AreaEntry;

final class Characters
{
    private static struct Online
    {
        ClassId wish;               /// what the ticket says
        ulong asked;                /// the newest request. Answers to older ones count for nothing
        bool known;
        Character character;
        uint before;                /// matches that they had played when they came
    }

    private Records records;
    private const ubyte level;
    private ulong last;             /// request
    private bool[ulong] open;       /// requests without an answer
    private uint run_;
    private ulong[string] accounts; /// 0 while it is asked for
    private Online[ulong] online;

    /// All characters have this level.
    this(Records records, ubyte level)
    {
        this.records = records;
        this.level = level;
        ask(Request(Request.Kind.run));
    }

    /// The number of this start. 0 until it is known, which is before anybody's character is.
    uint run() const
    {
        return run_;
    }

    /// 0 until it is known. Ask again in a later step.
    ulong accountOf(const(char)[] name)
    {
        if (const known = name in accounts)
            return *known;
        const kept = name.idup;
        accounts[kept] = 0;
        Request request = {kind: Request.Kind.account, name: kept};
        ask(request);
        return 0;
    }

    /// The class that this account plays from its next login on.
    void plays(ulong account, ClassId class_)
    {
        online.require(account).wish = class_;
    }

    /// They logged in. A later step says that they are here.
    void load(ulong account)
    {
        auto one = &online.require(account);
        Request request = {kind: Request.Kind.character, account: account, class_: one.wish};
        one.asked = ask(request);
    }

    /// Of somebody who was loaded, from memory.
    Character of(ulong account) const
    in (online[account].known)
    {
        return online[account].character;
    }

    /// How many matches they have played to the end since they came. One that has just ended counts when it is saved.
    uint played(ulong account) const
    in (online[account].known)
    {
        return online[account].character.played - online[account].before;
    }

    /// An area is over. Only matches count, and of those only that they were played: how one came out is not kept yet.
    void ended(const AreaEnd end)
    {
        if (end.entry != AreaEntry.queue)
            return;
        Request request = {kind: Request.Kind.matchEnded, end: end};
        ask(request);
    }

    /// They are gone, and an answer that is still on its way finds nobody.
    void forget(ulong account)
    {
        online.remove(account);
    }

    /// Once in every step, before anything is asked in it. Gives the accounts that are here now, in the order in which they logged in.
    ulong[] step()
    {
        ulong[] here;
        Answer answer;
        while (records.next(answer))
        {
            if (!open.remove(answer.request.number))
                continue;           // it has come before
            final switch (answer.request.kind)
            {
            case Request.Kind.run:
                run_ = answer.run;
                break;
            case Request.Kind.account:
                accounts[answer.request.name] = answer.account;
                break;
            case Request.Kind.character:
                auto one = answer.account in online;
                if (!one || one.asked != answer.request.number)
                    break;
                if (!one.known)
                    one.before = answer.character.played;
                one.known = true;
                one.character = answer.character;
                one.character.level = level;
                here ~= answer.account;
                break;
            case Request.Kind.matchEnded:
                foreach (i, ref part; answer.request.end.parts)
                    if (auto one = part.account in online)
                        one.character.played = answer.played[i];    // of somebody not known yet all is overwritten when they come
                break;
            }
        }
        return here;
    }

    private ulong ask(Request request)
    {
        request.number = ++last;
        open[last] = true;
        records.ask(request);
        return request.number;
    }
}
