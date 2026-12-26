/// What guests do in somebody's world can be undone by its owner, however much it was and however long ago. And how much solid a world can hold.
module engine.game.test.guests;

import engine.core.math : Vec3;
import engine.core.placing : NumberedPiece, Piece;
import engine.core.random : Random;
import engine.game.builtmap : BuildChange;
import engine.game.building;
import engine.game.guestwork : GuestTouch;
import engine.game.solidload : SolidLoad;
import engine.game.test.built : piece, worldRows;
import std.algorithm : map;
import std.array : array, join;
import std.conv : text;
import std.range : iota;

private enum ulong erna = 1, bo = 2, olaf = 3;

private Building world(const NumberedPiece[] pieces = null, uint last = 0, const GuestTouch[] touches = null) @safe
{
    return new Building(worldRows, pieces, last, erna, touches);
}

private Piece post(float x) @safe
{
    return piece("post", Vec3(x, 0, 0));
}

/// 200 posts, 50 in each of four cells where no other group has any.
private Piece[] group(int i) @safe
{
    return iota(0, 200).map!(j => piece("post", Vec3(-145 + 4.5f * i, 20 + 10 * (j % 4), 0))).array;
}

@safe unittest // the owner undoes all that a guest did at once, and can take that back. The guest can not do it again
{
    auto w = world;
    BuildChange change;
    w.place(erna, [post(1), post(2)], change);                              // 1, 2
    w.remove(bo, [1], change);
    w.place(bo, [post(3)], change);                                         // 3
    w.change(bo, [NumberedPiece(3, post(4)), NumberedPiece(2, post(5))], change);
    assert(w.guests == [bo] && w.undoOf(olaf, change) == BuildFault.nothing);
    assert(!w.undoOf(bo, change) && change == BuildChange([NumberedPiece(1, post(1)), NumberedPiece(2, post(2))], [3]));
    assert(!w.guests.length && w.undoOf(bo, change) == BuildFault.nothing && w.undo(bo, change) == BuildFault.nothing && w.redo(bo, change) == BuildFault.nothing);
    assert(!w.undo(erna, change) && w.pieces == [NumberedPiece(2, post(5)), NumberedPiece(3, post(4))]);
    assert(!w.redo(erna, change) && w.pieces == [NumberedPiece(1, post(1)), NumberedPiece(2, post(2))]);
}

@safe unittest // what the guest has taken back themselves is nothing to undo, and what the owner has changed since is the owner's
{
    auto w = world;
    BuildChange change;
    w.place(erna, [post(1)], change);
    w.change(bo, [NumberedPiece(1, post(7))], change);
    w.place(bo, [post(2)], change);
    w.undo(bo, change);
    w.change(bo, [NumberedPiece(1, post(1))], change);
    assert(!w.guests.length);
    w.place(bo, [post(3), post(4)], change);                                // 3, 4
    w.change(erna, [NumberedPiece(4, post(5))], change);
    assert(!w.undoOf(bo, change) && change == BuildChange(null, [3]) && w.pieces == [NumberedPiece(1, post(1)), NumberedPiece(4, post(5))]);
}

@safe unittest // one guest after another: what Bo built and Olaf took away is there again when Olaf's is undone, and then Bo's can be undone
{
    auto w = world;
    BuildChange change;
    w.place(erna, [post(1)], change);
    w.place(bo, [post(2)], change);
    w.change(bo, [NumberedPiece(1, post(3))], change);
    w.remove(olaf, [1, 2], change);
    assert(w.guests == [olaf] && w.undoOf(bo, change) == BuildFault.nothing);
    assert(!w.undoOf(olaf, change) && w.pieces == [NumberedPiece(1, post(3)), NumberedPiece(2, post(2))] && w.guests == [bo]);
    assert(!w.undoOf(bo, change) && w.pieces == [NumberedPiece(1, post(1))] && !w.guests.length);
}

@safe unittest // a guest takes all 1000 pieces away and then does 2000 other steps, more than anybody can undo one by one. All 1000 come back
{
    auto w = world;
    BuildChange change;
    foreach (i; 0 .. 5)
        w.place(erna, iota(0, 200).map!(j => post(j % 100)).array, change);
    const before = w.pieces.dup;
    foreach (i; 0 .. 5)
        assert(!w.remove(bo, iota(1 + 200 * i, 201 + 200 * i).map!(j => cast(uint) j).array, change));
    foreach (i; 0 .. 1000)
    {
        w.place(bo, [post(i % 100)], change);
        w.remove(bo, [w.lastNumber], change);
    }
    assert(!w.pieces.length && !w.undoOf(bo, change) && change.pieces.length == 1000 && w.pieces == before);
}

@safe unittest // two guests who only place and take away for each other: of what is gone no more than 5000 pieces are remembered, and what the owner built is among them
{
    auto w = world;
    BuildChange change;
    w.place(erna, iota(0, 100).map!(j => post(j)).array, change);
    w.remove(bo, iota(1, 101).map!(j => cast(uint) j).array, change);
    foreach (i; 0 .. 60)                                                    // 12,000
    {
        w.place(olaf, group(i), change);
        w.remove(bo, change.pieces.map!((ref const one) => one.number).array, change);
        w.takeUnsaved;
    }
    // 1500 fit: her 100, and the newest 1400 of the others
    assert(!w.undoOf(bo, change) && w.pieces.length == 1500 && w.pieces[99].number == 100 && w.pieces[100].number == 100 + 12_000 - 1399);
    foreach (i; 0 .. 100)
        assert(w.pieces[i].piece == post(i));
    // away with them, and with the rest
    foreach (i; 0 .. 20)
        foreach (guest; w.guests.dup)
            w.undoOf(guest, change);
    assert(!w.guests.length && w.pieces.length == 100);
}

@safe unittest // three build, undo, go and come back, and the world is saved and opened again: once everything of the guests is undone, each piece is as the owner had it last
{
    auto w = world;
    BuildChange change;
    Piece[uint] hers, saved;
    GuestTouch[][uint] touches;
    auto random = Random(9);
    foreach (i; 0 .. 3_000)
    {
        const who = 1 + random.below(3);
        const number = w.pieces.length ? w.pieces[random.below(cast(uint) w.pieces.length)].number : 0;
        BuildFault fault;
        switch (random.below(7))
        {
        case 0, 1: fault = w.place(who, iota(0, 1 + random.below(3)).map!(j => post(random.below(90))).array, change); break;
        case 2, 3: fault = w.change(who, [NumberedPiece(number, post(random.below(90)))], change); break;
        case 4: fault = w.remove(who, [number], change); break;
        case 5: fault = w.undo(who, change); break;
        default: fault = w.redo(who, change);
        }
        if (who == erna && !fault)
        {
            foreach (ref one; change.pieces)
                hers[one.number] = one.piece;
            foreach (uint gone; change.gone)
                hers.remove(gone);
        }
        if (random.below(50))
            continue;
        const news = w.takeUnsaved;
        foreach (uint one; news.gone ~ news.pieces.map!((ref const one) => one.number).array)
        {
            touches.remove(one);
            saved.remove(one);
        }
        foreach (ref one; news.pieces)
            saved[one.number] = one.piece;
        foreach (ref one; w.touchesOf(news))
            touches.require(one.number) ~= one;
        w = world(saved.byKeyValue.map!(one => NumberedPiece(one.key, one.value)).array, w.lastNumber, touches.byValue.join);
    }
    assert(w.guests == [bo, olaf]);
    foreach (_; 0 .. 60)
        foreach (guest; w.guests.dup)
            w.undoOf(guest, change);
    assert(!w.guests.length && w.pieces.length == hers.length, text(w.pieces.length, " ", hers.length));
    foreach (ref one; w.pieces)
        assert(one.piece == hers[one.number]);
}

@safe unittest // by hand: a cliff at ten times its size is four boxes. The largest, 34 by 29 by 80 yards, touches 9, 9 and 21 cells of 4 yards, and its 12 triangles lie in
// 4 * (9 * 9 + 9 * 21 + 9 * 21) = 1836 of them. The others touch 9, 8, 17 and 5, 7, 12 and 7, 6, 11: 1444, 716 and 740. Together 4736
{
    auto load = SolidLoad(worldRows);
    const cliff = piece("cliff", Vec3(0.3f, 0.3f, 0), 0, 10);
    assert(!load.change(null, [cliff]) && load.total == 4736 && load.takeWork == 4736);
    assert(!load.change([cliff], [cliff, cliff]) && load.total == 2 * 4736 && load.takeWork == 3 * 4736 && load.work == 0);
    Piece passes = cliff;
    passes.solid = false;
    assert(!load.change([cliff, cliff], [passes]) && load.total == 0);
}

@safe unittest // no more solid than there may be, all together and in one place. A group goes through whole or not at all, and what one walks through does not count
{
    auto rows = worldRows;
    rows.rules[0].solid = 2 * 4736;
    auto w = new Building(rows, null, 0, erna);
    BuildChange change;
    const cliff = piece("cliff", Vec3(0.3f, 0.3f, 0), 0, 10);
    assert(w.place(erna, [cliff, cliff, cliff], change) == BuildFault.tooMuchSolid && !w.pieces.length && w.lastNumber == 0);
    assert(!w.place(erna, [cliff, cliff], change) && w.place(erna, [post(1)], change) == BuildFault.tooMuchSolid);
    assert(!w.remove(erna, [1], change) && !w.place(bo, [post(1)], change) && w.undo(erna, change) == BuildFault.tooMuchSolid);
    assert(!w.undo(bo, change) && !w.undo(erna, change) && w.pieces.length == 2);

    // a post has 12 triangles, and at 1 all of them lie in one cell. The next one begins at 4
    rows.rules[0].solidInCell = 24;
    w = new Building(rows, null, 0, erna);
    auto passes = post(1);
    passes.solid = false;
    assert(w.place(erna, [post(1), post(2), post(3)], change) == BuildFault.tooCrowded && !w.pieces.length);
    assert(!w.place(erna, [post(1), post(2), post(5), passes], change) && w.change(erna, [NumberedPiece(4, post(3))], change) == BuildFault.tooCrowded);
    assert(!w.change(erna, [NumberedPiece(2, post(3))], change));

    // and saved by older rules: the later ones are there and are walked through
    w = new Building(rows, [NumberedPiece(3, post(1)), NumberedPiece(5, post(2)), NumberedPiece(8, post(3)), NumberedPiece(9, post(5))], 9, erna);
    assert(w.pieces.map!((ref const one) => one.piece.solid).array == [true, true, false, true] && !w.hasUnsaved);
}
