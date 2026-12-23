/// Everything that players keep, and the only one who writes it. Its memory of who is online changes when an answer comes, never before.
module engine.server.characters;

public import engine.server.characters.records;

import engine.game.defs : ClassId;

final class Characters
{
    private static struct Online
    {
        ClassId wish;               /// what the ticket says
        ulong asked;                /// the newest request. Answers to older ones count for nothing
        bool known;
        Character character;
    }

    private Records records;
    private const ubyte level;
    private ulong last;             /// request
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

    /// An area is over. The only one who hears of it, and exactly once for each area. Nothing of it is kept yet.
    void ended(const AreaEnd end)
    {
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
                one.known = true;
                one.character = answer.character;
                one.character.level = level;
                here ~= answer.account;
                break;
            }
        return here;
    }

    private ulong ask(Request request)
    {
        request.number = ++last;
        records.ask(request);
        return request.number;
    }
}
