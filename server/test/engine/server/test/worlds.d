/// Worlds that players build: every wish, forged ones too, who may come, and what happens to those who are there.
module engine.server.test.worlds;

import engine.core.math : length, Quat, Vec3;
import engine.core.placing : NumberedPiece, Piece, Placing, placingOf;
import engine.net : LinkState;
import engine.protocol;
import engine.server.characters : Request, WorldAsk;
import engine.server.test.house;
import engine.server.test.late : Fault, Late;
import engine.server.test.support : spell;
import engine.server.test.worldtown;
import std.algorithm : all, canFind, count, map;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.range : iota;

unittest // A world of one's own: there at once with nothing in it, built in, left, and as it was when one comes back, also after everybody has forgotten it
{
    auto t = Town(1);
    const village = t.guests[0].area.matchId;
    t.tell(0, VisitWorld());
    assert(t.isIn(0, "Anna") && t.seen[0].isWhole && t.seen[0].parts == 1 && t.seen[0].begins.yours == WorldRight.own && t.seen[0].begins.most == 1500);
    assert(t.seen[0].rights.visitors == WhoVisits.friends && t.guests[0].area.mode == 0);
    assert(!t.wish(0, PlacePieces(0, [post(1), post(2)])));
    assert(t.seen[0].pieces == [1u: post(1), 2u: post(2)] && t.seen[0].steps[0].by == t.guests[0].area.you);
    assert(!t.wish(0, ChangePieces(0, [NumberedPiece(2, post(5))])) && !t.wish(0, RemovePieces(0, [1])) && t.seen[0].pieces == [2u: post(5)]);
    assert(!t.wish(0, Undo()) && !t.wish(0, Undo()) && t.seen[0].pieces == [1u: post(1), 2u: post(2)] && !t.wish(0, Redo()));
    t.tell(0, SetMood(3));
    assert(t.seen[0].mood == 3);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(t.guests[0].area.matchId == village);
    t.run(65);
    t.tell(0, VisitWorld());
    assert(t.isIn(0, "Anna") && t.seen[0].pieces == [1u: post(1), 2u: post(5)] && t.seen[0].mood == 3);
    // what is new gets a number that nothing had, although the last one is gone
    t.wish(0, RemovePieces(0, [2]));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    t.tell(0, VisitWorld());
    assert(!t.wish(0, PlacePieces(0, [post(7)])) && 3 in t.seen[0].pieces);
    assert(t.wish(0, Undo()) == 0 && t.wish(0, Undo()) == BuildRefusal.nothing);     // steps are not kept
}

unittest // Forged wishes: no piece of a group comes in when one is wrong, and nothing breaks
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    Piece wrong(void delegate(ref Piece) spoil) { auto one = post(0); spoil(one); return one; }
    BuildRefusal tried(void delegate(ref Piece) spoil) { t.run(0.2); return t.wish(0, PlacePieces(0, [post(1), wrong(spoil)])); }
    assert(tried((ref one) { one.thing = 999; }) == BuildRefusal.unknownThing && tried((ref one) { one.colour = 255; }) == BuildRefusal.unknownThing);
    assert(tried((ref one) { one.placing.size = 0; }) == BuildRefusal.badSize && tried((ref one) { one.placing.size = ushort.max; }) == BuildRefusal.badSize);
    assert(tried((ref one) { one.placing.at = [int.max, 0, 0]; }) == BuildRefusal.outside && tried((ref one) { one.placing.at = [0, int.min, 0]; }) == BuildRefusal.outside);
    // whoever writes numbers that are none gets a place that is outside
    assert(tried((ref one) { one.placing = placingOf(Vec3(float.nan, 0, 0), Quat(float.nan, 0, 0, 0), float.nan); }) == BuildRefusal.badSize);
    assert(tried((ref one) { one.placing.at = placingOf(Vec3(0, float.infinity, 0), Quat.init, 1).at; }) == BuildRefusal.outside);
    assert(t.wish(0, ChangePieces(0, [NumberedPiece(77, post(1))])) == BuildRefusal.unknownPiece && t.wish(0, RemovePieces(0, [0])) == BuildRefusal.unknownPiece);
    assert(t.wish(0, PlacePieces()) == BuildRefusal.nothing);
    assert(!t.seen[0].pieces.length);
    // a turning of any three numbers is one
    assert(!t.wish(0, PlacePieces(0, [Piece(3, Placing([0, 0, 0], [short.min, short.max, short.min]), 0, true)])));
    // a mood that is none, a blueprint of nothing or in a place that is none
    const refused = t.seen[0].refusals.length;
    t.tell(0, SetMood(9));
    t.run(0.5);
    t.tell(0, SaveBlueprint(21, "Post", [1]));
    t.tell(0, SaveBlueprint(1, "Post", [1, 1]));
    t.run(1);
    t.tell(0, SaveBlueprint(1, "  ", [1]));
    assert(t.seen[0].refusals[refused .. $].map!(one => one.why).array == [BuildRefusal.unknownThing, BuildRefusal.noRight, BuildRefusal.unknownPiece, BuildRefusal.badName],
        text(t.seen[0].refusals[refused .. $]));
    assert(t.guests[0].link.state != LinkState.closed);
}

unittest // 201 pieces are more than the wire allows, and then the line ends
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    t.guests[0].sendRaw(Opcode.placePieces, cast(ubyte[]) [1, 0, 0, 0, 201, 1] ~ new ubyte[201 * 26]);
    t.run(0.1);
    assert(decode!Goodbye(t.guests[0].last.body_).reason == GoodbyeReason.badMessage);
    assert(!t.seen[0].pieces.length);
}

unittest // 20 in one moment are built and the next 10 refused, whatever kind they are. A second later there is room again. A flood ends the line, and the world stays whole
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    foreach (i; 0 .. 15)
        t.guests[0].send(PlacePieces(i + 1, [post(i)]));
    foreach (i; 15 .. 30)
        t.guests[0].send(Undo(i + 1));
    t.run(0.1);
    assert(t.seen[0].steps.length == 20 + 1 || t.seen[0].steps.length == 20, text(t.seen[0].steps.length));
    assert(t.seen[0].refusals.all!(one => one.why == BuildRefusal.tooFast) && t.seen[0].refusals.length + t.seen[0].steps.length == 30);
    t.run(1.1);
    assert(!t.wish(0, PlacePieces(0, [post(9)])));
    const pieces = t.seen[0].pieces.length;
    t.run(1.1);
    foreach (i; 0 .. 90)            // 40 in a second, and as many as fit into the silence before
        t.guests[0].send(PlacePieces(100 + i, [post(i)]));
    t.run(0.2);
    assert(decode!Goodbye(t.guests[0].last.body_).reason == GoodbyeReason.tooFast);
    t.guests[0] = t.house.login(1);
    t.seen[0] = Seen();
    t.run(0.3);
    assert(t.isIn(0, "Anna") && t.seen[0].isWhole && t.seen[0].pieces.length >= pieces && t.seen[0].pieces.length <= pieces + 40);
}

unittest // Friends may look, nobody else may come, and only who is named may build. The owner undoes what a guest did, and sends them home
{
    auto t = Town(3);
    t.tell(1, VisitWorld("Anna"));
    assert(t.seen[1].refusals == [BuildRefused(0, BuildRefusal.notOpen)] && t.guests[1].area.map != 7);
    t.befriend(0, 1);
    t.tell(1, VisitWorld("anna"));                      // she is not there herself, and has never built
    assert(t.isIn(1, "Anna") && t.seen[1].begins.yours == WorldRight.visit);
    assert(t.wish(1, PlacePieces(0, [post(1)])) == BuildRefusal.noRight);
    t.tell(1, SetMood(2));
    t.run(0.3);
    t.tell(1, SetRights(WhoVisits.nobody));
    assert(t.seen[1].refusals.count!(one => one.why == BuildRefusal.noRight) == 3 && t.seen[1].mood == 1);
    t.tell(0, VisitWorld());
    t.tell(0, SetRights(WhoVisits.friends, false, [NamedRight("Carl", WorldRight.build)]));
    assert(t.seen[0].refusals[$ - 1].why == BuildRefusal.badName);     // no friend of hers
    t.tell(0, SetRights(WhoVisits.named, false, [NamedRight("bodil", WorldRight.build)]));
    assert(t.seen[1].rights.yours == WorldRight.build && !t.seen[1].rights.named.length && t.seen[0].rights.named == [NamedRight("Bodil", WorldRight.build)]);
    assert(!t.wish(1, PlacePieces(0, [post(1), post(2)])));
    assert(t.seen[0].pieces == t.seen[1].pieces && t.seen[0].steps[$ - 1].request == 0 && t.seen[0].steps[$ - 1].by == t.guests[1].area.you);
    assert(!t.wish(0, PlacePieces(0, [post(3)])));
    assert(t.wish(1, Undo(0, "Anna")) == BuildRefusal.noRight && t.wish(0, Undo(0, "Carl")) == BuildRefusal.badName);
    assert(!t.wish(0, Undo(0, "Bodil")) && t.seen[1].pieces == [3u: post(3)] && t.wish(1, Undo()) == BuildRefusal.nothing);
    assert(!t.wish(0, Undo()) && t.seen[1].pieces.length == 3);
    // no longer friends: home within a quarter of a second
    t.tell(0, Relate(Wish.part, "Bodil"));
    t.run(0.4);
    assert(t.guests[1].area.map != 7 && t.seen[1].refusals[$ - 1] == BuildRefused(0, BuildRefusal.notOpen) && t.isIn(0, "Anna"));
    // everybody home
    t.befriend(0, 2);
    t.tell(0, SetRights(WhoVisits.friends));
    t.tell(2, VisitWorld("Anna"));
    assert(t.isIn(2, "Anna"));
    t.run(0.5);
    t.tell(0, SetRights(WhoVisits.friends, true));
    assert(t.guests[2].area.map != 7 && t.isIn(0, "Anna"));
    t.run(0.5);
    t.tell(2, VisitWorld("Anna"));
    assert(t.isIn(2, "Anna"));
    t.run(0.5);
    t.tell(0, SetRights(WhoVisits.nobody));
    assert(t.guests[2].area.map != 7);
}

unittest // The red door, and the one on the island. Whoever comes out does not go back in at once
{
    auto t = Town(1);
    const village = t.guests[0].area.matchId;
    void stand(Vec3 where)
    {
        t.put(0, where);
        t.run(0.6);
    }
    stand(Vec3(19.5f, 0, 0));
    assert(t.isIn(0, "Anna") && t.isAt(0, Vec3(0, -20, 0)));
    stand(Vec3(0, -25, 0));
    assert(t.guests[0].area.matchId == village && t.isAt(0, Vec3(15, 0, 0)));
    stand(Vec3(19.5f, 0, 0));
    assert(t.isIn(0, "Anna"));
    // who falls from the island stands on it again
    stand(Vec3(40, 0, 0));
    assert(t.place(0).z < 0);
    t.run(3);
    assert(t.isAt(0, Vec3(0, -20, 0)), text(t.place(0)));
    // going from where one stands beside the door does not lead back through it
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.put(0, Vec3(3, 0, 0));
    t.run(0.5);
    t.tell(0, VisitWorld());
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(t.guests[0].area.matchId == village && t.isAt(0, Vec3(3, 0, 0)));
}

unittest // Something solid appears where one stands: on top of it. A post of 3 yards at the way in puts whoever comes beside it, 0.125 + 0.333 or a little more
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    assert(!t.wish(0, PlacePieces(0, [post(0, -20)])));
    t.run(0.5);
    const at = t.place(0);
    assert(abs(at.z) < 0.001f && abs(at.x) + abs(at.y + 20) >= 0.45f && abs(at.x) + abs(at.y + 20) < 1, text(at));
    t.tell(1, VisitWorld("Anna"));
    const other = t.place(1);
    assert(abs(other.x) + abs(other.y + 20) >= 0.45f && abs(length(other - at) - 1.5f) < 0.01f && abs(other.z) < 0.001f, text(at, other));      // and beside Anna
}

unittest // Whoever comes stands 1.5 yards beside whoever is at the way in, and the third on the other side: nobody in another body, 0.333 yards thick on each side
{
    auto t = Town(3);
    t.befriend(0, 1);
    t.befriend(0, 2);
    t.tell(0, VisitWorld());
    foreach (who; 1 .. 3)
        t.tell(who, VisitWorld("Anna"));
    float apart(size_t a, size_t b) { return length(t.place(a) - t.place(b)); }
    assert(abs(apart(0, 1) - 1.5f) < 0.01f && abs(apart(0, 2) - 1.5f) < 0.01f && abs(apart(1, 2) - 3) < 0.01f, text(t.place(0), t.place(1), t.place(2)));
    assert(abs(t.place(1).z) < 0.001f && abs(t.place(2).z) < 0.001f);
}

unittest // What is built close to the way in is never between it and whoever comes. The walls are 4 long and 0.25 through, and stand 0.75 from it: 0.292 is left beside a body
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    enum uint smallPlate = 4, largePlate = 5, wall = 6;         // their numbers in world_things
    Piece standing(uint thing, float x, float y, float degrees, float z = 0)
    {
        return Piece(thing, placingOf(Vec3(x, y, z), Quat.around(Vec3(0, 0, 1), degrees * PI / 180), 1), 0, true);
    }
    void comesTo(Vec3 where, const Piece[] built)
    {
        assert(!t.wish(0, PlacePieces(0, built.dup)));
        t.run(0.5);
        t.tell(1, VisitWorld("Anna"));
        assert(t.isIn(1, "Anna") && t.isAt(1, where), text(t.place(1), where));
        t.tell(1, LeaveArea(t.guests[1].area.matchId));
        t.run(0.5);
    }
    // one looks along y, so the right is along x. The first wall is there, and the left is free
    comesTo(Vec3(-1.5f, -20, 0), [standing(wall, 0.75f, -20, 90)]);
    // with one on the left too only the place behind is free, for the four askew are 1.06 to the side, in the walls
    comesTo(Vec3(0, -21.5f, 0), [standing(wall, -0.75f, -20, 90)]);
    // all around: at the way in itself, where the owner stands
    comesTo(Vec3(0, -20, 0), [standing(wall, 0, -19.25f, 0), standing(wall, 0, -20.75f, 0)]);
    // a plate of 2 yards under the way in, and a roof 3 yards up: beside it on the ground from the first moment. Whoever is alone stands on the plate, 0.25 high
    assert(!t.wish(0, RemovePieces(0, [1, 2, 3, 4])));
    comesTo(Vec3(1.5f, -20, 0), [standing(smallPlate, 0, -20, 0), standing(largePlate, 0, -20, 0, 3)]);
    void comesAgain(Vec3 where)
    {
        t.tell(0, LeaveArea(t.guests[0].area.matchId));
        t.run(0.5);
        t.tell(0, VisitWorld());
        assert(t.isIn(0, "Anna") && t.isAt(0, where), text(t.place(0), where));
    }
    comesAgain(Vec3(0, -20, 0.25f));
    // a roof of 4 yards so low that nobody can stand under it: 3 yards aside is the first room, on the ground and not up on the roof, for a guest and for the owner
    assert(!t.wish(0, RemovePieces(0, [5, 6])));
    comesTo(Vec3(3, -20, 0), [standing(largePlate, 0, -20, 0, 1.5f)]);
    comesAgain(Vec3(3, -20, 0));
}

unittest // 1500 pieces come in fifteen parts, one in each step, while others build. Whoever comes ends with the same, and those who were there wait for nothing
{
    auto t = Town(3);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    foreach (i; 0 .. 7)
        t.wish(0, PlacePieces(0, iota(0, 199).map!(j => post(j % 50, i)).array));
    t.wish(0, PlacePieces(0, iota(0, 102).map!(j => post(j % 50, 7)).array));
    assert(t.seen[0].pieces.length == 1495 && t.wish(0, PlacePieces(0, iota(0, 6).map!(j => post(j)).array)) == BuildRefusal.tooManyPieces);
    assert(!t.wish(0, PlacePieces(0, iota(0, 5).map!(j => post(j)).array)));
    t.run(1);
    t.guests[1].send(VisitWorld("Anna"));
    foreach (i; 0 .. 20)
    {
        // the first and the last pieces change and go while the parts are on their way
        if (i % 2)
            t.guests[0].send(ChangePieces(1000 + i, [NumberedPiece(i, post(i, 9)), NumberedPiece(1490 + i / 2, post(i, 8))]));
        else if (i)
            t.guests[0].send(RemovePieces(1000 + i, [i, 1400 + i]));
        t.house.run(1 / 60.0, &t.guests[0], &t.guests[1]);
    }
    t.run(0.3);
    assert(t.seen[1].isWhole && t.seen[1].parts == 15, text(t.seen[1].parts));
    assert(t.seen[1].pieces == t.seen[0].pieces && t.seen[0].pieces.length == 1500 - 18);
}

unittest // A dozen: the owner and 11 guests. The twelfth guest hears that it is full, and the owner always finds room
{
    auto t = Town(13);
    foreach (i; 1 .. 13)
        t.befriend(0, i);
    foreach (i; 1 .. 13)
        t.tell(i, VisitWorld("Anna"));
    assert(iota(1, 12).all!(i => t.isIn(i, "Anna")) && !t.isIn(12, "Anna") && t.seen[12].refusals[$ - 1].why == BuildRefusal.full);
    t.tell(0, VisitWorld());
    assert(t.isIn(0, "Anna") && t.guests[0].units.length == 12);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.tell(12, VisitWorld("Anna"));
    assert(!t.isIn(12, "Anna"));
    t.tell(1, LeaveArea(t.guests[1].area.matchId));
    t.tell(12, VisitWorld("Anna"));
    assert(t.isIn(12, "Anna"));
}

unittest // A lost line: they stand there for 60 s and are told everything again. After that they are at home
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, [post(4)]));
    foreach (stays; [true, false])
    {
        t.guests[0].send(Goodbye(GoodbyeReason.init));
        t.guests[0].link.flush();
        t.run(0.1);
        auto old = t.guests;
        t.guests = null;
        t.run(stays ? 30 : 70);
        t.guests = old;
        t.guests[0] = t.house.login(1);
        t.seen[0] = Seen();
        t.run(0.5);
        assert(t.isIn(0, "Anna") == stays);
        if (!stays)
            t.tell(0, VisitWorld());
        assert(t.isIn(0, "Anna") && t.seen[0].isWhole && t.seen[0].pieces == [1u: post(4)]);
        t.wish(0, PlacePieces(0, [post(5)]));
        t.wish(0, Undo());
    }
}

unittest // A match calls two out of a world. Afterwards they are in the village, where they stood, and the world is as they left it
{
    auto t = Town(2);
    t.befriend(0, 1);
    const village = t.guests[0].area.matchId;
    t.put(0, Vec3(3, 1, 0));
    t.tell(0, VisitWorld());
    t.tell(1, VisitWorld("Anna"));
    t.wish(0, PlacePieces(0, [post(4)]));
    t.tell(0, SeekMatch(true, 1, 1));
    t.tell(1, SeekMatch(true, 1, 1));
    t.run(0.5);
    assert(t.guests[0].area.mode && t.guests[1].area.mode);
    t.tell(0, PlacePieces(77, [post(1)]));              // there is nothing to build here
    assert(!t.seen[0].steps.canFind!(step => step.request == 77));
    t.tell(0, VisitWorld());
    assert(t.guests[0].area.mode && t.seen[0].refusals[$ - 1] == BuildRefused(0, BuildRefusal.noRight));     // it is their own, but not from here
    const other = cast(ushort)(3 - t.guests[0].area.you);
    for (uint i = 1; t.guests[0].match.phase != MatchPhase.over; i++)
    {
        assert(i < 300, "nobody falls");
        t.guests[0].send(CastSpell(i, spell("ice_lance"), other, t.guests[0].area.tick));
        t.run(1.6);
    }
    t.run(11);
    assert(t.guests[0].area.matchId == village && t.isAt(0, Vec3(3, 1, 0)), text(t.guests[0].area, t.place(0)));
    t.tell(0, VisitWorld());
    assert(t.seen[0].pieces == [1u: post(4)]);
}

unittest // Blueprints are kept by whoever saved them, come again in every world, and can be emptied
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, [post(10), post(12)]));
    t.tell(0, SaveBlueprint(2, " Two  posts ", [1, 2]));
    assert(t.seen[0].prints.length == 1 && t.seen[0].prints[0] == Blueprints(2, "Two posts", [post(-1), post(1)]), text(t.seen[0].prints));
    t.tell(1, VisitWorld("Anna"));
    t.tell(1, SaveBlueprint(1, "Hers", [1]));
    assert(t.seen[1].refusals[$ - 1].why == BuildRefusal.noRight);
    t.tell(1, VisitWorld());
    assert(t.isIn(1, "Bodil") && !t.seen[1].prints.length);
    t.tell(0, VisitWorld("Bodil"));
    t.run(0.3);
    assert(t.isIn(0, "Bodil") && t.seen[0].prints.length == 1);
    t.tell(0, VisitWorld());
    t.run(1);
    t.tell(0, SaveBlueprint(2, "", null));
    assert(t.seen[0].prints[$ - 1] == Blueprints(2));
}

unittest // Every change is asked to be saved 3 s after it at the latest, and at once when somebody leaves. Each time whole steps
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    size_t saves() { return t.house.records.asked.count!(one => one.kind == Request.Kind.world && one.world.kind == WorldAsk.Kind.keep); }
    t.run(5);
    assert(!saves);                                     // nothing was built
    t.wish(0, PlacePieces(0, [post(1), post(2), post(3)]));
    t.run(2.5);
    assert(!saves);
    t.wish(0, RemovePieces(0, [2]));
    t.run(0.6);
    assert(saves == 1);
    const kept = t.house.records.asked[$ - 1].world;
    assert(kept.pieces.map!(one => one.number).array == [1, 3] && kept.gone == [2] && kept.state.last == 3);
    t.wish(0, Undo());
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(saves == 2);
    t.run(5);
    assert(saves == 2);
}

unittest // The database does not answer: after 2 s nothing more can be built, so no more than 5 s can be lost. It answers again, and everything is saved
{
    auto t = Town(1);
    auto line = cast(Late) t.house.records;
    if (!line || lateness > 1 || fault)
        return;                                         // here the clock would wait for it
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, [post(1)]));
    line.gone = true;
    double built = 0;
    while (!t.wish(0, PlacePieces(0, [post(2)])))
        built += 0.1;
    assert(built > 4.5 && built < 5.2 && t.seen[0].refusals[$ - 1].why == BuildRefusal.cannotSave, text(built));
    auto pieces = t.seen[0].pieces.dup;
    line.gone = false;
    t.run(0.5);
    assert(!t.wish(0, Undo()) && !t.wish(0, Redo()));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(65);
    t.tell(0, VisitWorld());
    assert(t.seen[0].pieces == pieces);
}

unittest // There is no ring in a world, so a challenge comes to nothing. A party stays together wherever its people are
{
    auto t = Town(2);
    t.befriend(0, 1);
    t.tell(0, VisitWorld());
    t.tell(1, VisitWorld("Anna"));
    t.tell(0, Challenge("Bodil"));
    assert(t.guests[0].notices[$ - 1].result == SocialResult.noRing && !t.guests[1].questions.length, text(t.guests[0].notices));
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    assert(t.guests[0].party.members.length == t.guests[1].party.members.length && t.guests[0].party.members.length);
    t.tell(1, LeaveArea(t.guests[1].area.matchId));
    assert(t.guests[1].area.map != 7 && t.isIn(0, "Anna") && t.guests[0].party.members.length == t.guests[1].party.members.length);
}

unittest // The server ends: what was built just before is asked to be saved within the 0.2 s in which it still says goodbye
{
    auto t = Town(1);
    t.tell(0, VisitWorld());
    t.wish(0, PlacePieces(0, [post(1), post(2)]));
    t.house.gate.close();
    t.house.run(0.1);
    const kept = t.house.records.asked[$ - 1];
    assert(kept.kind == Request.Kind.world && kept.world.kind == WorldAsk.Kind.keep && kept.world.pieces.length == 2);
}
