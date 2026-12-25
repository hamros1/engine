/// What is said across the whole screen when a match begins and ends, drawn by code: a number that bursts, a torn strip that sweeps in. All ours.
module engine.client.banner;

import engine.client.ink;
import engine.client.lettering : stepOf;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : max, min;
import std.math : cos, sin;

enum Mood : ubyte { count, fight, won, lost, draw, order, broken }    /// order: a word that must be obeyed, and broken when it was not

struct Banner
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), warm = Vec4(1, 0.72f, 0.28f, 1), dull = Vec4(0.55f, 0.52f, 0.52f, 1), cursed = Vec4(0.58f, 0.18f, 0.88f, 1);
    private enum float[Mood.max + 1] lasts = [1, 0.9f, 2.4f, 2.4f, 2.4f, 1.1f, 0.8f];   // seconds

    private string words, why;      /// why stands smaller under the words, if there is something to say
    private Mood mood;
    private bool raised;
    private float age = float.infinity;
    bool aside;                     /// a number is small and high, because the middle is needed
    bool held;                      /// nobody can see it now. It stands its whole time afterwards

    /// Raised: small and at the upper edge, where it hides nobody.
    void say(string words, Mood mood, string why = null, bool raised = false)
    {
        this.why = why;
        this.raised = raised;
        this.words = words;
        this.mood = mood;
        age = 0;
    }

    void clear() { age = float.infinity; }

    bool isShown() const { return age < lasts[mood]; }

    string shown() const { return isShown ? words : null; }

    void show(float seconds)
    {
        if (!held)
            age += seconds;
        else if (isShown)
            age = 0;
    }

    /// Order: the place of a word that must be obeyed. It is as much wider than the word as this is wide.
    void draw(ref FlatVertex[] paint, Vec2 window, Vec4 order, float unquiet) const
    {
        if (!isShown)
            return;
        const one = window.y / 900, left = lasts[mood] - age;
        const comes = min(1.0f, age / 0.10f), goes = min(1.0f, left / 0.14f);
        if (mood == Mood.count)
            burst(paint, Vec2(window.x / 2, window.y * (aside ? 0.19f : 0.34f)), one * (aside ? 0.5f : 1) * (1 + 1.6f * (1 - comes) * (1 - comes)) * goes, unquiet);
        else
            sweep(paint, window, order, one, comes, 1 - goes, unquiet);
    }

    private void burst(ref FlatVertex[] paint, Vec2 middle, float size, float unquiet) const
    {
        const seed = drawing(words[0] * 31, age, unquiet > 0);
        if (age < 0.3f)
            foreach (i; 0 .. 14)
            {
                const turn = (i + 0.4f * sin(i * 7.0f)) / 14 * 6.2831853f, way = Vec2(cos(turn), sin(turn));
                stroke(paint, middle + way * (150 + age * 700) * size, middle + way * (230 + age * 1500) * size, 16 * size * (1 - age / 0.3f), black);
            }
        star(paint, middle, Vec2(178, 168) * size, 13, seed, black);
        star(paint, middle, Vec2(158, 148) * size, 13, seed, red);
        write(paint, words, middle, 170 * size, 0, paper, 17);
    }

    private void sweep(ref FlatVertex[] paint, Vec2 window, Vec4 order, float one, float comes, float gone, float unquiet) const
    {
        enum float letters = 0.62f, drawn = 170;            // of the height, and how high a word is for which the lengths here are meant
        const word = mood == Mood.order || mood == Mood.broken;
        if (word)
            one = (order.w - order.y) / drawn;
        const high = word ? order.w - order.y : (mood == Mood.fight ? 150 : raised ? 100 : 190) * one, middle = word ? (order.y + order.w) / 2 : window.y * (raised ? 0.1f : 0.36f);    // a word hides nobody, and not how the match stands
        const reach = word ? min(window.x / 2, (widthOf(words) * high * letters + order.z - order.x) / 2) : window.x / 2 + 60 * one;
        const seed = drawing(61 + mood, age, unquiet > 0 && age < 0.4f);
        const bright = mood == Mood.fight ? red : black, line = mood == Mood.won ? warm : mood == Mood.draw ? dull : word ? cursed : red;
        const strip = Strip(Vec4(window.x / 2 - reach, middle - high / 2, window.x / 2 + reach, middle + high / 2), 60 * one, 12 * one, seed);
        strip.draw(paint, black, gone, comes, 10 * one);
        strip.draw(paint, bright, gone, comes);
        // two lines along it, the lower one the other way round
        strip.draw(paint, mood == Mood.fight ? black : line, gone, comes, 0, 0.05f, 0.10f);
        strip.draw(paint, mood == Mood.fight ? black : line, 1 - comes, 1 - gone, 0, 0.90f, 0.95f);
        if ((mood == Mood.lost || mood == Mood.broken) && comes == 1)
            foreach (i, share; [0.22f, 0.50f, 0.81f])
                crack(paint, strip, share, 9 * one, cast(uint)(201 + i * 17), dull);
        if (comes < 1 || gone > 0)
            return;
        // the words are set down hard, and then drift
        const lands = min(1.0f, (age - 0.10f) / 0.10f), size = high * letters * (1 + 0.7f * (1 - lands) * (1 - lands));
        const drift = (age - 0.2f) * 14 * one;
        if (mood == Mood.won && age < 0.5f)
            star(paint, Vec2(window.x / 2, middle), Vec2(520, 170) * (high / 190 * (0.6f + age)), 17, seed, warm);
        if (why.length)
            write(paint, why, Vec2(window.x / 2 + drift, middle + high * 0.29f), high * 0.17f, 0, paper, 31);
        write(paint, words, Vec2(window.x / 2 + drift, middle - (why.length ? high * 0.1f : 0)), size, 0, mood == Mood.won ? warm : mood == Mood.lost || mood == Mood.broken ? red : paper, 29);
    }
}

/// In parts of the letters' height.
private float widthOf(string words)
{
    float width = 0;
    foreach (dchar code; words)
        width += stepOf(code);
    return width;
}

unittest // Nobody sees it for ten seconds, and then it stands its whole 2.4
{
    Banner banner;
    banner.say("GO", Mood.won);
    banner.show(1);
    banner.held = true;
    foreach (_; 0 .. 100)
        banner.show(0.1f);
    banner.held = false;
    banner.show(2.3f);
    assert(banner.isShown);
    banner.show(0.2f);
    assert(!banner.isShown);
}

unittest // It is there for as long as it lasts, and what is said next takes its place.
{
    Banner banner;
    FlatVertex[] paint;
    enum order = Vec4(735, 200, 865, 285);
    banner.draw(paint, Vec2(1600, 900), order, 1);
    assert(!banner.isShown && !paint.length);
    foreach (mood; [Mood.count, Mood.fight, Mood.won, Mood.lost, Mood.draw, Mood.order, Mood.broken])
    {
        banner.say("GO", mood);
        banner.show(0.3f);
        paint = null;
        banner.draw(paint, Vec2(1600, 900), order, 0);
        assert(banner.isShown && paint.length > 100);
        if (mood == Mood.order || mood == Mood.broken)      // the bar of a point and the time to return end 126 below the edge
            foreach (ref corner; paint)
                assert(corner.place.y > 126);
        banner.show(2.2f);
        assert(!banner.isShown);
    }
}
