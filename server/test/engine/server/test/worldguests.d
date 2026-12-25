/// Who is kept out of a world, and by which name.
module engine.server.test.worldguests;

import engine.protocol;
import engine.server.characters : Request, WorldAsk;
import engine.server.test.worldtown;
import std.algorithm : count;
import std.conv : text;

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
