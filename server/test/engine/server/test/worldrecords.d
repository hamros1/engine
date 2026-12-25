/// What is kept of a world that somebody builds, the same in memory and in PostgreSQL.
module engine.server.test.worldrecords;

import engine.core.placing : NumberedPiece, Piece, Placing;
import engine.game.building : Right, Visitors;
import engine.game.guestwork : GuestTouch;
import engine.server.characters;
import engine.server.characters.memory : Memory;
import engine.server.characters.tables : Tables;
import engine.server.test.records : Asker, Shelf;
import engine.server.test.support : mage;
import engine.server.test.tables : InTables, takenOver, thrown, withTables;
import engine.store;
import engine.store.testing : TestDatabase;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

private enum ulong erna = 11, bo = 12, olaf = 13;

/// Each of its numbers another one, with the least and the greatest that the wire can bring.
private Piece pieceOf(int i)
{
    const Placing placing = {at: [i, -i, i % 2 ? int.max : int.min], turn: [cast(short) i, short.min, short.max], size: cast(ushort)(65_535 - i)};
    return Piece(uint.max / 2 - i, placing, cast(ubyte)(i % 256), i % 3 != 0);
}

private NumberedPiece[] pieces(int from, int to)
{
    return iota(from, to).map!(i => NumberedPiece(i, pieceOf(i))).array;
}

private WorldAnswer ask(ref Asker asker, const WorldAsk ask)
{
    Request request = {kind: Request.Kind.world, account: ask.owner, world: ask};
    const answer = asker.answer(request);
    assert(!answer.fault.length, answer.fault);
    return answer.world;
}

private WorldAnswer look(ref Asker asker, ulong owner)
{
    WorldAsk one = {kind: WorldAsk.Kind.look, owner: owner};
    return ask(asker, one);
}

private void checkWorlds(Shelf shelf)
{
    auto asker = Asker(shelf);
    asker.run;
    foreach (account, name; [erna: "Erna", bo: "Bo", olaf: "Olaf"])
        asker.character(asker.account(account, name), mage);
    assert(asker.look(erna).name == "Erna");
    const none = asker.look(erna), empty = look(asker, erna);
    assert(empty.isNew && !empty.pieces.length && empty.state == WorldState.init && none.name == "Erna");

    // all 400 pieces with their numbers, and whom she has named
    WorldAsk keep = {kind: WorldAsk.Kind.keep, owner: erna, state: WorldState(2, 400, Visitors.named, [NamedAccount(bo, Right.build), NamedAccount(olaf, Right.visit)]), pieces: pieces(1, 401)};
    foreach (_; 0 .. 2)                 // the second time nothing changes
    {
        ask(asker, keep);
        const kept = look(asker, erna);
        assert(!kept.isNew && kept.state == keep.state && kept.pieces == keep.pieces);
    }
    // a step: 3 is gone, 5 is another one, 401 is new, and nobody is named any more
    WorldAsk step = {kind: WorldAsk.Kind.keep, owner: erna, state: WorldState(3, 402, Visitors.nobody), pieces: [NumberedPiece(5, pieceOf(77)), NumberedPiece(401, pieceOf(8))], gone: [3, 402]};
    ask(asker, step);
    ask(asker, step);
    const after = look(asker, erna);
    assert(after.state == step.state && after.pieces.length == 400);
    assert(after.pieces[0 .. 4] == [NumberedPiece(1, pieceOf(1)), NumberedPiece(2, pieceOf(2)), NumberedPiece(4, pieceOf(4)), NumberedPiece(5, pieceOf(77))] && after.pieces[$ - 1].number == 401);
    assert(look(asker, bo).isNew);

    // what guests did: 5 was changed by Bo and then by Olaf, 7 was not there before Olaf and is gone again
    const touches = [GuestTouch(5, 0, bo, true, pieceOf(5)), GuestTouch(5, 1, olaf, true, pieceOf(6)), GuestTouch(7, 0, olaf, false), GuestTouch(3, 0, olaf, true, pieceOf(3))];
    WorldAsk guests = {kind: WorldAsk.Kind.keep, owner: erna, state: step.state, pieces: [NumberedPiece(5, pieceOf(70)), NumberedPiece(7, pieceOf(9))], gone: [3], touches: touches};
    foreach (_; 0 .. 2)
    {
        ask(asker, guests);
        const kept = look(asker, erna);
        assert(kept.touches == [touches[3], touches[0], touches[1], touches[2]] && kept.guests == [GuestAccount(bo, "Bo"), GuestAccount(olaf, "Olaf")], text(kept.touches));
    }
    guests.touches = touches[0 .. 1];
    ask(asker, guests);
    assert(look(asker, erna).touches == touches[0 .. 1] && look(asker, erna).guests == [GuestAccount(bo, "Bo")]);
    // and who may come is told without anything else
    WorldAsk rights = {kind: WorldAsk.Kind.rights, owner: erna};
    WorldAnswer onlyState = {state: step.state};
    assert(ask(asker, rights) == onlyState);
    ask(asker, step);
    guests = WorldAsk(WorldAsk.Kind.keep, erna, step.state, [NumberedPiece(7, pieceOf(7))]);
    ask(asker, guests);
    assert(look(asker, erna) == after);

    // blueprints, by place. An empty one is gone
    void print(ulong whose, const Blueprint one)
    {
        WorldAsk wish = {kind: WorldAsk.Kind.keepBlueprint, owner: whose, blueprint: one};
        ask(asker, wish);
    }
    const(Blueprint)[] prints(ulong whose)
    {
        WorldAsk wish = {kind: WorldAsk.Kind.blueprints, owner: whose};
        return ask(asker, wish).blueprints;
    }
    const gate = Blueprint(20, "Gate; drop 'table'", 200.iota.map!(i => pieceOf(200 - i)).array), bench = Blueprint(1, "Bänk", [pieceOf(1)]);
    print(erna, gate);
    print(erna, bench);
    print(erna, bench);
    print(bo, Blueprint(1, "Bo's", [pieceOf(3)]));
    assert(prints(erna) == [bench, gate], text(prints(erna).length));
    print(erna, Blueprint(20, "Gate", [pieceOf(9)]));
    print(erna, Blueprint(1));
    assert(prints(erna) == [Blueprint(20, "Gate", [pieceOf(9)])] && prints(bo).length == 1 && !prints(olaf).length);

    // whoever has no character has nothing to build with
    WorldAsk stranger = {kind: WorldAsk.Kind.look, owner: 99};
    Request request = {kind: Request.Kind.world, account: 99, world: stranger};
    assert(asker.answer(request).fault.length);

    // and after the next start
    auto next = Asker(shelf);
    next.run;
    const still = look(next, erna);
    assert(still.pieces == after.pieces && still.state == after.state);
}

private final class InMemory : Shelf
{
    private Memory memory;
    this() { memory = new Memory; }
    Records open() { return memory; }
    void pass() {}
}

unittest
{
    checkWorlds(new InMemory);
}

unittest
{
    withTables((InTables shelf) { checkWorlds(shelf); });
}

unittest // The line is cut before each statement of a step, and once more when it is saved but the answer has not come: never a part of it is there
{
    withTables((InTables shelf) {
        int serving;
        size_t seen, cutAt, cuts;
        bool afterCommit;
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        // Nobody ever reads a part: what is there before each statement is one of the two
        size_t[2] here;
        void whole()
        {
            const many = other.run("select count(*) from world_pieces").get!size_t(0, 0), last = other.run("select coalesce(max(last_piece), 0) from worlds").get!size_t(0, 0);
            assert(many == here[0] && last == here[0] || many == here[1] && last == here[1], text(many, " ", last, " ", here));
        }
        shelf.tap = (string sql, bool done) {
            if (!cutAt)
                return;
            whole();
            if (done != afterCommit || afterCommit && sql != "commit" || ++seen < cutAt)
                return;
            cutAt = 0;
            cuts++;
            shelf.made.cut(serving);
            if (afterCommit)
                throw new StoreException(Trouble.lost, "the answer is lost");
        };
        auto asker = Asker(shelf);
        asker.run;
        asker.character(asker.account(erna, "Erna"), mage);
        size_t statements;
        foreach (after; [false, true])
            foreach (at; 1 .. 100)
            {
                serving = other.run("select pid from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid() and backend_type = 'client backend'").get!int(0, 0);
                const old = cast(int) here[1];
                here = [old, old + 50];
                WorldAsk step = {kind: WorldAsk.Kind.keep, owner: erna, state: WorldState(1, old + 50), pieces: pieces(old + 1, old + 51)};
                seen = 0;
                afterCommit = after;
                cutAt = at;
                const before = cuts;
                ask(asker, step);
                cutAt = 0;
                here[0] = here[1];
                whole();
                if (cuts == before)
                    break;
                statements += !after;
            }
        assert(statements > 4);
    });
}

unittest // A second server has taken the database over: the first writes nothing into a world any more
{
    withTables((InTables shelf) {
        auto asker = Asker(shelf);
        asker.run;
        asker.character(asker.account(erna, "Erna"), mage);
        WorldAsk step = {kind: WorldAsk.Kind.keep, owner: erna, state: WorldState(1, 5), pieces: pieces(1, 6)};
        ask(asker, step);
        auto second = takenOver(shelf);
        scope (exit)
            second.close();
        second.ask(Request(Request.Kind.run, 1));
        Answer answer;
        while (!second.next(answer))
            shelf.pass();
        WorldAsk late = {kind: WorldAsk.Kind.keep, owner: erna, state: WorldState(1, 6), pieces: pieces(6, 7), gone: [1]};
        assert(thrown({ ask(asker, late); }).trouble == Trouble.over);
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        assert(other.run("select number from world_pieces order by number").length == 5 && other.run("select last_piece from worlds").get!uint(0, 0) == 5);
    });
}
