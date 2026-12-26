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

    uint great;                     /// a great opponent, or 0. Nobody's words lie over that one
    private WidgetId[8] places;     /// more at once would hide the fight. Ours
    private Bubble[] all;           /// the oldest first

    this(Ui ui)
    {
        foreach (ref place; places)
            place = ui.create("bubble");
    }

    const(WidgetId)[] roots() const { return places; }

    /// Somebody's next words take the place of the ones before. They leave after so many seconds at the latest.
    void add(uint unit, string words, SpokenKind kind, bool own, float atMost = float.infinity)
    {
        all = all.remove!(one => one.unit == unit);
        if (all.length == places.length)
            all = all[1 .. $];
        all ~= Bubble(unit, words.idup, kind == SpokenKind.yell, 0, min(secondsOf(words, own), atMost));
    }

    /// What stands over this unit, or nothing.
    string over(uint unit) const
    {
        foreach (ref one; all)
            if (one.unit == unit)
                return one.text;
        return null;
    }

    /// The upper edge of what stands over this unit, in pixels, or infinity: what floats there too goes over it.
    float topOver(Ui ui, uint unit) const
    {
        foreach (i, ref one; all)
            if (one.unit == unit && one.isSeen)
                return ui.placeOf(places[i]).y;
        return float.infinity;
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
        const body_ = great ? bodyOf(projection, window, nameOf(great)) : Vec4.init;
        foreach (i, ref one; all)
        {
            const head = nameOf(one.unit), seen = projection * Vec4(head.x, head.y, head.z + 0.7f, 1);
            one.isSeen = seen.w > 0.2f && abs1(seen.x) < seen.w && (abs1(seen.y) < seen.w || one.unit == great);     // the head of a great one is soon over the edge
            if (!one.isSeen)
                continue;
            one.at = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y);
            const half = ui[places[i]].size.x / 2 + 6, right = window.x / ui.unit;
            const box = Vec4(one.at.x - half * ui.unit, one.at.y - ui[places[i]].size.y * ui.unit, one.at.x + half * ui.unit, one.at.y);
            const to = besides(box, body_, window.x, underBar * ui.unit);
            ui[places[i]].offset = Vec2(clamp(to.x / ui.unit, half, max(half, right - half)), (window.y - to.y) / ui.unit);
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

/// Where a great opponent stands on the screen, with whatever surrounds their head: left, top, right, foot.
private Vec4 bodyOf(const Mat4 projection, Vec2 window, Vec3 head)
{
    enum float over = 1.8f, under = 4.6f, wide = 0.36f;     // yards, and a share of the height. Ours
    const top = projection * Vec4(head.x, head.y, head.z + over, 1), foot = projection * Vec4(head.x, head.y, head.z - under, 1);
    if (top.w <= 0.2f || foot.w <= 0.2f)
        return Vec4(0, 0, 0, 0);
    const middle = (top.x / top.w + 1) / 2 * window.x, from = (1 - top.y / top.w) / 2 * window.y, to = (1 - foot.y / foot.w) / 2 * window.y;
    return Vec4(middle - (to - from) * wide, from, middle + (to - from) * wide, to);
}

private enum float underBar = 100;      /// units of the interface: below the health of a great opponent, at the top of the screen. Ours

/// Middle and foot of a box that would lie over this body: beside it, on the side with more room, by the arm, for behind the head there may be something to watch, and not over top. Any other stays.
private Vec2 besides(const Vec4 box, const Vec4 body_, float width, float top) pure nothrow @nogc @safe
{
    const middle = (box.x + box.z) / 2, half = (box.z - box.x) / 2;
    if (!(box.x < body_.z && box.z > body_.x && box.y < body_.w && box.w > body_.y))
        return Vec2(middle, box.w);
    return Vec2(body_.x > width - body_.z ? body_.x - half : body_.z + half, max(top + box.w - box.y, body_.y + (body_.w - body_.y) * 0.6f));
}

@safe unittest // a great opponent from 700 to 900 of 1600, 600 high: 200 wide words over the head go to the right, or to the left if that is freer, 360 under the top. Those above it stay
{
    const body_ = Vec4(700, 200, 900, 800);
    assert(besides(Vec4(710, 180, 910, 260), body_, 1600, 100) == Vec2(1000, 560) && besides(Vec4(1010, 280, 1210, 360), Vec4(1000, 200, 1200, 800), 1600, 100) == Vec2(900, 560));
    assert(besides(Vec4(710, -40, 910, 40), Vec4(700, -300, 900, 300), 1600, 200) == Vec2(1000, 280));    // 60 would be too near the top of the screen: 80 high under 200
    assert(besides(Vec4(710, 100, 910, 190), body_, 1600, 100) == Vec2(810, 190) && besides(Vec4(710, 180, 910, 260), Vec4(0, 0, 0, 0), 1600, 100) == Vec2(810, 260));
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
