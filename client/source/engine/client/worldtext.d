/// What flies up over somebody who is struck. A blow's share of all health decides how it comes, how big it is and how it goes. Everything here is ours.
///
/// The numbers never fade. Small ones are flicked aside and thin away. Heavier ones are stamped digit by digit and are cut in two.
/// Only the heaviest have a star, shake and shatter. Lines are drawn anew twelve times a second, as in hand-drawn anime.
module engine.client.worldtext;

import engine.client.lettering;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : clamp, max, min;
import std.math : abs, cos, exp, pow, sin, sqrt;

/// How heavy a blow feels, 0 to 1, by the percent of all health that it takes. So much of all health is as heavy as it gets: a full setup's great blow takes about a fifth.
float forceOf(float percent) pure nothrow @nogc @safe
{
    enum float heaviest = 14;       // ours
    return clamp(percent / heaviest, 0.0f, 1.0f);
}

package struct Number
{
    private enum float cutFrom = 0.3f, shattersFrom = 0.7f;     /// of force: 4 and 10 percent of all health
    private enum float leaving = 0.24f;                         /// seconds that it takes to go

    Vec3 at;
    string text;
    Vec4 colour;
    float force = 0;
    bool critical;
    uint seed;
    float age = 0;
    float light = 0, heaviest = 0;      /// how high a digit is for the least force and for the most, in parts of the window's diagonal
    private bool placed, visible;
    private Vec2 rest;                  /// from the place in the world to its middle, in parts of the window's diagonal
    private Vec2 middle, from;          /// in pixels
    private float diagonal = 0;

    float duration() const
    {
        return 0.6f + 0.4f * force;
    }

    /// Of a digit, in parts of the window's diagonal.
    float height() const
    {
        return (light + (heaviest - light) * pow(force, 1.5f)) * (critical ? 1.15f : 1);
    }

    /// How wide the whole is, times its height. The first digits are the largest.
    private float width() const
    {
        float sum = 0;
        size_t i;
        foreach (dchar code; text)
            sum += stepOf(code) * sizeOf(i++);
        return sum;
    }

    private float sizeOf(size_t i) const
    {
        return 1 + force * max(0.3f - 0.13f * i, -0.12f);
    }

    /// Where it is on the screen now. When it appears it takes the free place nearest to the blow, and keeps that distance.
    /// Top is how much is taken at the upper edge, in pixels.
    void find(const Mat4 projection, Vec2 window, const Number[] others, float top = 0)
    {
        const seen = projection * Vec4(at.x, at.y, at.z, 1);
        visible = seen.w > 0;
        if (!visible)
            return;
        diagonal = sqrt(window.x * window.x + window.y * window.y);
        from = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y);
        const half = Vec2(width * height * 0.55f, height * 0.75f);
        if (!placed)
        {
            // Beside the name plate, left and right in turn, or above it, always a little higher, until nothing is in the way.
            const side = seed % 2 ? 1 : -1;
            float best = float.infinity;
            foreach (step; 0 .. 24)
            {
                const row = step / 3, column = [1, -1, 0][step % 3] * side;
                const place = Vec2(column * (half.x + 0.045f), -half.y - (column ? 0.01f : 0.035f) - row * 0.022f);
                float covered = 0;
                foreach (ref other; others)
                    if (other.placed && other.visible)
                    {
                        const far = (other.from - from) / diagonal + other.rest - place;
                        const size = Vec2(other.width * other.height * 0.55f, other.height * 0.75f);
                        covered += max(0, half.x + size.x - abs(far.x)) * max(0, half.y + size.y - abs(far.y));
                    }
                if (covered < best)
                {
                    best = covered;
                    rest = place;
                }
                if (covered == 0)
                    break;
            }
            placed = true;
        }
        middle = from + rest * diagonal;
        middle.x = clamp(middle.x, min(window.x / 2, half.x * diagonal), max(window.x / 2, window.x - half.x * diagonal));
        middle.y = clamp(middle.y, min(window.y / 2, top + half.y * diagonal), max(window.y / 2, window.y - half.y * diagonal));
    }

    /// The star behind a heavy blow. All stars are drawn before all numbers. It flashes, so whoever wants no shaking gets none.
    void drawStar(ref FlatVertex[] paint, float unquiet) const
    {
        if (visible && age < duration && unquiet > 0 && isGreat)
            burst(paint, centre(unquiet), mixed(low, black, 0.35f));
    }

    /// Unquiet is the player's setting for shaking, 0 to 1.
    void draw(ref FlatVertex[] paint, float unquiet = 1) const
    {
        if (!visible || age >= duration)
            return;
        const line = height * diagonal, centre = this.centre(unquiet);
        const left = max(0, 1 - (duration - age) / leaving);                    // 0 to 1 while it goes
        const ink = 1 - left * left;
        const tilt = (chance(seed) - 0.5f) * 0.14f - 0.05f - 0.05f * force;     // up to the right
        const back = Vec2(0.09f, 0.11f) * (line * (0.5f + force));             // the way the letters are thick

        const high = mixed(colour, white, 0.35f);

        Triangle[] outline, rim, fill;
        shape(outline, 0.085f + 0.03f * force, ink, centre, line, tilt, unquiet);
        if (critical || force >= cutFrom)
            shape(rim, 0.032f, ink, centre, line, tilt, unquiet);
        shape(fill, 0, ink, centre, line, tilt, unquiet);

        foreach_reverse (step; 0 .. 4)
            put(paint, outline, black, back * (step / 3f), left, centre, line);
        put(paint, rim, white, Vec2(0, 0), left, centre, line);
        put(paint, fill, low, Vec2(0, 0), left, centre, line);
        // Light from above with a hard, slanting edge, and one glint that runs across.
        const slope = Vec2(-0.18f, -0.98f);
        Triangle[] lit;
        uint[] of;
        foreach (n, ref one; fill)
        {
            clip(lit, one, slope, dot(centre, slope) - 0.02f * line);
            while (of.length < lit.length)
                of ~= cast(uint) n;
        }
        put(paint, lit, high, Vec2(0, 0), left, centre, line, fill, of);
        if (!left && (force > 0.15f || critical))
        {
            const across = Vec2(0.9f, 0.436f);
            const at_ = dot(centre, across) + (-1 + (age - 0.12f) / 0.22f * 2) * width * line * 0.6f;
            Triangle[] begun, glint;
            foreach (ref one; fill)
                clip(begun, one, across, at_);
            foreach (ref one; begun)
                clip(glint, one, across * -1, -at_ - line * 0.35f);
            put(paint, glint, white, Vec2(0, 0), left, centre, line);
        }
        if (left > 0 && left < 0.6f && cuts)
        {
            const along = cutWay * (width * line * 0.75f), thick = Vec2(-cutWay.y, cutWay.x) * (line * 0.05f * (1 - left / 0.6f));
            const Triangle[2] slash = [[centre - along, centre + thick, centre - thick], [centre + along, centre + thick, centre - thick]];
            foreach (ref one; slash)
                foreach (corner; one)
                    paint ~= FlatVertex(corner, white);
        }
    }

private:
    enum Vec4 black = Vec4(0.03f, 0.02f, 0.05f, 1), white = Vec4(1, 1, 1, 1);

    /// The lower half of the letters: the heavier, the redder.
    Vec4 low() const { return mixed(colour, Vec4(0.93f, 0.07f, 0.10f, 1), isDamage ? min(1, 0.15f + 1.2f * force) : 0.0f); }

    /// It leaves the body fast, is nearly there after a tenth of a second, and shakes.
    Vec2 centre(float unquiet) const
    {
        const moment = seed + cast(uint) (age * 40) * 7;
        const jolt = Vec2(chance(moment) - 0.5f, chance(moment + 3) - 0.5f) * ((isGreat ? 0.5f : 0.1f) * force * unquiet * exp(-7 * age) * height * diagonal);
        return from + (middle - from) * (1 - exp(-28 * age)) + jolt;
    }

    /// Only such a blow gets the star, shakes, and shatters.
    bool isGreat() const { return isDamage && force >= shattersFrom; }

    bool isDamage() const { return text.length && text[0] >= '0' && text[0] <= '9'; }
    bool cuts() const { return isDamage && force >= cutFrom && force < shattersFrom; }
    Vec2 cutWay() const { return seed % 2 ? Vec2(0.94f, -0.34f) : Vec2(0.94f, 0.34f); }

    /// All letters as they stand now, in pixels.
    void shape(ref Triangle[] all, float weight, float ink, Vec2 centre, float line, float tilt, float unquiet) const
    {
        const drawing = unquiet > 0 ? cast(uint) (age * 12) : 0;
        const whole = width;
        float pen = -whole / 2;
        size_t i;
        foreach (dchar code; text)
        {
            const size = sizeOf(i), step = stepOf(code) * size, own = seed + cast(uint) i * 131;
            const since = age - i * 0.028f * force;                 // heavy ones are stamped one after the other
            i++;
            scope (exit) pen += step;
            if (since < 0)
                continue;
            // From far too large to its size in 70 ms, then it gives like something heavy that has landed.
            const falls = max(0, 1 - since / 0.07f);
            const lands = since < 0.07f ? 0 : exp(-13 * (since - 0.07f)) * cos(38 * (since - 0.07f)) * (0.1f + 0.3f * force) * unquiet;
            const grown = size * (1 + (isGreat ? 3 : 0.6f) * falls * falls) * (1 + 0.05f * since);
            const wide = grown * (1 + lands), tall = grown * (1 - lands);
            const turn = tilt + (chance(own + 5) - 0.5f) * 0.16f * force + falls * (chance(own + 6) - 0.5f);
            const c = cos(turn), s = sin(turn);
            const middle_ = Vec2(pen + step / 2, (chance(own + 7) - 0.5f) * 0.14f * force);
            const placed_ = Vec2(middle_.x * cos(tilt) - middle_.y * sin(tilt), middle_.x * sin(tilt) + middle_.y * cos(tilt));
            const letter = &letterOf(code);
            Triangle[] strokes;
            brush(strokes, *letter, weight, ink, 0.006f + 0.014f * force, own + drawing * 977);
            foreach (ref one; strokes)
            {
                Triangle set;
                foreach (k, corner; one)
                {
                    const y = (corner.y - 0.5f) * tall, x = (corner.x - letter.width / 2) * wide - y * 0.2f;      // it leans into the blow
                    set[k] = centre + (placed_ + Vec2(x * c - y * s, x * s + y * c)) * line;
                }
                all ~= set;
            }
        }
    }

    /// Paints triangles, and takes them apart while the number goes. What was cut out of other triangles names them, and flies with them.
    void put(ref FlatVertex[] paint, const Triangle[] all, Vec4 colour, Vec2 by, float left, Vec2 centre, float line,
        const Triangle[] whole = null, const uint[] of = null) const
    {
        const slides = left * left * line * 0.9f;
        foreach (n, ref one; all)
        {
            if (left > 0 && cuts)
            {
                const up = Vec2(cutWay.y, -cutWay.x);
                foreach (half; 0 .. 2)
                {
                    Triangle[] kept;
                    const normal = half ? up : up * -1;
                    clip(kept, one, normal, dot(centre, normal));
                    foreach (ref piece; kept)
                        foreach (corner; piece)
                            paint ~= FlatVertex(corner + by + (cutWay + normal * 0.5f) * (half ? slides : -slides) , colour);
                }
                continue;
            }
            Triangle moved = one;
            if (left > 0 && isGreat)
            {
                const from = of ? of[n] : cast(uint) n, own = seed + from * 17;
                const shard = of ? whole[from] : one, heart = (shard[0] + shard[1] + shard[2]) / 3;
                const away = (heart - centre) * (left * (0.5f + chance(own))) + Vec2(chance(own + 1) - 0.5f, left * 2.2f - 0.9f) * (left * line);
                const turn = (chance(own + 2) - 0.5f) * 7 * left, c = cos(turn), s = sin(turn);
                foreach (ref corner; moved)
                {
                    const r = (corner - heart) * (1 - left);
                    corner = heart + away + Vec2(r.x * c - r.y * s, r.x * s + r.y * c);
                }
            }
            else if (left > 0)                      // flicked on, flat and long
                foreach (ref corner; moved)
                    corner = centre + Vec2((corner.x - centre.x) * (1 + left * 0.8f) + (seed % 2 ? 1 : -1) * left * left * line * 1.5f,
                        (corner.y - centre.y) * (1 - left));
            foreach (corner; moved)
                paint ~= FlatVertex(corner + by, colour);
        }
    }

    /// A jagged star behind a heavy blow, drawn anew all the time while it stands. It opens in 50 ms and is gone after a third of a second.
    /// Its points reach at most a quarter of the window's diagonal to each side, and an eighth up and down.
    void burst(ref FlatVertex[] paint, Vec2 centre, Vec4 inside) const
    {
        const open = age < 0.05f ? age / 0.05f : age < 0.2f ? 1 : 1 - (age - 0.2f) / 0.14f;
        if (open <= 0)
            return;
        const count = 13 + cast(int) (10 * force), drawing = seed + cast(uint) (age * 24) * 53;
        const grown = height * (0.75f + 0.6f * force);
        const reach = Vec2(min(0.147f, (width * 0.62f + 0.5f) * grown), min(0.0735f, 1.15f * grown)) * (diagonal * open);
        foreach (layer; 0 .. 2)
        {
            const size = layer ? 0.86f : 1.0f;
            Vec2 rim(int i, bool spike)
            {
                const turn = (i + (spike ? 0.5f : 0) + 0.3f * chance(drawing + i)) / count * 6.2831853f;
                const far = spike ? 0.95f + 0.75f * chance(drawing + i * 3 + 1) : 0.6f;
                return centre + Vec2(cos(turn) * reach.x, sin(turn) * reach.y) * (far * size);
            }
            foreach (i; 0 .. count)
            {
                const a = rim(i, false), b = rim(i, true), c = rim((i + 1) % count, false);
                foreach (corner; [centre, a, c, a, b, c])
                    paint ~= FlatVertex(corner, layer ? inside : black);
            }
        }
    }
}

private float dot(Vec2 a, Vec2 b) pure nothrow @nogc @safe
{
    return a.x * b.x + a.y * b.y;
}

private Vec4 mixed(Vec4 a, Vec4 b, float share) pure nothrow @nogc @safe
{
    return a + (b - a) * share;
}

unittest // five blows at one moment do not cover each other, and keep their places
{
    import engine.scene.frame : Camera;

    const projection = Camera(Vec3(0, 0, 0)).projection(4 / 3.0f);
    auto numbers = new Number[5];
    foreach (i, ref one; numbers)
        one = Number(Vec3(10, 0, 0), "1,250", Vec4(1, 1, 1, 1), 0.1f * i, false, cast(uint) i, 0, 0.012f, 0.026f);
    foreach (moment; 0 .. 2)
        foreach (ref one; numbers)
        {
            one.age = moment * 0.2f;
            one.find(projection, Vec2(800, 600), numbers);
        }
    foreach (i, ref one; numbers)
        foreach (ref other; numbers[0 .. i])
            assert(abs(one.rest.x - other.rest.x) >= (one.width * one.height + other.width * other.height) * 0.55f - 1e-4
                || abs(one.rest.y - other.rest.y) >= (one.height + other.height) * 0.75f - 1e-4);
}

unittest // twice the blow is larger and stays longer, 14% of all health is the most, and in the end nothing is left
{
    import engine.scene.frame : Camera;

    assert(forceOf(3.5f) == 0.25f && forceOf(14) == 1 && forceOf(90) == 1);
    const projection = Camera(Vec3(0, 0, 0)).projection(4 / 3.0f);
    Number star = {Vec3(10, 0, 0), "120,000", Vec4(1, 1, 1, 1), 1, true, 7, 0.1f, 0.012f, 0.026f};
    FlatVertex[] open, none;
    star.find(projection, Vec2(800, 600), null);
    star.drawStar(open, 1);
    star.drawStar(none, 0);
    assert(open.length && !none.length);
    foreach (ref corner; open)              // of a diagonal of 1000, with the shaking
        assert(abs(corner.place.x - star.middle.x) < 300 && abs(corner.place.y - star.middle.y) < 165);
    Number light = {Vec3(10, 0, 0), "900", Vec4(1, 1, 1, 1), 0, light: 0.012f, heaviest: 0.026f}, heavy = {Vec3(10, 0, 0), "76,884", Vec4(1, 1, 1, 1), 1, light: 0.012f, heaviest: 0.026f};
    assert(abs(light.height - 0.012) < 1e-6 && abs(heavy.height - 0.026) < 1e-6 && abs(light.duration - 0.6) < 1e-6 && abs(heavy.duration - 1) < 1e-6);
    foreach (one; [light, heavy])
    {
        FlatVertex[] early, again, late;
        one.age = 0.1f;
        one.find(projection, Vec2(800, 600), null);
        one.draw(early);
        one.draw(again);
        assert(early.length > 0 && early.length % 3 == 0 && early == again);
        one.age = one.duration;
        one.draw(late);
        assert(late.length == 0);
    }
}
