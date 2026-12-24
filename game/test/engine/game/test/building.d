/// The rules of building, on the real rows: limits, groups, and undoing when several build at once.
module engine.game.test.building;

import engine.core.math : Vec3;
import engine.core.placing : NumberedPiece, Piece;
import engine.core.random : Random;
import engine.game.builtmap : BuildChange;
import engine.game.building;
import engine.game.test.built : piece, thing, worldRows;

private enum ulong erna = 1, bo = 2;

private Building empty() @safe
{
    return new Building(worldRows, null, 0);
}

private Piece post(float x) @safe
{
    return piece("post", Vec3(x, 0, 0));
}

@safe unittest // numbers follow each other and none is given twice, also after the last one was removed. Undoing brings back the same number
{
    auto world = empty;
    BuildChange change;
    assert(!world.place(erna, [post(1), post(2)], change) && change == BuildChange([NumberedPiece(1, post(1)), NumberedPiece(2, post(2))]));
    assert(!world.remove(erna, [2], change) && change == BuildChange(null, [2]));
    assert(!world.place(bo, [post(3)], change) && change.pieces[0].number == 3);
    assert(!world.undo(erna, change) && change == BuildChange([NumberedPiece(2, post(2))]));
    assert(world.pieces == [NumberedPiece(1, post(1)), NumberedPiece(2, post(2)), NumberedPiece(3, post(3))]);
    assert(!world.undo(erna, change) && change == BuildChange(null, [1, 2]));
    assert(world.undo(erna, change) == BuildFault.nothing);
    assert(!world.redo(erna, change) && change.pieces.length == 2 && !world.redo(erna, change) && change.gone == [2]);
    assert(world.redo(erna, change) == BuildFault.nothing && world.pieces.length == 2 && world.lastNumber == 3);
}

@safe unittest // each limit, and one wrong piece keeps the whole group out
{
    const rows = worldRows;
    auto world = empty;
    BuildChange change;
    Piece wrong(void delegate(ref Piece) @safe spoil) { auto one = post(0); spoil(one); return one; }
    BuildFault tried(const Piece one) { return world.place(erna, [post(0), one], change); }
    assert(tried(wrong((ref one) { one.thing = 0; })) == BuildFault.unknownThing);
    assert(tried(wrong((ref one) { one.thing = 61; })) == BuildFault.unknownThing);
    assert(tried(wrong((ref one) { one.colour = 12; })) == BuildFault.unknownThing);
    foreach (size; [0, 9, 1001, 65_535])
        assert(tried(wrong((ref one) { one.placing.size = cast(ushort) size; })) == BuildFault.badSize);
    foreach (axis, most; [15_000, 15_000, 8_000])
        foreach (at; [most + 1, -most - 1 - (axis == 2 ? -4_000 : 0), int.max, int.min])
            assert(tried(wrong((ref one) { one.placing.at[axis] = at; })) == BuildFault.outside);
    assert(world.pieces.length == 0 && !world.hasUnsaved);
    // the edges themselves are allowed
    auto far = post(0);
    far.placing.at = [15_000, -15_000, 8_000];
    far.placing.size = 1000;
    far.colour = 11;
    assert(!world.place(erna, [far], change));
    assert(world.place(erna, null, change) == BuildFault.nothing && world.change(erna, null, change) == BuildFault.nothing && world.remove(erna, null, change) == BuildFault.nothing);
    // twice in one group, not there, another thing, and nothing new
    assert(world.remove(erna, [1, 1], change) == BuildFault.unknownPiece && world.remove(erna, [1, 2], change) == BuildFault.unknownPiece);
    assert(world.change(erna, [NumberedPiece(1, post(1)), NumberedPiece(1, post(2))], change) == BuildFault.unknownPiece);
    assert(world.change(erna, [NumberedPiece(1, piece("wall", Vec3(0, 0, 0)))], change) == BuildFault.unknownThing);
    assert(world.change(erna, [NumberedPiece(1, far)], change) == BuildFault.nothing);
    assert(world.pieces == [NumberedPiece(1, far)]);
    // 1000 at the most. The last group fits exactly, and undoing a removal finds no room when somebody else has taken it
    foreach (i; 0 .. 9)
        assert(!world.place(erna, group(100), change));
    assert(world.place(bo, group(100), change) == BuildFault.tooManyPieces && !world.place(bo, group(99), change) && world.pieces.length == rows.rules[0].pieces);
    assert(!world.remove(erna, [1], change) && !world.place(bo, [post(5)], change));
    assert(world.undo(erna, change) == BuildFault.tooManyPieces && !world.undo(bo, change) && !world.undo(erna, change) && change.pieces[0].number == 1);
}

private Piece[] group(size_t many) @safe
{
    Piece[] all;
    foreach (i; 0 .. many)
        all ~= post(i);
    return all;
}

@safe unittest // two build: each undoes only their own. What the other has changed since stays, whole, and the step before it can still be undone
{
    auto world = empty;
    BuildChange change;
    world.place(erna, [post(1), post(2)], change);      // 1, 2
    world.place(bo, [post(3)], change);                 // 3
    world.place(erna, [post(4)], change);               // 4
    assert(!world.undo(erna, change) && change.gone == [4]);
    assert(!world.redo(erna, change) && change.pieces[0].number == 4);
    world.change(bo, [NumberedPiece(4, post(40))], change);
    assert(world.undo(erna, change) == BuildFault.changedSince && world.pieces[3].piece == post(40));
    assert(!world.undo(erna, change) && change.gone == [1, 2]);     // the one before
    // if Bo undoes theirs first, Erna's is as she left it
    world = empty;
    world.place(erna, [post(1)], change);
    world.change(bo, [NumberedPiece(1, post(9))], change);
    assert(!world.undo(bo, change) && change.pieces == [NumberedPiece(1, post(1))] && !world.undo(erna, change) && change.gone == [1]);
    // and Bo cannot do theirs again to something that is gone
    assert(world.redo(bo, change) == BuildFault.changedSince && world.redo(bo, change) == BuildFault.nothing && world.pieces.length == 0);
    // a new step forgets what was undone
    assert(!world.redo(erna, change) && !world.undo(erna, change) && !world.place(erna, [post(2)], change) && world.redo(erna, change) == BuildFault.nothing);
}

@safe unittest // the owner undoes what a guest did, and can take that back. The guest can not do it again
{
    auto world = empty;
    BuildChange change;
    world.place(erna, [post(1)], change);
    world.remove(bo, [1], change);
    assert(world.undoOf(erna, 3, change) == BuildFault.nothing);
    assert(!world.undoOf(erna, bo, change) && change.pieces == [NumberedPiece(1, post(1))]);
    assert(world.redo(bo, change) == BuildFault.nothing && world.undo(bo, change) == BuildFault.nothing);
    assert(!world.undo(erna, change) && change.gone == [1] && world.undo(erna, change) == BuildFault.changedSince);
    // what the owner changed after the guest stays, and is forgotten in the guest's list
    world = empty;
    world.place(bo, [post(1)], change);
    world.place(bo, [post(2)], change);
    world.change(erna, [NumberedPiece(2, post(5))], change);
    assert(world.undoOf(erna, bo, change) == BuildFault.changedSince && !world.undoOf(erna, bo, change) && change.gone == [1]);
}

@safe unittest // 100 steps and no more
{
    auto world = empty;
    BuildChange change;
    foreach (i; 0 .. 105)
        world.place(erna, [post(i)], change);
    foreach (i; 0 .. 100)
        assert(!world.undo(erna, change));
    assert(world.undo(erna, change) == BuildFault.nothing && world.pieces.length == 5);
    foreach (i; 0 .. 100)
        assert(!world.redo(erna, change));
    assert(world.pieces.length == 105);
}

@safe unittest // what is unsaved, taken now and then and written over what was saved, is always the world as it is
{
    auto world = empty;
    BuildChange change;
    Piece[uint] saved;
    auto random = Random(4);
    foreach (i; 0 .. 2_000)
    {
        const who = 1 + random.below(3);
        const number = world.pieces.length ? world.pieces[random.below(cast(uint) world.pieces.length)].number : 0;
        switch (random.below(6))
        {
        case 0, 1: world.place(who, group(1 + random.below(4)), change); break;
        case 2: world.change(who, [NumberedPiece(number, post(random.below(90)))], change); break;
        case 3: world.remove(who, [number], change); break;
        case 4: world.undo(who, change); break;
        default: world.redo(who, change);
        }
        if (random.below(20))
            continue;
        const news = world.takeUnsaved;
        if (!random.below(4))
        {
            world.giveBack(news);           // it could not be saved
            continue;
        }
        foreach (uint gone; news.gone)
            saved.remove(gone);
        foreach (ref one; news.pieces)
            saved[one.number] = one.piece;
        assert(!world.hasUnsaved && saved.length == world.pieces.length);
        foreach (ref one; world.pieces)
            assert(saved[one.number] == one.piece);
    }
}

@safe unittest // pieces kept together stand around 0: from x 1 to 4 and at height 2 they go 2.5 back and 2 down
{
    auto world = empty;
    BuildChange change;
    world.place(erna, [piece("post", Vec3(1, 0, 2)), piece("wall", Vec3(4, 0, 3), 90)], change);
    assert(world.together([1, 2]) == [piece("post", Vec3(-1.5f, 0, 0)), piece("wall", Vec3(1.5f, 0, 1), 90)]);
    assert(world.together([1, 9]) is null && world.together([1, 1]) is null);
}

@safe unittest // who may do what
{
    GuestRights rights = {named: [2: Right.build, 3: Right.visit]};
    assert(rights.of(1, 1, false) == Right.own && rights.of(1, 2, true) == Right.build && rights.of(1, 4, true) == Right.visit);
    assert(rights.of(1, 2, false) == Right.none);       // no friend any more
    rights.visitors = Visitors.named;
    assert(rights.of(1, 4, true) == Right.none && rights.of(1, 3, true) == Right.visit && rights.of(1, 2, true) == Right.build);
    rights.visitors = Visitors.nobody;
    assert(rights.of(1, 2, true) == Right.none && rights.of(1, 1, true) == Right.own);
}
