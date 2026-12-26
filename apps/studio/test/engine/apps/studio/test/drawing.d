/// Building with ink on the real rows, in a world without a server and on one that answers: with the mouse as a hand moves it.
module engine.apps.studio.test.drawing;

import engine.assets.content : Content;
import engine.client.builder.drawing : Drawing, Draws;
import engine.client.builder.handles : View;
import engine.client.builder.picking : Room;
import engine.client.builder.rows : BuildRows;
import engine.client.builder.served : BuildWish, ServedSite;
import engine.client.builder.site : AloneSite, Site;
import engine.client.builder.tool : Tool;
import engine.client.worldnews : WorldNews;
import engine.core.math : length, Quat, Vec2, Vec3;
import engine.core.placing : NumberedPiece, Piece, placingOf, positionOf, scaleOf;
import engine.game.mapdata : buildCollision, MapTables;
import engine.protocol.worlds;
import engine.scene.frame : Camera;
import std.algorithm : canFind, count, countUntil, filter, map, sort;
import std.array : array;
import std.conv : text;
import std.math : abs, PI, tan;
import std.sumtype : match;

private struct Desk
{
    BuildRows rows;
    string[] names;
    Site site;
    Tool tool;
    Drawing drawing;
    View view;

    static Desk open(Site delegate(const BuildRows) made = null, float height = 60)
    {
        const place = Content.named("../..", "free").at("inner_world");
        Desk desk = {rows: place.load!BuildRows, names: place.namesIn("world_things").dup};
        desk.site = made ? made(desk.rows) : new AloneSite(desk.rows.world);
        const room = new Room(desk.rows.world);
        const ground = buildCollision(place.load!MapTables);
        desk.tool = new Tool(desk.site, room, desk.rows.rules[0], ground);
        desk.drawing = new Drawing(desk.tool, desk.rows, room, ground);
        desk.view = View(Camera(Vec3(0, -1, height), PI / 2, -1.5f), Vec2(3440, 1440));      // from above
        return desk;
    }

    uint thing(string name) const { return cast(uint) names.countUntil(name) + 1; }

    size_t many(string name) { return site.pieces.count!(one => one.piece.thing == thing(name)); }

    Vec2 seen(Vec3 at) const
    {
        Vec2 place;
        assert(view.see(at, place));
        return place;
    }

    void take(string name, Draws draws = Draws.line)
    {
        drawing.choose(draws);
        assert(drawing.picks(thing(name)) == (draws == Draws.line));
    }

    /// Half a yard in each picture, as a quick hand.
    void pull(const Vec3[] by, bool lets = true)
    {
        assert(drawing.press(view, seen(by[0])));
        foreach (i; 1 .. by.length)
        {
            const steps = 1 + cast(int)(length(by[i] - by[i - 1]) / 0.5f);
            foreach (step; 1 .. steps + 1)
                drawing.point(view, seen(by[i - 1] + (by[i] - by[i - 1]) * (step / float(steps))));
        }
        if (lets)
            drawing.release();
    }

    void hear()
    {
        const news = site.take();
        tool.follow(news);
        drawing.follow(news);
    }
}

unittest // 13 yards on the grid: three walls and four posts are pale and nothing stands. The hand lets go: seven stand and are chosen, and one step back takes all of them
{
    auto desk = Desk.open;
    desk.take("wall");
    desk.pull([Vec3(-6, 0, 0), Vec3(7, 0.2f, 0)], false);
    size_t things, joints;
    assert(!desk.site.pieces.length && desk.drawing.pale.length == 7);
    assert(desk.drawing.note(things, joints) == "walls" && things == 3 && joints == 4);
    desk.drawing.release();
    desk.hear();
    assert(desk.site.pieces.length == 7 && desk.tool.chosen.length == 7 && !desk.drawing.pale.length && !desk.drawing.holds);
    assert(length(positionOf(desk.site.pieces[1].piece.placing) - Vec3(-4, 0, 0)) < 0.02f, text(desk.site.pieces[1]));
    // A post is 3 yards high, and stands a tenth over the wall of 3
    assert(desk.site.pieces[0].piece.thing == desk.thing("post") && desk.site.pieces[0].piece.placing.size == 110);
    desk.site.undo();
    assert(!desk.site.pieces.length);
    desk.site.redo();
    assert(desk.site.pieces.length == 7);
}

unittest // Shorter than one wall: nothing. A click: nothing. Escape while one draws: nothing, then back to one thing at a time, and a third one is not ours
{
    auto desk = Desk.open;
    desk.take("wall");
    desk.pull([Vec3(0, 0, 0), Vec3(3.6f, 0, 0)]);
    desk.pull([Vec3(0, 0, 0)]);
    assert(!desk.site.pieces.length && !desk.drawing.holds);
    desk.pull([Vec3(0, 0, 0), Vec3(9, 0, 0)], false);
    assert(desk.drawing.pale.length == 5 && desk.drawing.drop() && !desk.drawing.pale.length && desk.drawing.draws == Draws.line);
    desk.drawing.release();
    assert(!desk.site.pieces.length && desk.drawing.drop() && desk.drawing.draws == Draws.place && !desk.drawing.drop());
}

unittest // The wheel while one draws lanterns, which stand 5 yards apart on 21: 0, 5, 10, 15, 20. Four steps closer, 4 yards: six. It is kept for the next stroke
{
    auto desk = Desk.open;
    desk.take("stone_lantern");
    desk.pull([Vec3(-10, 0, 0), Vec3(11, 0, 0)], false);
    assert(desk.drawing.holds && desk.drawing.pale.length == 5);
    desk.drawing.turn(4, false);
    assert(desk.drawing.pale.length == 6);
    desk.drawing.release();
    desk.pull([Vec3(-10, 5, 0), Vec3(11, 5, 0)]);
    assert(desk.many("stone_lantern") == 12);
    // Walls come no closer than edge to edge, and one step wider there are no posts
    desk.take("wall");
    desk.pull([Vec3(-10, 10, 0), Vec3(3, 10, 0)], false);
    desk.drawing.turn(3, false);
    assert(desk.drawing.pale.length == 7);
    desk.drawing.turn(-1, false);
    assert(desk.drawing.pale.length == 4);      // from middle to middle: 0, 4.25, 8.5, 12.75
    // Grass is 1.25 long and stands 1.5 apart. Three steps closer it overlaps, 0.75 apart: on 9 yards 13, and not a chain of 8
    desk.drawing.stop();
    desk.take("grass");
    desk.pull([Vec3(-4, -4, 0), Vec3(5, -4, 0)], false);
    assert(desk.drawing.pale.length == 7);
    desk.drawing.turn(3, false);
    assert(desk.drawing.pale.length == 13);
}

unittest // The world has room for 5 more: two walls and three posts, and the note says why
{
    auto desk = Desk.open;
    const most = desk.rows.rules[0].pieces;
    foreach (i; 0 .. (most - 5) / 100 + 1)
    {
        Piece[] group;
        foreach (k; 0 .. i < (most - 5) / 100 ? 100 : (most - 5) % 100)
            group ~= Piece(desk.thing("grass"), placingOf(Vec3(k % 10 - 100f, 60 + i * 2 + k / 10, 30), Quat.init, 1), solid: false);
        if (group.length)
            desk.site.place(group);
    }
    assert(desk.site.pieces.length == most - 5, text(desk.site.pieces.length, " ", desk.site.take().refused));
    desk.take("wall");
    desk.pull([Vec3(-14, 0, 0), Vec3(14, 0, 0)], false);
    size_t things, joints;
    assert(desk.drawing.note(things, joints) == "full" && things == 2 && joints == 3);
    desk.drawing.release();
    assert(desk.site.pieces.length == most);
}

unittest // Painting away: trees and a row of walls stand side by side. Begun on a tree the brush takes only what belongs to nature, all of it one step back
{
    auto desk = Desk.open;
    desk.take("tree");
    desk.pull([Vec3(-12, 3, 0), Vec3(12.5f, 3, 0)]);            // every 6 yards: five
    desk.take("wall");
    desk.pull([Vec3(-12, 0, 0), Vec3(12.5f, 0, 0)]);
    const walls = desk.many("wall");
    assert(desk.many("tree") == 5 && walls == 6);
    desk.drawing.choose(Draws.erase);
    desk.pull([Vec3(-12, 3, 1), Vec3(1, 3, 0)], false);
    // The brush reaches 2 beyond 1, and the crown of the fourth begins at 6 - 2.5 = 3.5
    assert(desk.site.pieces.filter!(one => desk.drawing.goes(one.number)).array.length == 3, text(desk.site.pieces.length));
    assert(desk.many("tree") == 5);
    desk.drawing.release();
    assert(desk.many("tree") == 2 && desk.many("wall") == walls);
    desk.site.undo();
    assert(desk.many("tree") == 5);
    // Begun beside everything it takes nothing
    desk.pull([Vec3(-12, -8, 0), Vec3(12, 3, 0)]);
    assert(desk.many("tree") == 5 && desk.many("wall") == walls);
}

unittest // Five rows of walls, 3 yards apart, looked at from 15 yards before them. A click takes the one wall under it wherever it is hit, also with a hand that trembles by 5 pixels
{
    foreach (pitch; [-0.35f, -0.2f])
        foreach (high; [0.3f, 1.5f, 2.7f])
        {
            auto desk = Desk.open;
            Piece[] all;
            foreach (row; 0 .. 5)
                foreach (i; -2 .. 3)
                    all ~= Piece(desk.thing("wall"), placingOf(Vec3(i * 4, row * 3, 0), Quat.init, 1));
            const numbers = desk.site.place(all);
            desk.view = View(Camera(Vec3(0.3f, -15, 1.5f + 15 * tan(-pitch)), PI / 2, pitch), Vec2(3440, 1440));
            desk.drawing.choose(Draws.erase);
            const at = desk.seen(Vec3(0.3f, -0.125f, high));
            assert(desk.drawing.press(desk.view, at));
            desk.drawing.point(desk.view, at);
            desk.drawing.point(desk.view, at + Vec2(3, 2));
            assert(desk.drawing.goes(numbers[2]));
            desk.drawing.release();
            assert(desk.site.pieces.length == 24 && !desk.site.pieces.canFind!(one => one.number == numbers[2]), text(pitch, " ", high, " ", desk.site.pieces.length));
            desk.site.undo();
            // Along the whole first row: all five of it, and nothing of the next, which one sees over it
            desk.pull([Vec3(-9, -0.125f, high), Vec3(9, -0.125f, high)]);
            assert(desk.site.pieces.length == 20 && !desk.site.pieces.canFind!(one => numbers[0 .. 5].canFind(one.number)), text(pitch, " ", high, " ", desk.site.pieces.length));
            desk.site.undo();
            assert(desk.site.pieces.length == 25);
        }
}

unittest // Two storeys of the real things: plates at 0 and 3, walls at 0.25 and 3.25. Painting along the walls below takes these three, no floor, no ceiling and nothing above
{
    foreach (begins; [0.25f, 0])            // walls that stand on the plates, and walls beside them on the ground, whose tops just touch the ceiling
    {
        auto desk = Desk.open;
        Piece[] all;
        foreach (i; -1 .. 2)
            all ~= [Piece(desk.thing("wall"), placingOf(Vec3(i * 4, 0, begins), Quat.init, 1)), Piece(desk.thing("large_plate"), placingOf(Vec3(i * 4, 2, 0), Quat.init, 1)),
                Piece(desk.thing("large_plate"), placingOf(Vec3(i * 4, 2, 3), Quat.init, 1)), Piece(desk.thing("wall"), placingOf(Vec3(i * 4, 0, 3.25f), Quat.init, 1))];
        const numbers = desk.site.place(all);
        desk.view = View(Camera(Vec3(0, -14, 7), PI / 2, -0.3f), Vec2(3440, 1440));
        desk.drawing.choose(Draws.erase);
        desk.pull([Vec3(-5, -0.125f, 1.5f), Vec3(5, -0.125f, 2.8f)], false);
        foreach (i, number; numbers)
            assert(desk.drawing.goes(number) == (i % 4 == 0), text(begins, " ", i));
        desk.drawing.drop();
        // Above, from the ceiling plate that one points at: it goes, and the walls below stay
        desk.view = View(Camera(Vec3(0, 14, 12), -PI / 2, -0.6f), Vec2(3440, 1440));
        desk.pull([Vec3(0, 2, 3.25f)]);
        assert(desk.site.pieces.length == 11 && !desk.site.pieces.canFind!(one => one.number == numbers[6]));
    }
}

private Desk served(BuildWish[]* sent, WorldRight right)
{
    auto desk = Desk.open((rows) => new ServedSite((wish) { *sent ~= wish; }));
    auto site = cast(ServedSite) desk.site;
    site.hear(WorldNews(WorldBegins(1, "Bo", right, 1, 2, 1500)));
    site.hear(WorldNews(WorldPieces(true, null)));
    desk.hear();
    return desk;
}

private const(Piece)[] piecesIn(BuildWish wish) { return wish.match!((PlacePieces m) => m.pieces, _ => null); }

unittest // A guest draws, and the server refuses it. The ink stays with what is pale. A click sends it again, with the wider spacing
{
    BuildWish[] sent;
    auto desk = served(&sent, WorldRight.build);
    auto site = cast(ServedSite) desk.site;
    desk.take("stone_lantern");
    desk.pull([Vec3(-10, 0, 0), Vec3(11, 0, 0)]);
    assert(sent.length == 1 && piecesIn(sent[0]).length == 5 && desk.site.pieces.length == 5 && !desk.drawing.holds);
    site.hear(WorldNews(BuildRefused(1, BuildRefusal.tooMuchSolid)));
    desk.hear();
    assert(!desk.site.pieces.length && desk.drawing.holds && desk.drawing.pale.length == 5);
    desk.drawing.turn(-20, false);              // 10 yards apart
    assert(desk.drawing.pale.length == 3);
    desk.pull([Vec3(3, 3, 0)]);
    assert(sent.length == 2 && piecesIn(sent[1]).length == 3 && !desk.drawing.holds);
    site.hear(WorldNews(PiecesChanged(1, 1, 2, [NumberedPiece(1, piecesIn(sent[1])[0]), NumberedPiece(2, piecesIn(sent[1])[1]), NumberedPiece(3, piecesIn(sent[1])[2])])));
    desk.hear();
    assert(desk.tool.chosen == [1, 2, 3] && !desk.drawing.holds);
    // Something else that is refused later is not this stroke
    site.hear(WorldNews(BuildRefused(7, BuildRefusal.tooFast)));
    desk.hear();
    assert(!desk.drawing.holds);
    // Whoever may only look draws nothing
    auto other = served(&sent, WorldRight.visit);
    other.take("wall");
    assert(!other.drawing.press(other.view, other.seen(Vec3(0, 0, 0))));
}

unittest // Two draw at once. The other's stroke comes first, and rises here too. Mine stands beside it, and mine alone is chosen
{
    BuildWish[] sent;
    auto desk = served(&sent, WorldRight.own);
    auto site = cast(ServedSite) desk.site;
    desk.take("wall");
    desk.pull([Vec3(-6, 0, 0), Vec3(7, 0, 0)], false);
    const lamp = Piece(desk.thing("stone_lantern"));
    site.hear(WorldNews(PiecesChanged(1, 9, 0, [NumberedPiece(1, lamp), NumberedPiece(2, lamp)])));
    const theirs = site.take();
    assert(theirs.rises == [1, 2]);
    desk.drawing.follow(theirs);
    assert(desk.drawing.pale.length == 7);
    desk.drawing.release();
    const mine = piecesIn(sent[0]);
    NumberedPiece[] answer;
    foreach (i, one; mine)
        answer ~= NumberedPiece(cast(uint) i + 3, one);
    assert(site.take().rises.length == 7);
    site.hear(WorldNews(PiecesChanged(2, 1, 1, answer)));
    const news = site.take();
    assert(!news.rises.length);                 // it has risen already
    desk.tool.follow(news);
    desk.drawing.follow(news);
    assert(desk.site.pieces.length == 9 && desk.tool.chosen == [3, 4, 5, 6, 7, 8, 9], text(desk.tool.chosen));
}
