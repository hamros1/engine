/// Building with mouse and keys on the real rows, in a world without a server.
module engine.apps.studio.test.buildtool;

import engine.assets.content : Content;
import engine.client.builder.handles : Mode, View;
import engine.client.builder.picking : Room;
import engine.client.builder.rows : Act, BuildRows;
import engine.client.builder.served : BuildWish, ServedSite;
import engine.client.builder.site : AloneSite;
import engine.client.builder.tool : Number, Tool;
import engine.core.input : Key;
import engine.client.worldnews : WorldNews;
import engine.core.math : Quat, Vec2, Vec3;
import engine.core.placing : NumberedPiece, Piece, placingOf, positionOf;
import engine.game.mapdata : buildCollision, MapTables;
import engine.protocol.worlds;
import engine.scene.frame : Camera;
import std.algorithm : countUntil;
import std.conv : text;
import std.math : abs, PI;

private struct Island
{
    BuildRows rows;
    string[] names;
    AloneSite site;
    Tool tool;
    View view;

    static Island open()
    {
        const place = Content.named("../..", "free").at("inner_world");
        Island island = {rows: place.load!BuildRows, names: place.namesIn("world_things").dup};
        island.site = new AloneSite(island.rows.world);
        island.tool = new Tool(island.site, new Room(island.rows.world), island.rows.rules[0], buildCollision(place.load!MapTables));
        island.view = View(Camera(Vec3(0, -14, 9), PI / 2, -0.55f), Vec2(1600, 900));     // from the south, a little down
        return island;
    }

    uint thing(string name) const { return cast(uint) names.countUntil(name) + 1; }

    Vec2 seen(Vec3 at) const
    {
        Vec2 place;
        assert(view.see(at, place));
        return place;
    }

    /// More: with something in the hand another one stays there.
    void click(Vec3 at, bool more = false)
    {
        tool.press(view, seen(at), more);
        tool.release(view, seen(at));
    }

    void drag(Vec2 from, Vec2 to)
    {
        tool.press(view, from, false);
        foreach (i; 1 .. 11)
            tool.point(view, from + (to - from) * (i / 10.0f));
        tool.release(view, to);
    }
}

private bool isAt(Vec3 a, Vec3 b) { return abs(a.x - b.x) < 0.006f && abs(a.y - b.y) < 0.006f && abs(a.z - b.z) < 0.006f; }

unittest // A wall, 4 by a quarter, put down at 1.1, 0.3. Its low sides, at -0.9 and 0.175, go to -1 and 0.25: its middle to 1, 0.375. A chest on it stands at its height, 3
{
    auto island = Island.open;
    island.tool.take(island.thing("wall"));
    island.click(Vec3(1.1f, 0.3f, 0));
    assert(island.site.pieces.length == 1 && isAt(positionOf(island.site.pieces[0].piece.placing), Vec3(1, 0.375f, 0)), text(island.site.pieces));
    assert(!island.tool.holds && island.tool.chosen == [1]);        // one can go on with it
    island.tool.take(island.thing("small_plate"));
    island.click(Vec3(1, 0.375f, 3));
    assert(abs(positionOf(island.site.pieces[1].piece.placing).z - 3) < 0.006f, text(island.site.pieces[1]));
}

unittest // Pointing low on the side of a wall, the next one stands on the same floor, against it. High on it, it hangs there
{
    auto island = Island.open;
    island.tool.take(island.thing("wall"));
    island.click(Vec3(0, 0.125f, 0), true);
    assert(island.tool.holds);
    const face = positionOf(island.site.pieces[0].piece.placing).y - 0.125f;
    island.click(Vec3(0.5f, face, 1), true);
    island.click(Vec3(-1, face - 0.25f, 2.1f));
    const low = positionOf(island.site.pieces[1].piece.placing), high = positionOf(island.site.pieces[2].piece.placing);
    assert(low.z == 0 && abs(low.y - (face - 0.125f)) < 0.006f, text(low));
    assert(abs(high.z - 2) < 0.006f, text(high));
}

unittest // The arrow along x: 1.6 yards by the mouse are 1.5 on the grid, and it is one step to undo
{
    auto island = Island.open;
    island.tool.take(island.thing("small_plate"));
    island.click(Vec3(0, 0, 0));
    island.tool.drop();
    island.click(Vec3(0, 0, 0.25f));
    assert(island.tool.chosen.length == 1);
    const handles = island.tool.handles;
    const grip = handles.middle + Vec3(handles.reach(island.view) * 0.6f, 0, 0);
    island.drag(island.seen(grip), island.seen(grip + Vec3(1.6f, 0, 0)));
    assert(isAt(positionOf(island.site.pieces[0].piece.placing), Vec3(1.5f, 0, 0)), text(island.site.pieces[0]));
    island.site.undo();
    assert(isAt(positionOf(island.site.pieces[0].piece.placing), Vec3(0, 0, 0)));
    island.site.redo();
    assert(isAt(positionOf(island.site.pieces[0].piece.placing), Vec3(1.5f, 0, 0)));
}

unittest // What is typed is what it has, also when it is off the grid. No piece grows beyond ten times its size
{
    auto island = Island.open;
    island.tool.take(island.thing("tree"));
    island.click(Vec3(2, 3, 0));
    island.tool.drop();
    island.tool.choose([1]);
    foreach (which, value; [Number.x: 1.13f, Number.z: 0.4f, Number.turnZ: 37.0f, Number.turnX: 10.0f, Number.size: 140.0f])
    {
        island.tool.type(which, value);
        assert(abs(island.tool.number(which) - value) < 0.02f, text(which, " ", island.tool.number(which)));
    }
    assert(abs(island.tool.number(Number.turnZ) - 37) < 0.02f);
    island.tool.type(Number.size, 99_999);
    assert(island.tool.number(Number.size) == 1000);
}

unittest // Two at once: a frame over both, a copy put beside, a colour for all, and all gone. Each is one step
{
    auto island = Island.open;
    foreach (x; [-3, 3])
    {
        island.tool.take(island.thing("pillar"));
        island.click(Vec3(x, 2, 0));
        island.tool.drop();
    }
    island.drag(Vec2(20, 20), Vec2(1580, 880));
    assert(island.tool.chosen.length == 2);
    island.tool.paint(9);
    island.tool.copy();
    island.click(Vec3(0, -3, 0));
    assert(island.site.pieces.length == 4 && island.site.pieces[3].piece.colour == 9);
    const apart = positionOf(island.site.pieces[3].piece.placing) - positionOf(island.site.pieces[2].piece.placing);
    assert(isAt(apart, positionOf(island.site.pieces[1].piece.placing) - positionOf(island.site.pieces[0].piece.placing)));
    island.tool.drop();
    island.tool.choose([1, 2, 3, 4]);
    island.tool.remove();
    assert(!island.site.pieces.length && !island.tool.chosen.length);
    island.site.undo();
    island.site.undo();
    assert(island.site.pieces.length == 2 && island.site.pieces[0].piece.colour == 9);
}

unittest // Somebody else paints the plate that one is dragging, and removes the other. The drag goes on, and what is sent has their colour
{
    BuildWish[] sent;
    auto site = new ServedSite((wish) { sent ~= wish; });
    auto island = Island.open;
    site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.build, 1, 2, 1000)));
    const plate = Piece(island.thing("small_plate"), placingOf(Vec3(0, 0, 0), Quat.init, 1)), beside = Piece(island.thing("small_plate"), placingOf(Vec3(4, 0, 0), Quat.init, 1));
    site.hear(WorldNews(WorldPieces(true, [NumberedPiece(1, plate), NumberedPiece(2, beside)])));
    auto tool = island.tool = new Tool(site, new Room(island.rows.world), island.rows.rules[0], buildCollision(Content.named("../..", "free").at("inner_world").load!MapTables));
    tool.follow(site.take());
    tool.choose([1, 2]);
    const grip = tool.handles.middle + Vec3(tool.handles.reach(island.view) * 0.6f, 0, 0);
    tool.press(island.view, island.seen(grip), false);
    tool.point(island.view, island.seen(grip + Vec3(1.1f, 0, 0)));
    Piece painted = plate;
    painted.colour = 7;
    site.hear(WorldNews(PiecesChanged(2, 9, 0, [NumberedPiece(1, painted)], [2])));
    tool.follow(site.take());
    assert(tool.drags && tool.pieces.length == 1 && tool.pieces[0].piece.colour == 7 && isAt(positionOf(tool.pieces[0].piece.placing), Vec3(1, 0, 0)), text(tool.pieces));
    tool.release(island.view, island.seen(grip + Vec3(2.1f, 0, 0)));
    painted.placing = placingOf(Vec3(2, 0, 0), Quat.init, 1);
    assert(sent == [BuildWish(ChangePieces(1, [NumberedPiece(1, painted)]))], text(sent));
}

unittest // Every key of the tool is read on the screen, and none is used twice
{
    const rows = Island.open.rows;
    bool[Act.max + 1] known;
    foreach (i, ref row; rows.keys)
    {
        assert(i || row.title.length);
        assert((row.key == Key.none) == (row.mouse.length > 0));
        if (row.key == Key.none)
            continue;
        known[row.does] = true;
        foreach (ref other; rows.keys[i + 1 .. $])
            assert(other.key != row.key || other.control != row.control, text(row.key));
    }
    foreach (act, one; known)
        assert(one, text(cast(Act) act));
}
