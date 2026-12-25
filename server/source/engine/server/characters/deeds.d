/// What is kept of the deeds of players, and what one fight changes of it. The steps stand here once, for memory and for the database: whoever keeps it only
/// reads and writes. All of it happens in one transaction. docs/PLANS.md, section 57.
module engine.server.characters.deeds;

import engine.game.deeds;
import engine.game.talks : MissionId;
import engine.server.characters.goods : ItemChange, ItemsWithin, Taking;
import engine.server.characters.records : RunArea;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind, sort;
import std.conv : text;

/// What one shows, each a row or 0.
struct WornDeeds
{
    uint title;
    uint vow;                               /// whose sign stands beside it
    uint shadow, sign;
}

/// One of golden_vows with which a title was won.
struct VowKnown
{
    uint vow;                               /// a talent
    ubyte friends;                          /// that were with them the first time
}

struct TitleKnown
{
    uint title;
    FormKey key;                            /// what it was won for
    ubyte friends;                          /// likewise
    const(VowKnown)[] vows;                 /// in the order in which they won it so. With any of them it is golden
}

/// Everything about the deeds of one person.
struct DeedBook
{
    const(FormStanding)[] forms;            /// by mission and form
    const(TitleKnown)[] titles;             /// by number
    const(uint)[] items;                    /// that a deed gave them, or marks. By number
    WornDeeds worn;
}

/// Of one person: it is over for them. The receipt is the area and the account.
struct FightPart
{
    ulong account;
    ubyte phases;                           /// that they got through
    const(uint)[] vows;                     /// of golden_vows, kept from the first step to the last
}

/// One fight, told once when it ends, and before that for whoever goes home earlier.
struct Fight
{
    RunArea area;
    FormFight how;
    const(FightPart)[] parts;
    const(FormRewardDef)[] rewards;         /// the rows of this form
}

/// What it came to for one of them. The same again when it is asked a second time.
struct Fought
{
    FormGain gain;
    bool isBest, isFirst;                   /// nobody has been faster alone, nobody had won it before them
    bool isDone;                            /// the mission too, for the first time
    const(uint)[] items;                    /// that this fight gave them
    const(uint)[] vows;                     /// with which they had never won a title of this form. By number
    ulong loser;                            /// whose the pieces of the fastest were until now, if it was somebody else, or 0
    uint times;                             /// how often they have won the mission now
}

/// For the wall: who won a form before anybody else, and who was the fastest alone.
struct FormRecord
{
    FormKey key;
    const(string)[] first;                  /// names, by the alphabet
    ulong holder;                           /// an account, or 0
    string holderName;
    uint holderMs;
}

/// How many people have won a form.
struct FormCount
{
    FormKey key;
    ulong won, withVow;
}

struct ThingCount
{
    uint what;
    ulong many;
}

/// How many have what.
struct Census
{
    ulong people;
    const(FormCount)[] forms;
    const(ThingCount)[] titles, golden, items;
}

/// Done: from now on they have it. AlreadyTheirs: they had it before, and paid nothing.
enum Bought : ubyte { none, done, alreadyTheirs, tooFewMarks }

struct DeedRequest
{
    enum Kind : ubyte
    {
        fight,
        wear,                               /// this from now on
        buy,                                /// the receipt is the number of this start and of the request
        census,                             /// the records, and how many have what
        owed,                               /// what the rows give now for forms that they won before. Asked again it gives nothing
    }

    Kind kind;
    Fight fight;
    WornDeeds worn;
    MarkWareDef ware;
    const(FormRewardDef)[] owed;            /// rows of any form
    const(ItemChange)[] gifts;              /// each piece that it may give, ready. The cause is the kind
    const(Taking)[] takes;                  /// each that it may take from whoever had it
}

struct BookOf
{
    ulong account;
    DeedBook book;
}

struct DeedAnswer
{
    const(Fought)[] fought;                 /// in the order of the parts
    const(BookOf)[] books;                  /// of everybody to whom something may have changed, whole
    const(FormRecord)[] records;            /// all of them, but not after wear
    Census census;
    Bought bought;
}

/// Where it is kept. All steps of a request are within one transaction, and accounts are those of the request.
interface DeedShelf
{
    /// Whether this person has a character.
    bool isThere(ulong account);
    DeedBook book(ulong account);
    const(FormRecord)[] records();

    /// Whether this fight was counted for them, and what it came to, without the items and the vows.
    bool receipt(RunArea area, ulong account, out Fought before);
    void keepReceipt(RunArea area, ulong account, const FormFight how, const Fought fought);

    void keep(ulong account, const FormStanding standing, RunArea area);
    /// Nothing happens if they have it.
    void keepTitle(ulong account, uint title, FormKey key, ubyte friends);
    /// The same. They have the title. No area: it was not won now.
    void keepVow(ulong account, uint title, const VowKnown vow, RunArea area);
    const(uint)[] vowsFrom(ulong account, RunArea area);
    void keepWorn(ulong account, const WornDeeds worn);
    /// True if it is new to them. The area is that of the fight, or none if it was bought with this request.
    bool keepItem(ulong account, uint item, RunArea area, ulong request);
    void dropItem(ulong account, uint item);
    const(uint)[] itemsFrom(ulong account, RunArea area);
    bool isBoughtBy(ulong account, uint item, ulong request);

    /// The mission is done once more. True: for them for the first time. Times: how often it is now.
    bool keepDone(ulong account, MissionId mission, RunArea area, out uint times);
    /// Exactly one area is ever the first, whoever asks at the same time.
    bool isFirst(FormKey key, RunArea area, const ulong[] accounts);
    /// Exactly one is the fastest. Before: who was it until now, or 0.
    bool becomesHolder(FormKey key, RunArea area, ulong account, uint ms, out ulong before);
    /// Whether they are the fastest, which nobody changes until the transaction is over.
    bool isHolder(FormKey key, ulong account);
    /// False if they do not have so many.
    bool pay(ulong account, FormKey key, uint marks);

    Census census();
}

private FormStanding standingIn(const DeedBook book, FormKey key) pure nothrow @safe
{
    foreach (ref one; book.forms)
        if (one.key == key)
            return one;
    return FormStanding(key);
}

private const(ItemChange) giftOf(const DeedRequest asked, uint item)
{
    foreach (ref one; asked.gifts)
        if (one.cause == item)
            return one;
    throw new StoreException(Trouble.refused, text("nobody has said what piece ", item, " is"));
}

private const(Taking) takingOf(const DeedRequest asked, uint item)
{
    foreach (ref one; asked.takes)
        if (one.type.value == item)
            return one;
    throw new StoreException(Trouble.refused, text("nobody has said how piece ", item, " is lost"));
}

/// Everything that a request changes. Nobody: an account without a character. Then nothing was written.
/// Items: where the pieces lie, within the same transaction. Whoever asks finishes it. This is the one place where a fight in a form is paid: whatever else it is to give joins settleFight, but for experience, which every mode gives and which has its own steps in levels.d.
DeedAnswer settle(DeedShelf shelf, ItemsWithin items, ulong account, ulong request, const DeedRequest asked, out ulong nobody)
{
    DeedAnswer answer;
    ulong[] whom;
    foreach (ref part; asked.fight.parts)
        whom ~= part.account;
    if (asked.kind == DeedRequest.Kind.wear || asked.kind == DeedRequest.Kind.buy || asked.kind == DeedRequest.Kind.owed)
        whom = [account];
    foreach (one; whom.dup.sort)            // always in this order, so that two fights at once do not wait for each other
        if (!shelf.isThere(one))
        {
            nobody = one;
            return answer;
        }
    foreach (ref row; asked.fight.rewards)      // before anything is written
        if (row.gives == Gives.item)
        {
            giftOf(asked, row.what);
            if (row.when == RewardWhen.fastest)
                takingOf(asked, row.what);
        }
    foreach (ref row; asked.owed)
        if (row.gives == Gives.item)
            giftOf(asked, row.what);
    final switch (asked.kind)
    {
    case DeedRequest.Kind.fight:
        answer.fought = settleFight(shelf, items, asked, whom);
        break;
    case DeedRequest.Kind.wear:
        shelf.keepWorn(account, asked.worn);
        break;
    case DeedRequest.Kind.buy:
        answer.bought = buy(shelf, items, account, request, asked);
        break;
    case DeedRequest.Kind.census:
        answer.census = shelf.census;
        break;
    case DeedRequest.Kind.owed:
        giveOwed(shelf, items, account, request, asked);
        break;
    }
    foreach (one; whom)
        answer.books ~= BookOf(one, shelf.book(one));
    if (asked.kind != DeedRequest.Kind.wear)
        answer.records = shelf.records;
    return answer;
}

/// Whom: who was there. Whoever loses a piece by it is added.
private const(Fought)[] settleFight(DeedShelf shelf, ItemsWithin items, const DeedRequest asked, ref ulong[] whom)
{
    const fight = &asked.fight;
    const how = fight.how;
    auto all = new Fought[fight.parts.length];
    auto isKnown = new bool[all.length];
    auto before = new FormStanding[all.length];
    foreach (i, ref part; fight.parts)
    {
        isKnown[i] = shelf.receipt(fight.area, part.account, all[i]);
        if (isKnown[i])
        {
            all[i].items = shelf.itemsFrom(part.account, fight.area);
            all[i].vows = shelf.vowsFrom(part.account, fight.area);
            if (all[i].loser && !whom.canFind(all[i].loser))
                whom ~= all[i].loser;
            // Nothing is done again, but the first answer may be lost: then the owners hear what they have
            if (all[i].items.length)
                items.tell(part.account);
            if (all[i].loser)
                items.tell(all[i].loser);
        }
        before[i] = standingIn(shelf.book(part.account), how.key);
    }
    if (!isKnown.canFind(false))
        return all;
    ulong[] fresh;
    foreach (i, ref part; fight.parts)
        if (!isKnown[i])
            fresh ~= part.account;
    const isFirst = how.isWon && shelf.isFirst(how.key, fight.area, fresh);
    const friends = cast(ubyte)(how.players - 1);       // who went there together, also those who went home before
    foreach (i, ref part; fight.parts)
    {
        if (isKnown[i])
            continue;
        Fought one = {gain: gainOf(how, part.phases, part.vows.length > 0, before[i], before[0 .. i] ~ before[i + 1 .. $]), isFirst: isFirst};
        shelf.keep(part.account, after(before[i], how, one.gain, friends), fight.area);
        if (how.isWon)
            one.isDone = shelf.keepDone(part.account, how.key.mission, fight.area, one.times);
        void reward(RewardWhen when)
        {
            foreach (ref row; rewardsFor(fight.rewards, how.key, when))
            {
                if (row.gives == Gives.title)       // of the first time, also if the row came later
                    shelf.keepTitle(part.account, row.what, how.key, before[i].isWon ? before[i].friends : friends);
                if (row.gives == Gives.item && shelf.keepItem(part.account, row.what, fight.area, 0))
                    items.change(part.account, giftOf(asked, row.what));
            }
        }
        if (how.isWon)                              // whoever has it already gets nothing
            reward(RewardWhen.won);
        if (how.isWon)
            foreach (ref row; rewardsFor(fight.rewards, how.key, RewardWhen.vow))
                foreach (vow; part.vows)
                    shelf.keepVow(part.account, row.what, VowKnown(vow, friends), fight.area);
        ulong loser;
        if (one.gain.isBetter && shelf.becomesHolder(how.key, fight.area, part.account, how.tookMs, loser))
        {
            one.isBest = true;
            if (loser && loser != part.account)
            {
                one.loser = loser;
                foreach (ref row; rewardsFor(fight.rewards, how.key, RewardWhen.fastest))
                    if (row.gives == Gives.item)
                    {
                        shelf.dropItem(loser, row.what);
                        items.take(loser, takingOf(asked, row.what));
                    }
                whom ~= loser;
            }
            reward(RewardWhen.fastest);
        }
        shelf.keepReceipt(fight.area, part.account, how, one);
        one.items = shelf.itemsFrom(part.account, fight.area);
        one.vows = shelf.vowsFrom(part.account, fight.area);
        all[i] = one;
    }
    return all;
}

/// A vow that is kept with one title of a form goes with every other title of it.
private void giveOwed(DeedShelf shelf, ItemsWithin items, ulong account, ulong request, const DeedRequest asked)
{
    const book = shelf.book(account);
    void piece(uint what)
    {
        if (shelf.isBoughtBy(account, what, request))
            items.tell(account);       // asked twice
        else if (shelf.keepItem(account, what, RunArea.init, request))
            items.change(account, giftOf(asked, what));
    }
    foreach (ref form; book.forms)
    {
        if (!form.isWon)
            continue;
        foreach (ref row; rewardsFor(asked.owed, form.key, RewardWhen.won))
        {
            if (row.gives == Gives.title)
                shelf.keepTitle(account, row.what, form.key, form.friends);
            if (row.gives == Gives.item)
                piece(row.what);
        }
        foreach (ref row; rewardsFor(asked.owed, form.key, RewardWhen.vow))
            foreach (ref title; book.titles)
                if (title.key == form.key)
                    foreach (ref vow; title.vows)
                        shelf.keepVow(account, row.what, vow, RunArea.init);
        foreach (ref row; rewardsFor(asked.owed, form.key, RewardWhen.fastest))
            if (row.gives == Gives.item && shelf.isHolder(form.key, account))
                piece(row.what);
    }
}

private Bought buy(DeedShelf shelf, ItemsWithin items, ulong account, ulong request, const DeedRequest asked)
{
    const ware = asked.ware;
    const gift = giftOf(asked, ware.item);
    if (shelf.isBoughtBy(account, ware.item, request))
    {
        items.tell(account);   // asked twice
        return Bought.done;
    }
    if (shelf.book(account).items.canFind(ware.item))
        return Bought.alreadyTheirs;
    if (!shelf.pay(account, FormKey(ware.mission, ware.form), ware.price))
        return Bought.tooFewMarks;
    shelf.keepItem(account, ware.item, RunArea.init, request);
    items.change(account, gift);
    return Bought.done;
}
