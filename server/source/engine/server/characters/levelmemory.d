/// Levels that are gone when the server stops, as Memory is.
module engine.server.characters.levelmemory;

import engine.game.defs : ClassId;
import engine.server.characters.levels;
import engine.server.characters.records : Character, RunArea;
import engine.server.levelrows : ExperienceSourceId;
import std.algorithm : canFind, count, filter, map, sort;
import std.array : array;

package final class LevelMemory : LevelShelf
{
    private static struct Receipt
    {
        RunArea area;
        ExperienceSourceId source;
        Taker taker;
        Earned earned;
        uint at;
    }

    private Character[ulong]* characters;
    private Receipt[] receipts;                 /// in the order in which they were written
    private uint[ClassId][ulong] paid;          /// when
    uint hour;                                  /// moves only when a test moves it: no memory lasts long enough for a rest

    /// Those of Memory, which go on changing there.
    this(ref Character[ulong] characters) @trusted
    {
        this.characters = &characters;
    }

    bool isThere(ulong account)
    {
        return (account in *characters) !is null;
    }

    const(ClassLevel)[] levels(ulong account)
    {
        const own = account in *characters;
        return own ? own.levels.map!(one => ClassLevel(one.class_, one.experience, one.rest, hour - paid[account][one.class_])).array : null;
    }

    bool receipt(RunArea area, ulong account, out Earned before)
    {
        foreach (ref one; receipts)
            if (one.area == area && one.taker.account == account)
            {
                before = one.earned;
                return true;
            }
        return false;
    }

    void keepReceipt(RunArea area, ExperienceSourceId source, const Taker taker, const Earned earned)
    {
        receipts ~= Receipt(area, source, taker, earned, hour);
    }

    void keep(ulong account, ClassId class_, uint experience, uint rest)
    {
        auto own = account in *characters;
        ClassLevel[] levels = own.levels.filter!(one => one.class_ != class_).map!(one => ClassLevel(one.tupleof)).array ~ ClassLevel(class_, experience, rest);
        levels.sort!((a, b) => a.class_.value < b.class_.value);
        own.levels = levels;
        paid.require(account)[class_] = hour;
    }

    const(Met)[] met(ulong account, const ulong[] others, ExperienceSourceId source, uint hours)
    {
        Met[] all;
        foreach (other; others)
        {
            Met one = {account: other};
            foreach (ref mine; receipts)
                if (mine.taker.account == account)
                    foreach (ref theirs; receipts)
                        if (theirs.taker.account == other && theirs.area == mine.area && theirs.taker.side != mine.taker.side)
                        {
                            one.times += mine.source == source && hour - mine.at < hours;
                            if (theirs.taker.isWon != mine.taker.isWon)
                                one.beatMe = theirs.taker.isWon;
                        }
            all ~= one;
        }
        return all;
    }

    uint wins(ulong account, ClassId class_, const ExperienceSourceId[] sources, uint hours)
    {
        return cast(uint) receipts.count!(one => one.taker.account == account && one.taker.class_ == class_ && one.taker.isWon && one.earned.base && hour - one.at < hours && sources.canFind(one.source));
    }
}
