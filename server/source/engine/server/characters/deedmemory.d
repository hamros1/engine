/// Deeds that are gone when the server stops, as Memory is.
module engine.server.characters.deedmemory;

import engine.game.deeds : FormFight, FormKey, FormStanding;
import engine.game.talks : MissionId;
import engine.server.characters.deeds;
import engine.server.characters.records : Character, RunArea;
import std.algorithm : canFind, countUntil, filter, map, sort, uniq;
import std.array : array;
import std.uni : toLower;

/// Pieces that were given and not taken again. What a test looks at, as long as nobody else keeps them.
final class PlainItems : DeedItems
{
    const(uint)[][ulong] owned;             /// by account

    void give(ulong account, uint item)
    in (!owned.get(account, null).canFind(item))
    {
        owned[account] ~= item;
    }

    void take(ulong account, uint item)
    in (owned.get(account, null).canFind(item))
    {
        owned[account] = owned[account].filter!(one => one != item).array;
    }
}

package final class DeedMemory : DeedShelf
{
    private static struct Receipt
    {
        RunArea area;
        ulong account;
    }

    private static struct Piece
    {
        uint item;
        RunArea area;
        ulong request;                      /// of the start in area, if it was bought
    }

    private static struct Sworn
    {
        uint title, vow;
        RunArea area;
    }

    private static struct Holder
    {
        ulong account;
        uint ms;
    }

    private Character[ulong]* characters;
    private const(uint)* run;
    private DeedBook[ulong] books;
    private Piece[][ulong] pieces;
    private Sworn[][ulong] sworn;
    private Fought[Receipt] receipts;
    private const(ulong)[][FormKey] first;
    private Holder[FormKey] holders;

    /// Both are those of Memory, and go on changing there.
    this(ref Character[ulong] characters, const ref uint run) @trusted
    {
        this.characters = &characters;
        this.run = &run;
    }

    bool isThere(ulong account)
    {
        return (account in *characters) !is null;
    }

    DeedBook book(ulong account)
    {
        auto book = books.get(account, DeedBook.init);
        book.items = pieces.get(account, null).map!(one => one.item).array.sort.release;
        return book;
    }

    const(FormRecord)[] records()
    {
        FormKey[] keys = first.keys;
        foreach (key; holders.byKey)
            if (!keys.canFind(key))
                keys ~= key;
        FormRecord[] all;
        foreach (key; keys.sort!((a, b) => isBefore(a, b)))
        {
            const holder = holders.get(key, Holder.init);
            auto names = first.get(key, null).map!(account => (*characters)[account].name).array;
            names.sort!((a, b) => a.toLower < b.toLower);
            all ~= FormRecord(key, names, holder.account, holder.account ? (*characters)[holder.account].name : null, holder.ms);
        }
        return all;
    }

    bool receipt(RunArea area, ulong account, out Fought before)
    {
        const found = Receipt(area, account) in receipts;
        if (found)
            before = *found;
        return found !is null;
    }

    void keepReceipt(RunArea area, ulong account, const FormFight how, const Fought fought)
    {
        receipts[Receipt(area, account)] = Fought(fought.gain, fought.isBest, fought.isFirst, fought.isDone, null, null, fought.loser);
    }

    void keep(ulong account, const FormStanding standing, RunArea area)
    {
        auto book = &books.require(account);
        FormStanding[] forms = book.forms.filter!((ref const one) => one.key != standing.key).array.dup;
        forms ~= standing;
        forms.sort!((a, b) => isBefore(a.key, b.key));
        book.forms = forms;
    }

    void keepTitle(ulong account, uint title, FormKey key, ubyte friends)
    {
        auto book = &books.require(account);
        if (book.titles.canFind!((ref const one) => one.title == title))
            return;
        auto titles = book.titles.dup;
        titles ~= TitleKnown(title, key, friends);
        titles.sort!((a, b) => a.title < b.title);
        book.titles = titles;
    }

    void keepVow(ulong account, uint title, const VowKnown vow, RunArea area)
    {
        if (sworn.get(account, null).canFind!(one => one.title == title && one.vow == vow.vow))
            return;
        sworn.require(account) ~= Sworn(title, vow.vow, area);
        auto titles = books[account].titles.dup;
        foreach (ref one; titles)
            if (one.title == title)
                one.vows ~= vow;
        books[account].titles = titles;
    }

    const(uint)[] vowsFrom(ulong account, RunArea area)
    {
        return sworn.get(account, null).filter!(one => one.area == area).map!(one => one.vow).array.sort.uniq.array;
    }

    void keepWorn(ulong account, const Worn worn)
    {
        books.require(account).worn = worn;
    }

    bool keepItem(ulong account, uint item, RunArea area, ulong request)
    {
        auto own = &pieces.require(account);
        if ((*own).canFind!(one => one.item == item))
            return false;
        *own ~= Piece(item, area.run ? area : RunArea(*run, 0), request);
        return true;
    }

    void dropItem(ulong account, uint item)
    {
        pieces[account] = pieces.get(account, null).filter!(one => one.item != item).array;
    }

    const(uint)[] itemsFrom(ulong account, RunArea area)
    {
        return pieces.get(account, null).filter!(one => one.area == area).map!(one => one.item).array.sort.release;
    }

    bool isBoughtBy(ulong account, uint item, ulong request)
    {
        return pieces.get(account, null).canFind(Piece(item, RunArea(*run, 0), request));
    }

    bool keepDone(ulong account, MissionId mission, RunArea area)
    {
        auto character = account in *characters;
        if (character.done.canFind(mission))
            return false;
        character.done ~= mission;
        return true;
    }

    bool isFirst(FormKey key, RunArea area, const ulong[] accounts)
    {
        if (key in first)
            return false;
        first[key] = accounts.dup;
        return true;
    }

    bool becomesHolder(FormKey key, RunArea area, ulong account, uint ms, out ulong before)
    {
        const old = holders.get(key, Holder.init);
        if (old.account && ms >= old.ms)
            return false;
        before = old.account;
        holders[key] = Holder(account, ms);
        return true;
    }

    bool pay(ulong account, FormKey key, uint marks)
    {
        foreach (ref one; book(account).forms)
            if (one.key == key && one.marks >= marks)
            {
                FormStanding less = one;
                less.marks -= marks;
                keep(account, less, RunArea.init);
                return true;
            }
        return false;
    }

    Census census()
    {
        Census all = {people: characters.length};
        ulong[uint] titles, golden, items;
        FormCount[] forms;
        foreach (ref book; books)
        {
            foreach (ref one; book.forms)
                if (one.isWon)
                {
                    auto at = forms.countUntil!(form => form.key == one.key);
                    if (at < 0)
                    {
                        at = forms.length;
                        forms ~= FormCount(one.key);
                    }
                    forms[at].won++;
                    forms[at].withVow += one.withVow;
                }
            foreach (ref one; book.titles)
            {
                titles.require(one.title)++;
                if (one.vows.length)
                    golden.require(one.title)++;
            }
        }
        foreach (own; pieces)
            foreach (ref one; own)
                items.require(one.item)++;
        forms.sort!((a, b) => isBefore(a.key, b.key));
        all.forms = forms;
        all.titles = counted(titles);
        all.golden = counted(golden);
        all.items = counted(items);
        return all;
    }

    private static ThingCount[] counted(const ulong[uint] many)
    {
        return many.keys.sort.map!(what => ThingCount(what, many[what])).array;
    }
}

private bool isBefore(const FormKey a, const FormKey b) @safe
{
    return a.mission != b.mission ? a.mission.value < b.mission.value : a.form < b.form;
}
