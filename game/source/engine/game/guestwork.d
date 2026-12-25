/// What guests have done in a world and its owner has not touched since. Kept by piece, not by step: however much a guest does, nothing of it pushes out what they did
/// before, and how things were stays known until the owner undoes it or changes the piece themselves.
module engine.game.guestwork;

import engine.core.placing : Piece;
import std.algorithm : canFind, countUntil, map, sort;
import std.array : array;

/// One guest had this piece in hand, and before that it was so. Level 0 is the first one after the owner.
struct GuestTouch
{
    uint number;
    ubyte level;
    ulong guest;
    bool was;                               /// there at all
    Piece before;
}

struct GuestWork
{
    private static struct Hand
    {
        ulong guest;
        bool was;
        Piece before;
    }

    private static struct Trail
    {
        Hand[] hands;                       /// the last one last, and each guest once
        bool isThere;                       /// now
    }

    private Trail[uint] trails;             /// by piece. The order never matters: whatever is given out is sorted
    private size_t gone;                    /// trails of pieces that are not there any more

@safe:

    this(const GuestTouch[] saved, scope bool delegate(uint) @safe isThere)
    {
        auto touches = saved.dup;
        touches.sort!((a, b) => a.number != b.number ? a.number < b.number : a.level < b.level);
        foreach (ref one; touches)
            trails.require(one.number).hands ~= Hand(one.guest, one.was, one.before);
        foreach (number, ref trail; trails)
        {
            trail.isThere = isThere(number);
            gone += !trail.isThere;
        }
    }

    /// A guest has changed this piece from one state to the other. What lies between two touches of the same guest is theirs too.
    void note(ulong guest, uint number, bool was, const Piece before, bool is_, const Piece after)
    {
        auto trail = number in trails;
        if (!trail)
        {
            trails[number] = Trail(null, was);
            trail = number in trails;
            gone += !was;
        }
        const at = trail.hands.countUntil!(one => one.guest == guest);
        if (at >= 0)
            trail.hands = trail.hands[0 .. at + 1];
        else
            trail.hands ~= Hand(guest, was, before);
        const last = trail.hands[$ - 1];
        if (last.was == is_ && (!is_ || last.before == after))
            trail.hands = trail.hands[0 .. $ - 1];          // as if they had never touched it
        gone += int(!is_) - int(!trail.isThere);
        trail.isThere = is_;
        if (!trail.hands.length)
            forget(number);
    }

    /// The owner has changed it: it is as they want it.
    void forget(uint number)
    {
        if (auto trail = number in trails)
        {
            gone -= !trail.isThere;
            trails.remove(number);
        }
    }

    /// What can be undone of this guest: how each piece was before them. Pieces that somebody else has changed since are not among them. First come those that go away
    /// again, then those that the owner had built, and then what other guests had built, the newest first.
    GuestTouch[] of(ulong guest) const
    {
        static struct Found { int rank; GuestTouch touch; }
        Found[] all;
        foreach (number, ref trail; trails)
        {
            const last = trail.hands[$ - 1];
            if (last.guest == guest)
                all ~= Found(!last.was ? 0 : trail.hands[0].was ? 1 : 2, GuestTouch(number, cast(ubyte)(trail.hands.length - 1), guest, last.was, last.before));
        }
        all.sort!((a, b) => a.rank != b.rank ? a.rank < b.rank : a.touch.number > b.touch.number);
        return all.map!(one => one.touch).array;
    }

    /// Everybody of whom something can be undone.
    ulong[] guests() const
    {
        ulong[] all;
        foreach (ref trail; trails)
            if (!all.canFind(trail.hands[$ - 1].guest))
                all ~= trail.hands[$ - 1].guest;
        all.sort;
        return all;
    }

    /// To be saved: all that is known of these pieces.
    GuestTouch[] ofPieces(const uint[] numbers) const
    {
        GuestTouch[] all;
        foreach (number; numbers)
            if (const trail = number in trails)
                foreach (level, ref hand; trail.hands)
                    all ~= GuestTouch(number, cast(ubyte) level, hand.guest, hand.was, hand.before);
        return all;
    }

    /// Of pieces that are gone only so many are remembered. The oldest go first, and those that the owner had built last of all. Gives which were forgotten.
    uint[] trim(size_t most)
    {
        if (gone <= most)
            return null;
        static struct Old { uint number; bool isOwners; }
        Old[] old;
        foreach (number, ref trail; trails)
            if (!trail.isThere)
                old ~= Old(number, trail.hands[0].was);
        old.sort!((a, b) => a.isOwners != b.isOwners ? b.isOwners : a.number < b.number);
        uint[] forgotten;
        foreach (ref one; old[0 .. $ - most * 9 / 10])      // more than needed, so that it is not done with each step
        {
            forgotten ~= one.number;
            forget(one.number);
        }
        return forgotten;
    }
}
