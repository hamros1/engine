/// What somebody owns, and one change of it. Nothing here knows what an item is good for: that is in the rows, and who may do what in items.bags.
module engine.server.characters.goods;

import engine.game.defs : ClassId;
import engine.game.forging : Design;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.protocol.items : Box, Spot;

/// How somebody came by an item: a row of texts that is chosen by whoever gives it, and what it says about them in numbers. Never free words.
struct Story
{
    uint text;
    uint[3] numbers;
}

/// What a forged piece is besides its kind. Without a shape it was not forged.
struct Forged
{
    Design design;
    ulong maker;                    /// an account
    string makerName;               /// for whoever reads it
    bool isWorn;                    /// it has been worn, so it has its colours. Until then it is black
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
    Forged made;                    /// changes only when it is forged anew
}

/// Why something changed. Only lost and melted make less of a kind, and moved keeps it as it is; all others are sources.
enum Reason : ubyte
{
    moved = 1,
    first = 2,                      /// what everybody gets once. The cause is the row
    deed = 3,                       /// won or bought. Whoever counts the deeds knows that it comes once, for it can come again after it was lost. The cause is the kind
    lost = 4,                       /// it goes to somebody else, or is no longer theirs. The cause is the kind
    forged = 5,                     /// made by somebody, or made anew. As often as they like. The cause is the kind
    melted = 6,                     /// a forged piece is gone, by a wish of whoever had it. Likewise
}

/// Whether the same cause gives only once, for ever. The others only once in each request. The index item_gifts in the schema says the same.
bool isOnce(Reason reason) pure nothrow @nogc @safe
{
    return reason != Reason.moved && reason != Reason.deed && reason != Reason.lost && reason != Reason.forged && reason != Reason.melted;
}

/// Whether a piece may be this after it was that. It is worn for the first time, or whoever has it forged it anew.
private bool mayBecome(const Forged before, const Forged after, Reason reason) @safe
{
    if (reason == Reason.forged)
        return before.design.shape && after.design.shape == before.design.shape && after.maker == before.maker;
    return before.design == after.design && before.maker == after.maker && before.makerName == after.makerName && (!before.isWorn || after.isWorn);
}

/// One item before and after. Before has to be true to the letter, or nothing of the whole change is done.
struct ItemLine
{
    Item before, after;
}

struct ItemChange
{
    Reason reason;
    ulong cause;                    /// 0: moved, and nothing else has none
    const(ItemLine)[] lines;
    const(LookId)[] looks;          /// theirs for good from now on
    LookId forgets;                 /// theirs no more. What the lines take away then leaves their sets too, and no piece of a set shows it
}

/// What somebody loses: all that they have of a kind, wherever it lies. items.bags.taking knows the look.
struct Taking
{
    ItemId type;
    LookId look;                    /// goes with it, or none
}

/// One step of a change that is about several people.
struct ItemDeal
{
    ulong account;
    Taking takes;                   /// without a kind the change is done
    ItemChange change;
}

/// Changes within the transaction of somebody else's request, of whoever has a character. Whatever is refused throws a StoreException, and then nothing of the
/// whole request may count. Already is another answer: the same step of the same request, or the same cause, has been counted before.
interface ItemsWithin
{
    /// Two steps of one request with the same account, reason and cause are the same step. If they are not alike it is refused.
    Result change(ulong account, const ItemChange change);
    /// Already also if they have none of it.
    Result take(ulong account, const Taking what);
    /// Nothing is done, but they hear what they have: for a request that was carried out before.
    void tell(ulong account);
    /// The last thing in the transaction: what everybody has now with whom something was done. It belongs into Answer.goods, and then the owners see it.
    const(GoodsOf)[] finish();
}

struct GoodsOf
{
    ulong account;
    Goods goods;
}

/// Of a change. Already: every receipt was there, and nothing was written. It counts as success.
enum Result { done, already }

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
    const(uint)[] inMatches, onMissions;    /// a whole choice of talents for each, by number, or none. Whoever knows them checks them when it is worn
}

struct Goods
{
    const(Item)[] items;            /// by number
    const(LookId)[] looks;          /// by number
    const(EquipmentSet)[] sets;     /// by number
    const(Given)[] given;           /// what can never come again, by reason and cause
}

struct Given
{
    Reason reason;
    ulong cause;
}

/// What the lines did to how many, in an order of its own: the same step has the same.
uint[3][] stepsOf(const ItemChange change) pure nothrow @safe
{
    import std.algorithm : sort;

    uint[3][] all;
    foreach (ref line; change.lines)
        all ~= [line.before.count ? line.before.type.value : line.after.type.value, line.before.count, line.after.count];
    all.sort!((a, b) => a[0] != b[0] ? a[0] < b[0] : a[1] != b[1] ? a[1] < b[1] : a[2] < b[2]);
    return all;
}

/// It taken away from them. A piece that only shows the look has its own again.
ItemChange loss(const Goods goods, const Taking what) pure nothrow @safe
{
    ItemChange change = {reason: Reason.lost, cause: what.type.value, forgets: what.look};
    foreach (ref one; goods.items)
        if (one.type == what.type)
            change.lines ~= ItemLine(one);
        else if (what.look && one.look == what.look)
        {
            Item plain = one;
            plain.look = LookId.init;
            change.lines ~= ItemLine(one, plain);
        }
    return change;
}

bool changesNothing(const ItemChange change, const Goods goods) pure nothrow @safe
{
    import std.algorithm : canFind;

    return !change.lines.length && !(change.forgets && goods.looks.canFind(change.forgets));
}

/// What is wrong with a change whatever anybody owns, or null.
string problemOf(const ItemChange change) @safe
{
    import std.algorithm : canFind;

    long[ItemId] sums;
    ulong[] seen;
    if (change.forgets && change.reason != Reason.lost)
        return "a look is forgotten only with what is lost";
    if ((change.reason == Reason.moved) != !change.cause)
        return "only what is moved has no cause";
    foreach (ref line; change.lines)
    {
        const ref before = line.before, after = line.after;
        if (!before.count && !after.count)
            return "a line is about nothing";
        if (before.count && (!before.id || seen.canFind(before.id)))
            return "each item has one line";
        if (before.count && after.count && (before.id != after.id || before.type != after.type || before.story != after.story))
            return "an item became another one";
        if (before.count && after.count && before.made != after.made && !mayBecome(before.made, after.made, change.reason))
            return "a forged piece became another one";
        if (!before.count && (change.reason == Reason.forged ? !after.made.design.shape || !after.made.maker : after.made != Forged.init))
            return "a new piece is forged, or it is not";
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
        if (sum < 0 && change.reason != Reason.lost && change.reason != Reason.melted || sum > 0 && (change.reason == Reason.moved || change.reason == Reason.lost || change.reason == Reason.melted))
            return "something came from nothing, or is gone";
    return null;
}
