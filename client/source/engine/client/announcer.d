/// What has to be done now, said once: large on a brush stroke in the upper part of the screen, and then it goes up into the corner, where it stays small. It
/// waits while somebody speaks, asks or fights. All ours.
module engine.client.announcer;

import engine.client.goalflame : lanternBlues;
import engine.client.ink;
import engine.client.lettering : stepOf;
import engine.core.math : lerp, Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : GoalsView;
import std.algorithm : canFind, clamp, min;
import std.conv : text;

package struct Announcer
{
    private enum float stays = 2, flies = 0.35f, comes = 0.12f;      // seconds
    private enum float high = 34, widest = 900;             // units: of the letters, and of the whole line

    private string known;                   /// the goal that was announced last, or waits for it
    private string words, beside;
    private string[] told;                  /// what holds for the whole mission, and has been said
    private bool isDue;
    private float age = float.infinity;

    bool isShown() const { return age < stays + flies; }

    /// The words that are on their way to the corner. There they stand only when they have arrived.
    string shown() const { return isShown ? words : null; }

    /// Covered: something else stands across the screen.
    void show(const ref GoalsView view, float seconds, bool covered)
    {
        age += seconds;
        const next = view.next, now = next.length ? text(view.title, view.stage, next) : null;
        if (now != known)
        {
            known = now;
            isDue = now.length && !view.isOld;
            age = float.infinity;
        }
        if (!view.title.length)
            told = null;
        if (view.fights && age < stays)     // it leaves the fight at once
            age = stays;
        if (!isDue || covered || view.waits)
            return;
        isDue = false;
        age = 0;
        words = next;
        beside = null;
        foreach (ref line; view.lines)
            if (line.holds && view.stage && !told.canFind(line.text))
            {
                told ~= line.text;
                beside = line.text;
            }
    }

    /// To is where the words stand in the corner, and one a unit in pixels.
    void draw(ref FlatVertex[] paint, Vec2 window, Vec4 to, float one) const
    {
        if (!isShown)
            return;
        float width = 0;
        foreach (dchar code; words)
            width += stepOf(code);
        const size = min(high * one, min(widest * one, window.x * 0.6f) / width), lands = min(1.0f, age / comes);
        const gone = clamp((age - stays) / flies, 0.0f, 1.0f), way = gone * gone * (3 - 2 * gone);
        const middle = lerp(Vec2(window.x / 2, window.y * 0.215f), Vec2((to.x + to.z) / 2, (to.y + to.w) / 2), way);
        const tall = size + (11 * one - size) * way;
        const half = Vec2(width * tall / 2 + tall * 1.3f, tall * 0.95f);
        const strip = Strip(Vec4(middle.x - half.x, middle.y - half.y, middle.x + half.x, middle.y + half.y), tall * 0.7f, 5 * one * (1 - way), 83);
        strip.draw(paint, Vec4(black.x, black.y, black.z, 0.84f), 0, lands);
        strip.draw(paint, lanternBlues[1], 0, lands, 0, 0.90f, 0.97f);
        if (lands < 1)
            return;
        write(paint, words, middle, tall, 0, paper, 91);
        if (beside.length && !gone)
            write(paint, beside, middle + Vec2(0, half.y + 15 * one), 15 * one, 0, paper, 93);
    }
}

unittest // It waits for the talk, stands 2 s, flies 0.35 s and is not said twice. What stood there before is not said at all, and a fight sends it away
{
    import engine.uimodel.views : GoalLine;

    Announcer one;
    GoalsView view = {title: "A", stage: 1, lines: [GoalLine("Go"), GoalLine("Hold", false, true)], waits: true};
    one.show(view, 1, false);
    assert(!one.isShown);
    view.waits = false;
    one.show(view, 1, true);
    assert(!one.isShown);
    one.show(view, 1, false);
    assert(one.shown == "Go" && one.beside == "Hold");
    FlatVertex[] paint;
    one.show(view, 0.5f, false);
    one.draw(paint, Vec2(1600, 900), Vec4(1300, 60, 1500, 80), 1);
    assert(paint.length);
    foreach (ref corner; paint)             // the middle of the screen stays free
        assert(corner.place.y < 900 * 0.30f);
    one.show(view, 1.8f, false);
    assert(one.isShown);
    one.show(view, 0.1f, false);
    assert(!one.isShown);
    view.stage = 2;
    view.lines[0].text = "Come";
    one.show(view, 0.1f, false);
    assert(one.shown == "Come" && !one.beside.length);
    view.fights = view.waits = true;
    one.show(view, 0.1f, false);
    one.show(view, 0.4f, false);
    assert(!one.isShown);
    view = GoalsView("B", null, [GoalLine("Leave")]);
    view.isOld = true;
    one.show(view, 0.1f, false);
    view.isOld = false;
    one.show(view, 0.1f, false);
    assert(!one.isShown);
}
