/// Two players in a world that one of them builds, as their windows see it, over a good line and a bad one.
module engine.apps.studio.test.worldsonline;

import engine.apps.studio.test.errands : everyBody;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : Yard;
import engine.core.math : length, Quat, Vec3;
import engine.core.placing : NumberedPiece, Piece, placingOf, positionOf;
import engine.game.defs : ClassId;
import engine.protocol.social : Relate, Wish;
import engine.protocol.worlds;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

private Piece wallAt(float x, float y)
{
    return Piece(6, placingOf(Vec3(x, y, 0), Quat.init, 1), 0, true);
}

unittest
{
    auto bodies = everyBody;
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", bodies, yard: Yard.gated);
        auto one = pair.connections[0], other = pair.connections[1];
        auto mine = one.worlds.site, theirs = other.worlds.site;
        pair.run(60);
        assert(!one.worlds.isThere && !mine.mayBuild);
        const village = one.client.world.area.matchId;

        // By the word in the chat, which is VisitWorld. The menu knows the way back
        one.send(VisitWorld());
        pair.run(90);
        assert(one.worlds.isThere && mine.owns && mine.world.owner == "First" && !mine.pieces.length, text(one.client.world.area));
        assert(pair.windows[0].display.menu.mayGoHome && !pair.windows[1].display.menu.mayGoHome);
        assert(length(one.client.world.own.shown - Vec3(0, -20, 0)) < 0.1f, text(one.client.world.own.shown));

        // Nothing stands there: they are told how one begins, until something does. A guest is told nothing
        auto view = &pair.windows[0].screen.goals;
        assert(view.isBare && !pair.windows[1].screen.goals.isBare);

        // Seen at once, and called by the server's number later. While it has none it cannot be changed
        const fresh = mine.place([wallAt(0, 0), wallAt(4, 0)]);
        assert(mine.pieces.length == 2 && fresh[0] > 0xFFFE_0000);
        pair.run(60);
        assert(mine.pieces.map!(piece => piece.number).array == [1, 2] && !pair.windows[0].screen.goals.isBare);
        const news = mine.take();
        assert(news.renumbered == [[fresh[0], 1], [fresh[1], 2]] && !news.refused.length);
        mine.change([NumberedPiece(2, wallAt(4, 3))]);
        assert(positionOf(mine.pieces[1].piece.placing).y == 3);
        pair.run(60);
        mine.undo();
        pair.run(60);
        assert(positionOf(mine.pieces[1].piece.placing).y == 0);
        mine.redo();
        pair.run(60);
        assert(positionOf(mine.pieces[1].piece.placing).y == 3);

        // Outside of the space, 200 yards away: it is seen, and taken back
        mine.take();
        mine.place([wallAt(200, 0)]);
        assert(mine.pieces.length == 3);
        pair.run(60);
        assert(mine.pieces.length == 2 && mine.take().refused == [BuildRefusal.outside]);

        // A friend comes, sees it, and may only look
        one.send(Relate(Wish.ask, "Second"));
        other.send(Relate(Wish.ask, "First"));
        pair.run(60);
        other.send(VisitWorld("First"));
        pair.run(90);
        assert(other.worlds.isThere && !theirs.mayBuild && !theirs.owns && theirs.pieces == mine.pieces, text(theirs.world, theirs.pieces));
        mine.setMood(3);
        pair.run(60);
        assert(mine.mood == 3 && theirs.mood == 3);

        // Until the owner lets them build
        mine.setRights(SetRights(WhoVisits.friends, false, [NamedRight("Second", WorldRight.build)]));
        pair.run(60);
        assert(theirs.mayBuild && !theirs.owns && mine.rights.named == [NamedRight("Second", WorldRight.build)]);
        theirs.place([wallAt(-4, 0)]);
        assert(mine.pieces.length == 2);
        pair.run(60);
        assert(mine.pieces.length == 3 && theirs.pieces == mine.pieces);

        // 30 at once are more than 20 a second. What was refused is gone, and both see the same
        theirs.take();
        foreach (i; 0 .. 30)
            theirs.place([wallAt(-20 + i, 10)]);
        assert(theirs.pieces.length == 33);
        pair.run(90);
        const refused = theirs.take().refused;
        assert(refused.length >= 5 && refused.canFind(BuildRefusal.tooFast) && theirs.pieces.length == 33 - refused.length && theirs.pieces == mine.pieces, text(refused, theirs.pieces.length));

        // A blueprint of the first two is kept, and one comes home by the menu
        mine.makeRoom(20);
        mine.keep(4, "Corner", [1, 2]);
        pair.run(60);
        assert(mine.blueprints[4].name == "Corner" && mine.blueprints[4].pieces.length == 2);
        pair.windows[0].display.menu.goesHome = true;
        pair.run(90);
        assert(!one.worlds.isThere && one.client.world.area.matchId == village && !mine.mayBuild, text(one.client.world.area));
        assert(!pair.windows[0].display.menu.mayGoHome && !pair.windows[0].display.menu.goesHome);

        // And back: all of it is there
        one.send(VisitWorld());
        pair.run(90);
        assert(one.worlds.isThere && mine.owns && mine.mood == 3 && mine.pieces == theirs.pieces);
    }
}
