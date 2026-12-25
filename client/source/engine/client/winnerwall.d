/// Names on a wall in the world: a board of dark wood with who was the first. It stands in the world, so whoever is before it hides it, and it is only there for
/// whoever is near. All ours.
module engine.client.winnerwall;

import engine.client.ink;
import engine.client.view.painted : perYard, stand;
import engine.core.math : dot, Vec2, Vec3, Vec4;
import engine.scene.effects : EffectVertex;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : WallView;
import std.math : cos, sin;
import std.string : toUpper;

/// From: the eye that sees it. From behind there is only wood.
package void drawWall(ref EffectVertex[] to, const WallView view, Vec3 from)
{
    enum float head = 0.62f, perLine = 0.66f, foot = 0.22f, wide = 4.4f;         // yards
    enum Vec4 wood = Vec4(0.13f, 0.08f, 0.09f, 1), edge = Vec4(0.45f, 0.08f, 0.10f, 1), gold = Vec4(1, 0.80f, 0.34f, 1), quiet = Vec4(0.66f, 0.60f, 0.64f, 1);
    if (!view.title.length)
        return;
    enum float yard = perYard;
    FlatVertex[] paint;
    const high = head + perLine * view.lines.length + foot;
    const top = Vec2(0, -high / 2 * yard);
    const board = Vec4(-wide / 2 * yard, top.y, wide / 2 * yard, top.y + high * yard);
    Strip(board, 0, 0.02f * yard, 97).draw(paint, black, 0, 1, 0.06f * yard);
    Strip(board, 0, 0.02f * yard, 97).draw(paint, wood);
    foreach (side; [-1, 1])                 // the two posts
        stroke(paint, Vec2(side * wide / 2 * yard, board.y - 0.16f * yard), Vec2(side * wide / 2 * yard, board.w + 0.16f * yard), 0.13f * yard, edge, 1);
    const front = Vec3(cos(view.facing), sin(view.facing), 0);
    if (dot(from - view.at, front) > 0)
    {
        write(paint, view.title.toUpper, top + Vec2(0, 0.33f * yard), 0.23f * yard, 0, paper, 31);
        foreach (i, ref line; view.lines)
        {
            const y = (head + perLine * i) * yard;
            write(paint, line.what, top + Vec2(0, y + 0.13f * yard), 0.13f * yard, 0, quiet, 41 + cast(uint) i);
            write(paint, line.who, top + Vec2(0, y + 0.38f * yard), 0.20f * yard, 0, line.empty ? quiet : gold, 61 + cast(uint) i);
        }
    }
    stand(to, paint, view.at, Vec3(-front.y, front.x, 0), from);        // the right of whoever looks at its front
}

unittest // board, edge and posts are 4.4 + 0.13 yards wide or a little less with the edge alone, and it faces along x: nothing of it is a tenth of a yard before it. From behind there are no letters
{
    import std.algorithm : map, maxElement, minElement;
    import std.math : abs;

    WallView view = {at: Vec3(10, 0, 5), title: "I", lines: [WallView.Line("I", "I")]};
    EffectVertex[] front, behind;
    drawWall(front, view, Vec3(20, 0, 5));
    drawWall(behind, view, Vec3(0, 0, 5));
    const wide = front.map!(one => one.position.y).maxElement - front.map!(one => one.position.y).minElement;
    assert(abs(wide - 4.53f) < 0.03f);
    assert(front.map!(one => one.position.x).minElement >= 10 && front.map!(one => one.position.x).maxElement < 10.1f);
    assert(behind.length && behind.length < front.length && behind.map!(one => one.position.x).maxElement <= 10);
    EffectVertex[] none;
    drawWall(none, WallView.init, Vec3(0, 0, 0));
    assert(!none.length);
}
