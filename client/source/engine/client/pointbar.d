/// A place to hold, under the rounds: how much of the round each side has, in percent, the bar of whoever takes it, and how long the player still lies there. Ours.
module engine.client.pointbar;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : PointView;
import std.conv : text;
import std.math : ceil;

/// Middle is that of the rounds above it, one is a unit of the interface in pixels. Clock is for what trembles.
package void drawPoint(ref FlatVertex[] paint, const ref PointView view, Vec2 middle, float one, Vec4 mine, Vec4 theirs, float clock, float unquiet)
{
    if (!view.there)
        return;
    Vec4 of(PointView.Whose whose) { return whose == PointView.Whose.mine ? mine : whose == PointView.Whose.theirs ? theirs : paper; }
    const line = middle.y + 40 * one, wide = 62 * one, high = 7 * one;
    const strip = Strip(Vec4(middle.x - wide, line - high, middle.x + wide, line + high), 8 * one, 0, 91);
    strip.draw(paint, black, 0, 1, 2 * one);
    strip.draw(paint, mixed(of(view.holder), black, 0.78f));
    if (view.bar > 0)
        strip.draw(paint, of(view.taker), 0, view.bar);
    foreach (side, percent; [view.mine, view.theirs])
    {
        const holds = view.holder == (side ? PointView.Whose.theirs : PointView.Whose.mine);
        const place = Vec2(middle.x + (side ? 1 : -1) * (wide + 38 * one), line), colour = side ? theirs : mine;
        if (holds)          // whoever earns now stands in a star
        {
            const moment = drawing(cast(uint) side + 41, clock, unquiet > 0);
            star(paint, place, Vec2(36, 21) * one, 11, moment, black);
            star(paint, place, Vec2(32, 18) * one, 11, moment, mixed(colour, black, 0.55f));
        }
        write(paint, text(percent), place, (holds ? 19 : 16) * one, 0, holds ? paper : colour, 53);
    }
    if (view.returnsIn > 0)
        write(paint, text("BACK IN ", cast(int) ceil(view.returnsIn)), Vec2(middle.x, line + 34 * one), 22 * one, 0, paper, 61);
}

unittest // the bar is as long as its share, and without a place nothing is drawn
{
    PointView view;
    FlatVertex[] paint;
    drawPoint(paint, view, Vec2(200, 20), 1, Vec4(0, 1, 0, 1), Vec4(1, 0, 0, 1), 0, 0);
    assert(!paint.length);
    float reach(float bar)
    {
        PointView now = {there: true, taker: PointView.Whose.mine, bar: bar};
        FlatVertex[] all;
        drawPoint(all, now, Vec2(200, 20), 1, Vec4(0, 1, 0, 1), Vec4(1, 0, 0, 1), 0, 0);
        float far = 0;
        foreach (ref corner; all)
            if (corner.colour == Vec4(0, 1, 0, 1) && corner.place.y > 50 && corner.place.x > 138 - 5 && corner.place.x > far)
                far = corner.place.x;
        return far;
    }
    assert(reach(1) > 255 && reach(0.5f) > 190 && reach(0.5f) < 210);
}
