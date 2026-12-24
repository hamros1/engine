/// Everything that players keep, and the only one who writes it. Its memory of who is online changes when an answer comes, never before.
module engine.server.characters;

public import engine.server.characters.records;
public import engine.server.characters.relations : became, Bond, Known, Tie;
public import engine.server.characters.saving : SavingDef, SavingTables, Storage;

import engine.core.log : Log;
import engine.game.defs : ClassId, TalentId;
import engine.game.talks : MissionId;
import engine.protocol.social : SocialResult, Wish;
import engine.server.arearows : AreaEntry;
import engine.server.characters.saving : Watch;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind, countUntil, map, remove;
import std.conv : text;

final class Characters
{
    private static struct Online
    {
        ulong asked;                /// the newest request. Answers to older ones count for nothing. 0 when nobody waits for one
        bool known;
        Character character;
        uint before;                /// matches that they had played when they came
        Known[ulong] others;        /// whom they know, by account
        bool saves;                 /// these talents are on their way to be saved, and no others are sent before the answer
        const(TalentId)[] saving;
    }

    static struct New
    {
        ulong account;
        Made made;
    }

    /// What came of a wish.
    static struct Related
    {
        ulong account;
        string by;                  /// their name
        string name;                /// as they wrote it, if there is nobody
        SocialResult result;        /// cannotSave: it was refused
        Known other;
        Tie before;
    }

    static struct Reported
    {
        ulong account, other;
        bool isSaved;
    }

    /// Somebody has done a mission, and it is saved.
    static struct Won
    {
        ulong account;
        MissionId mission;
        bool isNew;                 /// for the first time
    }

    /// What somebody owns was to change.
    static struct Changed
    {
        ulong account, request;
        bool isSaved;               /// otherwise it was refused, and nothing has changed
    }

    private static struct Open
    {
        Request request;
        double since;
        string by;                  /// the name of whoever wishes it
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
    private New[] made_;
    private Related[] related_;
    private Reported[] reported_;
    private Won[] won_;
    private Changed[] changed_;
    private uint run_;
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

    /// They logged in. A later step says that they are here.
    void load(ulong account)
    {
        saveLast(account);
        Request request = {kind: Request.Kind.look, account: account};
        online.require(account).asked = ask(request);
    }

    /// Of somebody who is here and waits for nothing. A later step says what came of it.
    void create(ulong account, string name, ClassId class_)
    in (online[account].known && !online[account].asked)
    {
        Request request = {kind: Request.Kind.create, account: account, name: name, class_: class_};
        online[account].asked = ask(request);
    }

    /// The class that they play from now on. Nobody waits until that is saved: if it never is, the next login shows the one before.
    void play(ulong account, ClassId class_)
    in (of(account).number)
    {
        online[account].character.class_ = class_;
        Request request = {kind: Request.Kind.play, account: account, class_: class_};
        ask(request);
    }

    /// These talents from now on. As with the class nobody waits for it. However often they change, only one choice is being saved at a time, and then the last.
    void keep(ulong account, const TalentId[] kept)
    in (of(account).number)
    {
        online[account].character.kept = kept;
        if (!online[account].saves)
            saveKept(account);
    }

    private void saveKept(ulong account)
    {
        auto one = &online[account];
        one.saves = true;
        one.saving = one.character.kept;
        Request request = {kind: Request.Kind.keep, account: account, kept: one.saving};
        ask(request);
    }

    /// Before what is in memory is gone.
    private void saveLast(ulong account)
    {
        const one = account in online;
        if (one && one.saves && one.saving != one.character.kept)
            saveKept(account);
    }

    /// An answer, or a refusal.
    private void keptSaved(ulong account)
    {
        auto one = account in online;
        if (!one || !one.saves)
            return;
        one.saves = false;
        if (one.saving != one.character.kept)
            saveKept(account);
    }

    /// Of somebody who was loaded, from memory. Without a number: they have none.
    Character of(ulong account) const
    in (online[account].known)
    {
        return online[account].character;
    }

    bool isLoaded(ulong account) const
    {
        const one = account in online;
        return one && one.known;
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

    /// Everybody who took part has done this mission. Nobody is told before it is saved.
    void won(const AreaEnd end, MissionId mission)
    in (end.parts.length)
    {
        Request request = {kind: Request.Kind.missionWon, end: end, mission: mission};
        ask(request);
    }

    /// About whoever has this name. A later step says what came of it.
    void relate(ulong account, Wish wish, string name)
    in (of(account).number)
    {
        Request request = {kind: Request.Kind.relate, account: account, wish: wish, name: name};
        ask(request);
    }

    void report(ulong account, ulong other, string lines)
    in (of(account).number)
    {
        Request request = {kind: Request.Kind.report, account: account, other: other, lines: lines};
        ask(request);
    }

    /// All of it or nothing. A later step says what came of it, and until then what they own is what it was. Gives the number of the request.
    ulong change(ulong account, const ItemChange change)
    in (of(account).number && !problemOf(change))
    {
        Request request = {kind: Request.Kind.items, account: account, change: change};
        return ask(request);
    }

    /// For an account that has a character, whether they are here or not. It waits for room in their bags. Asked for again with the same reason and cause it gives nothing.
    ulong give(ulong account, const ItemChange gift)
    in (gift.cause && !problemOf(gift))
    {
        Request request = {kind: Request.Kind.items, account: account, change: gift};
        return ask(request);
    }

    /// For several people at once, whether they are here or not: all of it or nothing. A later step says so of each of them.
    ulong deal(const ItemDeal[] deals)
    {
        Request request = {kind: Request.Kind.deal, deals: deals};
        return ask(request);
    }

    /// Likewise: this set as it is from now on.
    ulong change(ulong account, const EquipmentSet set)
    in (of(account).number)
    {
        Request request = {kind: Request.Kind.set, account: account, set: set};
        return ask(request);
    }

    /// Something of theirs is in no table any more. It stays as it is, and nobody can move it.
    void warn(ulong account, const Item item) const
    {
        log.warning!"item %s of account %s is of kind %s, which does not exist"(item.id, account, item.type.value);
    }

    /// Changes that were answered, told once in the step in which it is so.
    const(Changed)[] changed() const
    {
        return changed_;
    }

    /// Whom they know, by account. Nobody, of somebody who is not loaded.
    const(Known[ulong]) known(ulong account) const
    {
        auto one = account in online;
        return one ? one.others : null;
    }

    /// Wishes that were answered, told once in the step in which it is so.
    const(Related)[] related() const
    {
        return related_;
    }

    /// Missions that were saved as done, likewise.
    const(Won)[] won() const
    {
        return won_;
    }

    /// Reports that were answered, likewise.
    const(Reported)[] reported() const
    {
        return reported_;
    }

    /// They are gone, and an answer that is still on its way finds nobody.
    void forget(ulong account)
    {
        saveLast(account);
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

    /// Whose question for a new character was answered, told once in the step in which it is so.
    const(New)[] made() const
    {
        return made_;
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
        made_ = null;
        related_ = null;
        reported_ = null;
        won_ = null;
        changed_ = null;
        ulong[] here;
        Answer answer;
        while (records.next(answer))
        {
            const place = open_.countUntil!(one => one.request.number == answer.request.number);
            if (place < 0)
                continue;           // it has come before
            const by = open_[place].by;
            open_ = place ? open_.remove(place) : open_[1 .. $];
            if (answer.fault.length)
            {
                refused(answer);
                continue;
            }
            foreach (ref other; answer.goods)
            {
                changed_ ~= Changed(other.account, answer.request.number, true);
                if (auto one = other.account in online)
                    one.character.goods = other.goods;      // of somebody not known yet, as below
            }
            final switch (answer.request.kind)
            {
            case Request.Kind.run:
                run_ = answer.run;
                break;
            case Request.Kind.look:
            case Request.Kind.create:
                const account = answer.request.account;
                auto one = account in online;
                if (!one || one.asked != answer.request.number)
                    break;
                if (!one.known)
                    one.before = answer.character.played;
                one.asked = 0;
                one.known = true;
                one.character = answer.character;
                one.character.level = level;
                if (answer.request.kind == Request.Kind.look)
                {
                    here ~= account;
                    one.others = null;
                    foreach (ref other; answer.known)
                        one.others[other.account] = other;
                }
                else
                    made_ ~= New(account, answer.made);
                break;
            case Request.Kind.play, Request.Kind.items, Request.Kind.deal, Request.Kind.set:
                break;
            case Request.Kind.report:
                reported_ ~= Reported(answer.request.account, answer.request.other, true);
                break;
            case Request.Kind.relate:
                related(answer, by);
                break;
            case Request.Kind.keep:
                keptSaved(answer.request.account);
                break;
            case Request.Kind.missionWon:
                foreach (i, ref part; answer.request.end.parts)
                {
                    won_ ~= Won(part.account, answer.request.mission, answer.isNew[i]);
                    auto one = part.account in online;
                    if (one && !one.character.done.canFind(answer.request.mission))
                        one.character.done ~= answer.request.mission;       // of somebody not known yet, as above
                }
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

    /// Both of them know it from now on.
    private void related(const ref Answer answer, string by)
    {
        const account = answer.request.account;
        const other = answer.known.length ? answer.known[0] : Known.init;
        // What was known until now, by either of them. If nobody is here nothing is new to anybody
        Tie before = other.tie;
        if (auto one = other.account in online)
            before = one.others.get(account, Known.init).tie.turned;
        if (auto one = account in online)
            before = one.others.get(other.account, Known.init).tie;
        const isNew = other.account && before != other.tie;
        related_ ~= Related(account, by, answer.request.name, isNew ? became(answer.request.wish, other.tie) : answer.social, other, before);
        void keep(ulong whose, Known one)
        {
            if (auto found = whose in online)
            {
                if (one.tie == Tie.init)
                    found.others.remove(one.account);
                else
                    found.others[one.account] = one;
            }
        }
        if (!other.account)
            return;
        keep(account, other);
        keep(other.account, Known(account, by, other.tie.turned));
    }

    /// Saving does not work. Whoever is in memory need not wait for it, and nobody else waits.
    private ulong[] withoutAnswer()
    {
        ulong[] here;
        foreach (ref request; open_)
        {
            auto one = request.request.account in online;
            if (!one || one.asked != request.request.number)
                continue;
            const isHere = one.known && request.request.kind == Request.Kind.look;
            one.asked = 0;
            (isHere ? here : away) ~= request.request.account;
        }
        return here;
    }

    /// Asking again would not help. Whoever waits for it is turned away. Without a number for this start nothing can be saved, so that ends the server.
    private void refused(const ref Answer answer)
    {
        const request = &answer.request;
        log.error!"the database refused request %s, %s: %s"(request.number, request.kind == Request.Kind.run ? "a number for this start" : request.kind == Request.Kind.look ? text("who account ", request.account, " is") : lossOf(*request), answer.fault);
        if (request.kind == Request.Kind.run)
            throw new StoreException(Trouble.refused, "there is no number for this start: " ~ answer.fault);
        if (request.kind == Request.Kind.relate)
            related_ ~= Related(request.account, null, request.name, SocialResult.cannotSave);
        if (request.kind == Request.Kind.report)
            reported_ ~= Reported(request.account, request.other);
        if (request.kind == Request.Kind.items || request.kind == Request.Kind.set)
            changed_ ~= Changed(request.account, request.number);
        auto one = request.account in online;
        if (one && request.kind == Request.Kind.keep)
            one.saves = false;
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
        const one = request.account in online;
        open_ ~= Open(request, now, one ? one.character.name : null);
        records.ask(request);
        return request.number;
    }
}
