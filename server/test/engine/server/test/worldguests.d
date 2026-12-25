/// What the owner of a world can do about guests when it is late: undo what they did, and keep out who may not come. And building more solid than a world can hold.
module engine.server.test.worldguests;

import engine.core.math : Quat, Vec3;
import engine.core.placing : Piece, placingOf;
import engine.protocol;
import engine.server.characters : Request, WorldAsk;
import engine.server.test.worldtown;
import std.algorithm : count, map;
import std.array : array;
import std.conv : text;
import std.range : iota, repeat;

private uint[] numbers(uint from, uint many)
{
    return iota(from, from + many).array;
}

unittest // A guest takes all 450 pieces away and builds 210 others. Then they are friends no more, the guest is gone, and the world has closed. All of it is undone at once
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    foreach (i; 0 .. 3)
        t.wish(0, PlacePieces(0, iota(0, 150).map!(j => post(j % 50 - 25, 3 * i)).array));
    auto before = t.seen[0].pieces.dup;
    t.tell(0, SetRights(WhoVisits.friends, false, [NamedRight("Bodil", WorldRight.build)]));
    t.tell(1, VisitWorld("Anna"));
    assert(!t.seen[0].rights.guests.length);
    foreach (i; 0 .. 3)
        assert(!t.wish(1, RemovePieces(0, numbers(1 + 150 * i, 150))));
    assert(!t.wish(1, PlacePieces(0, iota(0, 200).map!(j => post(j % 50 - 25, 9)).array)) && !t.wish(1, PlacePieces(0, iota(0, 10).map!(j => post(j, 12)).array)));
    assert(t.seen[0].pieces.length == 210 && t.seen[0].rights.guests == [GuestName("Bodil")] && !t.seen[1].rights.guests.length);
    t.tell(0, Relate(Wish.part, "Bodil"));
    t.run(0.4);
    assert(t.guests[1].area.map != 7);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    t.tell(0, VisitWorld());
    assert(t.isIn(0, "Anna") && t.seen[0].pieces.length == 210 && t.seen[0].rights.guests == [GuestName("Bodil")]);
    const steps = t.seen[0].steps.length;
    assert(!t.wish(0, Undo(0, "bodil")));
    assert(t.seen[0].pieces == before && !t.seen[0].rights.guests.length);
    // 450 come and 210 go, 200 of each at the most in one message, all in the same step
    assert(t.seen[0].steps.length == steps + 3 && t.seen[0].steps[$ - 1].tick == t.seen[0].steps[$ - 3].tick && t.seen[0].steps[$ - 1].pieces.length == 50);
    assert(t.wish(0, Undo(0, "Bodil")) == BuildRefusal.badName);
    // and it is undone after the next opening too
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    t.tell(0, VisitWorld());
    assert(t.seen[0].pieces == before && !t.seen[0].rights.guests.length);
}

unittest // Whoever may not come makes the server read who may come, and nothing else. Of the pieces nothing is read before it is known that they may
{
    auto t = Town(2);
    t.befriend(0, 1);
    size_t asked(WorldAsk.Kind kind) { return t.house.records.asked.count!(one => one.kind == Request.Kind.world && one.world.kind == kind); }
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, [post(1)]));
    t.tell(0, SetRights(WhoVisits.nobody));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    const looks = asked(WorldAsk.Kind.look), rights = asked(WorldAsk.Kind.rights);
    foreach (i; 0 .. 3)
    {
        t.tell(1, VisitWorld("Anna"));
        t.run(0.6);
    }
    assert(t.seen[1].refusals.count!(one => one.why == BuildRefusal.notOpen) == 3 && !t.isIn(1, "Anna"));
    assert(asked(WorldAsk.Kind.look) == looks && asked(WorldAsk.Kind.rights) == rights + 3, text(asked(WorldAsk.Kind.rights)));
    // both at once: the owner gets in, the other one does not
    t.guests[1].send(VisitWorld("Anna"));
    t.guests[0].send(VisitWorld());
    t.run(0.5);
    assert(t.isIn(0, "Anna") && !t.isIn(1, "Anna") && t.seen[1].refusals.length == 4);
    t.tell(0, SetRights(WhoVisits.friends));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    t.tell(1, VisitWorld("Anna"));
    t.run(0.2);
    assert(t.isIn(1, "Anna") && t.seen[1].pieces.length == 1 && asked(WorldAsk.Kind.look) == looks + 2);
}

unittest // A name is the same in small and in capital letters, when a right is given and when it is taken away. Named twice, the last one counts
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    t.tell(1, VisitWorld("ANNA"));
    void give(NamedRight[] named)
    {
        t.run(0.3);
        t.tell(0, SetRights(WhoVisits.friends, false, named));
    }
    foreach (name; ["bodil", "BODIL", "Bodil", "bOdIl"])
    {
        give([NamedRight(name, WorldRight.build)]);
        assert(t.seen[1].rights.yours == WorldRight.build && t.seen[0].rights.named == [NamedRight("Bodil", WorldRight.build)]);
        give([NamedRight("Bodil", WorldRight.build), NamedRight(name, WorldRight.visit)]);
        assert(t.seen[1].rights.yours == WorldRight.visit && t.seen[0].rights.named == [NamedRight("Bodil", WorldRight.visit)]);
        give([NamedRight(name, WorldRight.build)]);
        give(null);
        assert(t.seen[1].rights.yours == WorldRight.visit && !t.seen[0].rights.named.length);
    }
    assert(!t.seen[0].refusals.length);
}

unittest // Large rocks on one another until no more may be there: the whole group is refused. What one walks through may be, and what was refused has cost its time
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    auto one = Piece(29, placingOf(Vec3(0.3f, 0.3f, 0), Quat.init, 10), 0, true);      // a cliff, 4736 triangles by cell. 211 fit, and trying 81 of the second group costs 7 steps
    enum group = 130;
    auto why = cast(BuildRefusal) 0;
    size_t groups;
    while (!why && groups < 5)
    {
        why = t.wish(0, PlacePieces(0, one.repeat(group).array));
        groups += !why;
        t.run(6);
    }
    assert(why == BuildRefusal.tooCrowded || why == BuildRefusal.tooMuchSolid, text(why, " ", groups));
    assert(t.seen[0].pieces.length == group * groups);
    one.solid = false;
    assert(!t.wish(0, PlacePieces(0, one.repeat(group).array)));
    one.solid = true;
    assert(t.wish(0, PlacePieces(0, one.repeat(group).array)) == why && t.wish(0, PlacePieces(0, [post(1)])) == BuildRefusal.tooFast);
}

unittest // 200 cliffs of 4736 triangles by cell. One goes, and 199 are made anew: the next change waits for the 9 steps that 942,464 are worth. Both are told when they are solid
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, Piece(29, placingOf(Vec3(0.3f, 0.3f, 0), Quat.init, 10), 0, true).repeat(200).array));
    t.run(3);
    const before = t.seen[0].steps.length;
    foreach (uint i; 1 .. 4)
    {
        t.guests[0].send(RemovePieces(100 + i, [i]));
        t.house.run(1 / 60.0, &t.guests[0]);
    }
    t.run(0.4);
    const steps = t.seen[0].steps[before .. $];
    assert(steps.map!(one => one.request).array == [101, 102, 103] && !t.seen[0].refusals.length, text(steps));
    assert(steps[1].tick == steps[0].tick + 10 && steps[2].tick == steps[1].tick, text(steps));
}
