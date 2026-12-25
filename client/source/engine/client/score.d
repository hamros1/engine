/// How the rounds stand, at the top of the screen: which round it is, and a leaning piece for each that a side needs, its own on the left. Or a duel that one looks on at. Ours.
module engine.client.score;

import engine.client.duelbars : DuelBars;
import engine.client.ink;
import engine.client.pointbar : drawPoint;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : DuelView, RoundsView;
import std.algorithm : max;
import std.conv : text;

package struct Score
{
    private enum float bursts = 0.7f;               /// seconds after a round was won

    private WidgetId root;
    private DuelBars duel;
    private RoundsView view;
    private float[2] fresh = 0;                     /// what is left of that, for each side
    private float clock = 0;

    this(Ui ui)
    {
        root = ui.create("score");
        duel = DuelBars(ui);
    }

    void show(Ui ui, const ref RoundsView now, const ref DuelView watched, float seconds)
    {
        duel.show(ui, watched, seconds);
        clock += seconds;
        const known = view.toWin > 0 && now.number >= view.number;
        fresh[0] = known && now.mine > view.mine ? bursts : max(0, fresh[0] - seconds);
        fresh[1] = known && now.theirs > view.theirs ? bursts : max(0, fresh[1] - seconds);
        view = now;
        ui[root].shown = view.toWin > 0;
    }

    void draw(Ui ui, ref FlatVertex[] paint, Vec4 mine, Vec4 theirs, float unquiet) const
    {
        duel.draw(ui, paint, [mine, theirs], unquiet);
        if (!view.toWin)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y;
        const middle = Vec2((box.x + box.z) / 2, (box.y + box.w) / 2);
        foreach (side; 0 .. 2)
        {
            const way = side ? 1 : -1, won = side ? view.theirs : view.mine;
            const colour = side ? theirs : mine;
            foreach (i; 0 .. view.toWin)
            {
                const x = middle.x + way * (46 + i * 44) * one, high = 8 * one;
                const piece = Strip(Vec4(x - 18 * one, middle.y - high, x + 18 * one, middle.y + high), way * -10 * one, 0, side * 50 + i * 9 + 3);
                if (fresh[side] > 0 && i + 1 == won)
                    star(paint, Vec2(x, middle.y), Vec2(46, 30) * (one * (0.5f + fresh[side] / bursts)), 11, drawing(side + 5, clock, unquiet > 0), mixed(colour, paper, 0.5f));
                piece.draw(paint, black, 0, 1, 2 * one);
                piece.draw(paint, i < won ? colour : mixed(colour, black, 0.82f));
                if (i < won)
                    piece.draw(paint, mixed(colour, paper, 0.55f), 0, 1, 0, 0.12f, 0.3f);
            }
        }
        star(paint, middle, Vec2(29, 25) * one, 11, 23, black);
        star(paint, middle, Vec2(24, 20) * one, 11, 23, paper);
        write(paint, text(view.number), middle, 19 * one, 0, paper, 7);
        drawPoint(paint, view.point, middle, one, mine, theirs, clock, unquiet);
    }
}
