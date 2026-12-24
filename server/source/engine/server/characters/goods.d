/// What somebody owns, and one change of it. Nothing here knows what an item is good for: that is in the rows, and who may do what in items.bags.
module engine.server.characters.goods;

import engine.game.defs : ClassId;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.protocol.items : Box, Spot;

/// How somebody came by an item: a row of texts that is chosen by whoever gives it, and what it says about them in numbers. Never free words.
struct Story
{
    uint text;
    uint[3] numbers;
}

/// One pile, or one piece. It has the same number for ever.
struct Item
{
    ulong id;                       /// 0: not saved yet
    ItemId type;
    ushort count;                   /// 0: it is not there
    Spot spot;                      /// waiting has no places: slot 0
    LookId look;                    /// shown instead of its own
    Story story;                    /// for good
}

/// Why something changed. Only a source may make more of a kind.
enum Reason : ubyte
{
    moved = 1,
    first = 2,                      /// what everybody gets once. The cause is the row
}

/// One item before and after. Before has to be true to the letter, or nothing of the whole change is done.
struct ItemLine
{
    Item before, after;
}

struct ItemChange
{
    Reason reason;
    ulong cause;                    /// the same deed gives once. 0: it is no gift
    const(ItemLine)[] lines;
    const(LookId)[] looks;          /// theirs for good from now on
}

/// What was worn together. Name: empty when there is no such set any more.
struct EquipmentSet
{
    static struct Piece
    {
        ubyte place;
        ulong id;
        LookId look;
    }

    ubyte number;                   /// from 1
    string name;
    ItemId icon;
    const(Piece)[] pieces;          /// by place
    ClassId class_;
    const(uint)[] inMatches, onMissions;    /// what is in each socket. Whoever knows spirits checks them
}

struct Goods
{
    const(Item)[] items;            /// by number
    const(LookId)[] looks;          /// by number
    const(EquipmentSet)[] sets;     /// by number
    const(ulong)[] firsts;           /// the causes of Reason.first
}

/// What is wrong with a change whatever anybody owns, or null.
string problemOf(const ItemChange change) @safe
{
    import std.algorithm : canFind;

    long[ItemId] sums;
    ulong[] seen;
    if ((change.reason == Reason.moved) != !change.cause)
        return "a gift has a cause, and nothing else has";
    foreach (ref line; change.lines)
    {
        const ref before = line.before, after = line.after;
        if (!before.count && !after.count)
            return "a line is about nothing";
        if (before.count && (!before.id || seen.canFind(before.id)))
            return "each item has one line";
        if (before.count && after.count && (before.id != after.id || before.type != after.type || before.story != after.story))
            return "an item became another one";
        if (!before.count && after.id)
            return "a new item has no number yet";
        seen ~= before.count ? before.id : 0;
        if (before.count)
            sums[before.type] = sums.get(before.type, 0) - before.count;
        if (after.count)
            sums[after.type] = sums.get(after.type, 0) + after.count;
        foreach (spot; [before.count ? before.spot : after.spot, after.count ? after.spot : before.spot])
            if (spot.box == Box.none || spot.box == Box.waiting && spot.slot)
                return "it is nowhere";
    }
    foreach (sum; sums)
        if (sum < 0 || sum > 0 && change.reason == Reason.moved)
            return "something came from nothing, or is gone";
    return null;
}
