/// The rules of building: what may stand where, groups that go through whole or not at all, and undoing when several build at once. Knows no clock and no names:
/// whoever builds is a number, and who may do so is asked of GuestRights.
module engine.game.building;

import engine.core.placing : NumberedPiece, Piece, positionOf;
import engine.game.builtmap : BuildChange;
import engine.game.worldrows : WorldRulesDef, WorldTables;
import std.algorithm : max, min, sort;

enum BuildFault { none, tooManyPieces, unknownThing, outside, badSize, unknownPiece, nothing, changedSince }

/// Everything that stands in one world, and who has done what to it since it was opened.
final class Building
{
    private static struct Touch
    {
        uint number;
        bool was, is_;                      /// there before and after
        Piece before, after;
    }

    /// One step, however many pieces it touched.
    private alias Step = Touch[];

    private static struct Builder
    {
        Step[] done, undone;                /// the last one last
    }

    private const WorldTables rows;
    private NumberedPiece[] pieces_;        /// by number
    private uint last;                      /// number given
    private Builder[ulong] builders;        /// only looked up
    private uint[] unsaved;                 /// numbers

@safe:

    /// As it was saved.
    this(const WorldTables rows, const NumberedPiece[] pieces, uint last)
    {
        this.rows = rows;
        this.last = last;
        pieces_ = pieces.dup;
        pieces_.sort!((a, b) => a.number < b.number);
        if (pieces_.length)
            this.last = max(last, pieces_[$ - 1].number);
    }

    const(NumberedPiece)[] pieces() const
    {
        return pieces_;
    }

    /// The last number that was given.
    uint lastNumber() const
    {
        return last;
    }

    // ---- one step

    /// They get the next numbers, in their order.
    BuildFault place(ulong who, const Piece[] group, out BuildChange change)
    {
        if (!group.length)
            return BuildFault.nothing;
        if (pieces_.length + group.length > rule.pieces || last > uint.max - group.length)
            return BuildFault.tooManyPieces;
        Step step;
        foreach (i, ref piece; group)
        {
            if (const fault = faultOf(piece))
                return fault;
            step ~= Touch(cast(uint)(last + 1 + i), false, true, Piece.init, piece);
        }
        last += group.length;
        change = make(who, step);
        return BuildFault.none;
    }

    /// Those that are already so stay out of it.
    BuildFault change(ulong who, const NumberedPiece[] group, out BuildChange change)
    {
        Step step;
        foreach (ref one; group)
        {
            const at = find(one.number);
            if (at == size_t.max || isTwice(group, one.number))
                return BuildFault.unknownPiece;
            const now = pieces_[at].piece;
            if (now.thing != one.piece.thing)
                return BuildFault.unknownThing;
            if (const fault = faultOf(one.piece))
                return fault;
            if (now != one.piece)
                step ~= Touch(one.number, true, true, now, one.piece);
        }
        if (!step.length)
            return BuildFault.nothing;
        change = make(who, step);
        return BuildFault.none;
    }

    BuildFault remove(ulong who, const uint[] group, out BuildChange change)
    {
        Step step;
        foreach (number; group)
        {
            const at = find(number);
            if (at == size_t.max || isTwice(group, number))
                return BuildFault.unknownPiece;
            step ~= Touch(number, true, false, pieces_[at].piece);
        }
        if (!step.length)
            return BuildFault.nothing;
        change = make(who, step);
        return BuildFault.none;
    }

    // ---- back and forth

    /// The last step of this one. If somebody has changed any of its pieces since, nothing of it is undone and it is forgotten, so that the one before it can be.
    BuildFault undo(ulong who, out BuildChange change)
    {
        auto builder = who in builders;
        if (!builder || !builder.done.length)
            return BuildFault.nothing;
        const step = turned(builder.done[$ - 1]);
        if (const fault = whyNot(step))
        {
            if (fault == BuildFault.changedSince)
                builder.done = builder.done[0 .. $ - 1];
            return fault;
        }
        builder.undone ~= builder.done[$ - 1];
        builder.done = builder.done[0 .. $ - 1];
        change = apply(step);
        return BuildFault.none;
    }

    /// Likewise with what they have undone last. Any new step of theirs forgets all of that.
    BuildFault redo(ulong who, out BuildChange change)
    {
        auto builder = who in builders;
        if (!builder || !builder.undone.length)
            return BuildFault.nothing;
        const step = builder.undone[$ - 1];
        if (const fault = whyNot(step))
        {
            if (fault == BuildFault.changedSince)
                builder.undone = builder.undone[0 .. $ - 1];
            return fault;
        }
        builder.done ~= builder.undone[$ - 1];
        builder.undone = builder.undone[0 .. $ - 1];
        change = apply(step);
        return BuildFault.none;
    }

    /// The last step of somebody else, by the owner. It becomes a step of the owner, who can undo it again, and the other one can not do it again.
    BuildFault undoOf(ulong owner, ulong whose, out BuildChange change)
    in (owner != whose)
    {
        auto builder = whose in builders;
        if (!builder || !builder.done.length)
            return BuildFault.nothing;
        auto step = turned(builder.done[$ - 1]);
        const fault = whyNot(step);
        if (fault && fault != BuildFault.changedSince)
            return fault;
        builder.done = builder.done[0 .. $ - 1];
        if (fault)
            return fault;
        change = make(owner, step);
        return BuildFault.none;
    }

    // ---- for others

    /// The pieces of these numbers as one keeps them: around 0, and the lowest at height 0. Empty if one of them is not there.
    Piece[] together(const uint[] numbers) const
    {
        Piece[] group;
        int[3] low = int.max, high = int.min;
        foreach (number; numbers)
        {
            const at = find(number);
            if (at == size_t.max || isTwice(numbers, number))
                return null;
            group ~= pieces_[at].piece;
            foreach (i, v; group[$ - 1].placing.at)
            {
                low[i] = min(low[i], v);
                high[i] = max(high[i], v);
            }
        }
        foreach (ref piece; group)
        {
            piece.placing.at[0] -= low[0] + (high[0] - low[0]) / 2;
            piece.placing.at[1] -= low[1] + (high[1] - low[1]) / 2;
            piece.placing.at[2] -= low[2];
        }
        return group;
    }

    bool hasUnsaved() const
    {
        return unsaved.length > 0;
    }

    /// What is different since the last time that this was asked: always the outcome of whole steps.
    BuildChange takeUnsaved()
    {
        BuildChange all;
        unsaved.sort;
        foreach (i, number; unsaved)
        {
            if (i && unsaved[i - 1] == number)
                continue;
            const at = find(number);
            if (at == size_t.max)
                all.gone ~= number;
            else
                all.pieces ~= pieces_[at];
        }
        unsaved = null;
        return all;
    }

    /// It could not be saved, so it is to be tried again with what comes next.
    void giveBack(const BuildChange change)
    {
        foreach (ref one; change.pieces)
            unsaved ~= one.number;
        unsaved ~= change.gone;
    }

    // ----

    private ref const(WorldRulesDef) rule() const
    {
        return rows.rules[0];
    }

    private BuildFault faultOf(const Piece piece) const
    {
        import std.algorithm : canFind;

        if (!rows.things.canFind!((ref const thing) => thing.id.value == piece.thing) || piece.colour >= rule.colours)
            return BuildFault.unknownThing;
        if (piece.placing.size < rule.smallest || piece.placing.size > rule.largest)
            return BuildFault.badSize;
        const at = positionOf(piece.placing), low = rule.low, high = rule.high;
        if (!(at.x >= low.x && at.x <= high.x && at.y >= low.y && at.y <= high.y && at.z >= low.z && at.z <= high.z))
            return BuildFault.outside;
        return BuildFault.none;
    }

    /// The place in pieces_, or size_t.max.
    private size_t find(uint number) const
    {
        const at = placeFor(number);
        return at < pieces_.length && pieces_[at].number == number ? at : size_t.max;
    }

    private size_t placeFor(uint number) const
    {
        size_t low, high = pieces_.length;
        while (low < high)
        {
            const middle = (low + high) / 2;
            if (pieces_[middle].number < number)
                low = middle + 1;
            else
                high = middle;
        }
        return low;
    }

    private static bool isTwice(const uint[] all, uint number)
    {
        import std.algorithm : count;

        return all.count(number) > 1;
    }

    private static bool isTwice(const NumberedPiece[] all, uint number)
    {
        import std.algorithm : count;

        return all.count!((ref const one) => one.number == number) > 1;
    }

    private static Step turned(const Step step)
    {
        Step back;
        foreach (ref one; step)
            back ~= Touch(one.number, one.is_, one.was, one.after, one.before);
        return back;
    }

    /// Whether each piece is still as the step expects it, and there is room for those that come back.
    private BuildFault whyNot(const Step step) const
    {
        size_t come, go;
        foreach (ref one; step)
        {
            const at = find(one.number);
            if ((at != size_t.max) != one.was || one.was && pieces_[at].piece != one.before)
                return BuildFault.changedSince;
            come += !one.was;
            go += !one.is_;
        }
        return come > go && pieces_.length + come - go > rule.pieces ? BuildFault.tooManyPieces : BuildFault.none;
    }

    private BuildChange make(ulong who, Step step)
    {
        auto builder = &builders.require(who);
        builder.undone = null;
        builder.done ~= step;
        if (builder.done.length > rule.steps)
            builder.done = builder.done[$ - rule.steps .. $];
        return apply(step);
    }

    private BuildChange apply(const Step step)
    {
        import std.array : insertInPlace;
        import std.algorithm : remove;

        BuildChange all;
        foreach (ref one; step)
        {
            unsaved ~= one.number;
            const at = placeFor(one.number);
            if (!one.is_)
            {
                all.gone ~= one.number;
                pieces_ = pieces_.remove(at);
                continue;
            }
            all.pieces ~= NumberedPiece(one.number, one.after);
            if (one.was)
                pieces_[at].piece = one.after;
            else if (at == pieces_.length)
                pieces_ ~= all.pieces[$ - 1];
            else
                pieces_.insertInPlace(at, all.pieces[$ - 1]);
        }
        return all;
    }
}

/// What somebody may do in a world. Each includes those before it.
enum Right : ubyte { none, visit, build, own }

enum Visitors : ubyte { nobody, friends, named }

/// Whom the owner lets in, and who builds there. Only friends get in at all, and only as long as they are friends.
struct GuestRights
{
    Visitors visitors = Visitors.friends;
    Right[ulong] named;                     /// friends with a right of their own: visit or build. Only looked up

    Right of(ulong owner, ulong who, bool isFriend) const @safe
    {
        if (who == owner)
            return Right.own;
        if (!isFriend || visitors == Visitors.nobody)
            return Right.none;
        return named.get(who, visitors == Visitors.friends ? Right.visit : Right.none);
    }
}
