/// Everything that players keep, and the only one who writes it. Its memory of who is online changes when an answer comes, never before.
module engine.server.characters;

public import engine.server.characters.records;
public import engine.server.characters.saving : SavingDef, SavingTables, Storage;

import engine.core.log : Log;
import engine.game.defs : ClassId;
import engine.server.arearows : AreaEntry;
import engine.server.characters.saving : Watch;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind, countUntil, map, remove;

final class Characters
{
    private static struct Online
    {
        ClassId wish;               /// what the ticket says
        ulong asked;                /// the newest request. Answers to older ones count for nothing. 0 when nobody waits for one
        bool known;
        Character character;
        uint before;                /// matches that they had played when they came
    }

    private static struct Open
    {
        Request request;
        double since;
    }

    private Records records;
    private const ubyte level;
    private const SavingDef saving;
    private Watch watch;
    private const Log log;
    private double now;             /// not a number until the first step
    private ulong last;             /// request
    private Open[] open_;           /// requests without an answer, the oldest first
    private ulong[] away;           /// accounts
    private string[] nameless;      /// names whose account was refused in this step
    private uint run_;
    private ulong[string] accounts; /// 0 while it is asked for
    private Online[ulong] online;

    /// All characters have this level. Without a row for saving it waits for ever.
    this(Records records, ubyte level, const SavingDef saving = SavingDef.init, const Log log = Log.init)
    {
        this.records = records;
        this.level = level;
        this.saving = saving;
        this.log = log;
        watch = Watch(saving, log);
        ask(Request(Request.Kind.run));
    }

    /// The number of this start. 0 until it is known, which is before anybody's character is.
    uint run() const
    {
        return run_;
    }

    /// 0 until it is known. Ask again in a later step, unless there is no hope.
    ulong accountOf(const(char)[] name)
    {
        if (const known = name in accounts)
            return *known;
        if (nameless.canFind(name))
            return 0;
        const kept = name.idup;
        accounts[kept] = 0;
        Request request = {kind: Request.Kind.account, name: kept};
        ask(request);
        return 0;
    }

    /// Whoever waits for this account need not go on: saving does not work, or the database refused it. After the next step it can be asked for again.
    bool isHopeless(const(char)[] name) const
    {
        const known = name in accounts;
        return !(known && *known) && (storage == Storage.away || nameless.canFind(name));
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

    /// Whether answers come in time.
    Storage storage() const
    {
        return watch.storage;
    }

    /// Who logged in and has waited for awayMs, or was refused, told once in the step in which it is so. An answer that still comes finds nobody waiting.
    const(ulong)[] turnedAway() const
    {
        return away;
    }

    /// Requests without an answer, the oldest first.
    auto open() const
    {
        return open_.map!(one => one.request);
    }

    /// Once in every step, before anything is asked in it, with the time in seconds. Gives the accounts that are here now, in the order in which they logged in.
    /// Throws a StoreException when nothing can be saved any more: another server has the database, or it refuses a number for this start.
    ulong[] step(double now)
    {
        if (this.now != this.now)
            foreach (ref one; open_)
                one.since = now;
        this.now = now;
        away = null;
        nameless = null;
        ulong[] here;
        Answer answer;
        while (records.next(answer))
        {
            const place = open_.countUntil!(one => one.request.number == answer.request.number);
            if (place < 0)
                continue;           // it has come before
            open_ = place ? open_.remove(place) : open_[1 .. $];
            if (answer.fault.length)
            {
                refused(answer);
                continue;
            }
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
                one.asked = 0;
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
        watch.look(open_.length, open_.length ? ageOf(open_[0]) : 0);
        if (storage == Storage.away)
            here ~= withoutAnswer();
        return here;
    }

    /// Saving does not work. Whoever is in memory with the class that they want need not wait for it, and nobody else waits.
    private ulong[] withoutAnswer()
    {
        ulong[] here;
        foreach (ref request; open_)
        {
            auto one = request.request.kind == Request.Kind.character ? request.request.account in online : null;
            if (!one || one.asked != request.request.number)
                continue;
            const isHere = one.known && one.character.class_ == one.wish;
            one.asked = 0;
            (isHere ? here : away) ~= request.request.account;
        }
        return here;
    }

    /// Asking again would not help. Whoever waits for it is turned away. Without a number for this start nothing can be saved, so that ends the server.
    private void refused(const ref Answer answer)
    {
        const request = &answer.request;
        log.error!"the database refused request %s, %s: %s"(request.number, request.kind == Request.Kind.run ? "a number for this start" : lossOf(*request), answer.fault);
        if (request.kind == Request.Kind.run)
            throw new StoreException(Trouble.refused, "there is no number for this start: " ~ answer.fault);
        if (request.kind == Request.Kind.account)
        {
            accounts.remove(request.name);
            nameless ~= request.name;
        }
        auto one = request.kind == Request.Kind.character ? request.account in online : null;
        if (one && one.asked == request.number)
        {
            one.asked = 0;
            away ~= request.account;
        }
    }

    private double ageOf(const Open one) const
    {
        return (now - one.since) * 1000;
    }

    private ulong ask(Request request)
    {
        request.number = ++last;
        open_ ~= Open(request, now);
        records.ask(request);
        return request.number;
    }
}
