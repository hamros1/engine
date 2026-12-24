/// Names on a wall in the world: a board of dark wood with who was the first. It is drawn over the picture where the wall stands, as large as if it hung there,
/// and only for whoever is near. All ours.
module engine.client.winnerwall;

import engine.client.ink;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : WallView;
import std.string : toUpper;

package void drawWall(ref FlatVertex[] paint, const WallView view, const Mat4 projection, Vec2 window)
{
    enum float head = 0.62f, perLine = 0.66f, foot = 0.22f, wide = 4.4f;         // yards
    enum Vec4 wood = Vec4(0.13f, 0.08f, 0.09f, 0.94f), edge = Vec4(0.45f, 0.08f, 0.10f, 1), gold = Vec4(1, 0.80f, 0.34f, 1), quiet = Vec4(0.66f, 0.60f, 0.64f, 1);
    if (!view.title.length)
        return;
    Vec2 seen(Vec3 at, out bool there)
    {
        const point = projection * Vec4(at.x, at.y, at.z, 1);
        there = point.w > 1;
        return there ? Vec2((point.x / point.w + 1) / 2 * window.x, (1 - point.y / point.w) / 2 * window.y) : Vec2(0, 0);
    }
    bool here, above;
    const middle = seen(view.at, here), up = seen(view.at + Vec3(0, 0, 1), above);
    if (!here || !above)
        return;
    const yard = middle.y - up.y, high = head + perLine * view.lines.length + foot;
    if (yard < 14)
        return;                             // too far away to be read
    const top = middle - Vec2(0, high / 2 * yard);
    const board = Vec4(top.x - wide / 2 * yard, top.y, top.x + wide / 2 * yard, top.y + high * yard);
    Strip(board, 0, 0.02f * yard, 97).draw(paint, black, 0, 1, 0.06f * yard);
    Strip(board, 0, 0.02f * yard, 97).draw(paint, wood);
    foreach (side; [-1, 1])                 // the two posts
        stroke(paint, Vec2(top.x + side * wide / 2 * yard, board.y - 0.16f * yard), Vec2(top.x + side * wide / 2 * yard, board.w + 0.16f * yard), 0.13f * yard, edge, 1);
    write(paint, view.title.toUpper, top + Vec2(0, 0.33f * yard), 0.23f * yard, 0, paper, 31);
    foreach (i, ref line; view.lines)
    {
        const y = (head + perLine * i) * yard;
        write(paint, line.what, top + Vec2(0, y + 0.13f * yard), 0.13f * yard, 0, quiet, 41 + cast(uint) i);
        write(paint, line.who, top + Vec2(0, y + 0.38f * yard), 0.20f * yard, 0, line.empty ? quiet : gold, 61 + cast(uint) i);
    }
}

unittest // the view is 90 degrees from corner to corner, so 0.770 high: at 10 yards a yard is 450 / (10 * tan 0.385) = 111 pixels, and board and posts are 4.53 of them wide
{
    import engine.scene.frame : Camera;
    import std.algorithm : maxElement, minElement, map;
    import std.math : abs;

    const projection = Camera(Vec3(0, 0, 0)).projection(16 / 9.0f);
    WallView view = {at: Vec3(10, 0, 0), title: "I", lines: [WallView.Line("I", "I")]};
    FlatVertex[] all;
    drawWall(all, view, projection, Vec2(1600, 900));
    const wide = all.map!(one => one.place.x).maxElement - all.map!(one => one.place.x).minElement;
    assert(abs(wide - 503) < 14);
    all = null;
    view.at = Vec3(100, 0, 0);          // 11 pixels: nobody reads that
    drawWall(all, view, projection, Vec2(1600, 900));
    assert(!all.length);
}
