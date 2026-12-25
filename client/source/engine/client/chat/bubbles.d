/// What is said nearby stands over whoever says it, as in a comic. The times are WoW's (ChatBubbleFrame.cpp), the drawing is ours: a yell has teeth.
module engine.client.chat.bubbles;

import engine.client.ink;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.protocol.social : SpokenKind;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapLetters;
import std.algorithm : clamp, countUntil, max, min, remove;
import std.array : join;
import std.math : ceil;

/// How far away one still sees them, in yards. 625 is their square there.
enum float bubbleYards = 25;

struct Bubbles
{
    private enum float fades = 0.25;             // seconds. Ours

    private static struct Bubble
    {
        uint unit;
        string text;
        bool yells;
        float age = 0, length = 0;
        Vec2 at;                    /// its foot on the screen, in pixels
        bool isSeen;
        float width = 0;
    }

    private WidgetId[8] places;     /// more at once would hide the fight. Ours
    private Bubble[] all;           /// the oldest first

    this(Ui ui)
    {
        foreach (ref place; places)
            place = ui.create("bubble");
    }

    const(WidgetId)[] roots() const { return places; }

    /// Somebody's next words take the place of the ones before.
    void add(uint unit, string words, SpokenKind kind, bool own)
    {
        all = all.remove!(one => one.unit == unit);
        if (all.length == places.length)
            all = all[1 .. $];
        all ~= Bubble(unit, words.idup, kind == SpokenKind.yell, 0, secondsOf(words, own));
    }

    /// What stands over this unit, or nothing.
    string over(uint unit) const
    {
        foreach (ref one; all)
            if (one.unit == unit)
                return one.text;
        return null;
    }

    /// In units of the interface, or 0.
    float widthOf(uint unit) const
    {
        foreach (ref one; all)
            if (one.unit == unit)
                return one.width;
        return 0;
    }

    void clear()
    {
        all = null;
    }

    /// The units have new numbers, 0 for whoever left.
    void renumber(scope uint delegate(uint unit) now)
    {
        foreach (ref one; all)
            one.unit = now(one.unit);
        all = all.remove!(one => !one.unit);
    }

    void show(Ui ui, float seconds)
    {
        foreach (ref one; all)
            one.age += seconds;
        all = all.remove!(one => one.age >= one.length + fades);
        foreach (i, place; places)
        {
            ui[place].shown = i < all.length;
            if (i >= all.length || !ui.hasLetters)
                continue;
            const words = ui.part(place, "words");
            const font = &ui.fontOf(words);
            const most = ui[words].size.x * ui.unit;
            const lines = wrapLetters(*font, all[i].text, most);
            float width = 0;
            foreach (line; lines)
                width = max(width, font.widthOf(line));
            all[i].width = max(width / ui.unit + 30, 40);
            ui[place].size = Vec2(all[i].width, lines.length * font.height / ui.unit + 18);
            ui[words].text = lines.join("\n").idup;
            ui[words].colour = black;
            ui[place].alpha = alphaOf(all[i]);
        }
    }

    private static float alphaOf(const Bubble one)
    {
        return one.isSeen ? clamp(min(one.age, one.length + fades - one.age) / fades, 0, 1) : 0;
    }

    /// NameOf gives the point over a unit's head.
    void place(Ui ui, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf)
    {
        foreach (i, ref one; all)
        {
            const head = nameOf(one.unit), seen = projection * Vec4(head.x, head.y, head.z + 0.7f, 1);
            one.isSeen = seen.w > 0.2f && abs1(seen.x) < seen.w && abs1(seen.y) < seen.w;
            if (!one.isSeen)
                continue;
            one.at = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y);
            const half = ui[places[i]].size.x / 2 + 6, right = window.x / ui.unit;
            ui[places[i]].offset = Vec2(clamp(one.at.x / ui.unit, half, max(half, right - half)), (window.y - one.at.y) / ui.unit);
            ui[places[i]].alpha = alphaOf(one);
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        foreach (i, ref one; all)
        {
            const alpha = alphaOf(one);
            if (!alpha)
                continue;
            Vec4 seen(Vec4 colour) { return Vec4(colour.x, colour.y, colour.z, colour.w * alpha); }
            const box = ui.placeOf(places[i]), size = ui.unit;
            const strip = Strip(box, 7 * size, 2 * size, one.unit * 31 + cast(uint) one.text.length);
            const edge = seen(one.yells ? Vec4(0.80f, 0.10f, 0.10f, 1) : black), fill = seen(paper);
            const foot = clamp(one.at.x, box.x + 18 * size, box.z - 18 * size);
            if (one.yells)
                teeth(paint, box, size, edge, 7);
            triangle(paint, Vec2(foot - 11 * size, box.w - 3 * size), Vec2(foot + 11 * size, box.w - 3 * size), Vec2(foot, box.w + 15 * size), edge);
            strip.draw(paint, edge, 0, 1, 3 * size);
            strip.draw(paint, fill);
            triangle(paint, Vec2(foot - 7 * size, box.w - 4 * size), Vec2(foot + 7 * size, box.w - 4 * size), Vec2(foot, box.w + 9 * size), fill);
        }
    }

    /// All around the box.
    private static void teeth(ref FlatVertex[] paint, Vec4 box, float size, Vec4 colour, float high)
    {
        void side(Vec2 from, Vec2 to, Vec2 out_)
        {
            const way = to - from, count = max(2, cast(int) ceil((way.x + way.y) / (14 * size)));
            foreach (i; 0 .. count)
                triangle(paint, from + way * (i / float(count)), from + way * ((i + 1) / float(count)),
                    from + way * ((i + 0.5f) / count) + out_ * ((i % 2 ? 1.5f : 1) * high * size), colour);
        }
        side(Vec2(box.x, box.y), Vec2(box.z, box.y), Vec2(0, -1));
        side(Vec2(box.x, box.w), Vec2(box.z, box.w), Vec2(0, 1));
        side(Vec2(box.x, box.y), Vec2(box.x, box.w), Vec2(-1, 0));
        side(Vec2(box.z, box.y), Vec2(box.z, box.w), Vec2(1, 0));
    }
}

private float abs1(float x) pure nothrow @nogc @safe
{
    return x < 0 ? -x : x;
}

/// 2 s and 0.75 s for each word, one's own 1 s and 0.5 s.
private float secondsOf(string words, bool own) @safe
{
    import std.algorithm : splitter;
    import std.range : walkLength;

    const count = words.splitter.walkLength;
    return own ? 1 + 0.5f * count : 2 + 0.75f * count;
}

@safe unittest
{
    assert(secondsOf("hej på dig", false) == 4.25f && secondsOf("hej på dig", true) == 2.5f);
}
