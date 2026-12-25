/// The pieces that one is dragging, and what becomes of them when somebody else changes them meanwhile.
module engine.client.builder.held;

import engine.client.builder.site : SiteNews;
import engine.core.placing : NumberedPiece, Piece;
import std.algorithm : countUntil;

package struct Held
{
    NumberedPiece[] before, now;            /// in the same order

    /// All pieces, with these where they are now.
    const(NumberedPiece)[] over(const NumberedPiece[] pieces) const
    {
        if (!now.length)
            return pieces;
        auto all = pieces.dup;
        foreach (ref one; all)
        {
            const at = now.countUntil!(mine => mine.number == one.number);
            if (at >= 0)
                one = now[at];
        }
        return all;
    }

    /// They stay in the hand. Those that are gone are not, and colour and solidity are as somebody else has made them.
    void follow(const SiteNews news, const NumberedPiece[] pieces)
    {
        foreach (both; news.renumbered)
            foreach (list; [before, now])
                foreach (ref one; list)
                    if (one.number == both[0])
                        one.number = both[1];
        if (!news.changes.length && !news.refused.length)
            return;
        Held left;
        foreach (i, ref one; before)
        {
            const at = pieces.countUntil!(other => other.number == one.number);
            if (at < 0)
                continue;
            left.before ~= one;
            left.now ~= now[i];
            foreach (piece; [&left.before[$ - 1].piece, &left.now[$ - 1].piece])
            {
                piece.colour = pieces[at].piece.colour;
                piece.solid = pieces[at].piece.solid;
            }
        }
        this = left;
    }
}

unittest // Three are held. The first is painted, the second is gone, the third has just got its number
{
    import engine.core.placing : Placing;
    import engine.game.builtmap : BuildChange;

    auto held = Held([NumberedPiece(1, Piece(7)), NumberedPiece(2, Piece(7)), NumberedPiece(900, Piece(7))]);
    held.now = held.before.dup;
    foreach (ref one; held.now)
        one.piece.placing.at[0] = 150;
    const there = [NumberedPiece(1, Piece(7, Placing.init, 4)), NumberedPiece(3, Piece(7)), NumberedPiece(8, Piece(9))];
    held.follow(SiteNews([BuildChange.init], [[900, 3]]), there);
    assert(held.now.length == 2 && held.now[0].number == 1 && held.now[1].number == 3);
    assert(held.now[0].piece.colour == 4 && held.before[0].piece.colour == 4 && held.now[1].piece.placing.at[0] == 150);
    const all = held.over(there);
    assert(all.length == 3 && all[0].piece.placing.at[0] == 150 && all[2] == there[2]);
}
