/// Numbers and words that fly up over a place in the world.
module engine.client.worldtext;

import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : Quad;
import engine.scene.font : Font;
import std.algorithm : clamp, max;
import std.math : abs, round, sqrt;

enum NumberKind : ubyte { damage, critical, word }

/// WorldText.cpp. Heights are parts of the window's diagonal, as in WoW.
package struct Number
{
    enum float duration = 1.5f;

    Vec3 at;
    string text;
    Vec4 colour;
    NumberKind kind;
    float age = 0;
    private float shift = 0;            /// pixels above where it would be
    private bool placed, visible;
    private Vec2 middle, size;          /// in pixels, without the jump of a critical one

    /// Yards above where it began.
    float rise() const
    {
        return kind == NumberKind.critical ? 0 : age / duration * 2;
    }

    /// A critical one jumps to twice its size in the first tenth of its time, and back in the second.
    float height() const
    {
        const share = age / duration;
        if (kind != NumberKind.critical)
            return 0.018333333f;
        const jump = share < 0.1f ? 0.1f + share / 0.1f * 1.9f : share < 0.2f ? 2 - (share - 0.1f) / 0.1f : 1;
        return jump * 0.0275f;
    }

    float alpha() const
    {
        const fadesAt = kind == NumberKind.damage ? 0.76f : 1.0f;
        if (age < 0.15f)
            return age / duration;              // WoW divides by the whole time here, so that it jumps to full at 0.15 s
        return age < fadesAt ? 1 : 1 - (age - fadesAt) / (duration - fadesAt);
    }

    /// Where it is on the screen now. When it appears it looks for a free place above the others, and keeps that distance. WoW looks for a place
    /// too; this way of doing it is ours.
    void find(const Mat4 projection, Vec2 window, const ref Font font, const Number[] others)
    {
        const seen = projection * Vec4(at.x, at.y, at.z + rise, 1);
        visible = seen.w > 0 && font.height > 0;
        if (!visible)
            return;
        const diagonal = sqrt(window.x * window.x + window.y * window.y);
        const line = (kind == NumberKind.critical ? 0.0275f : 0.018333333f) * diagonal;
        middle = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y - shift);
        size = Vec2(font.widthOf(text) * line / font.height, line);
        if (placed)
            return;
        for (bool free = false; !free;)
        {
            free = true;
            foreach (ref other; others)
                if (other.placed && other.visible && abs(other.middle.x - middle.x) < (other.size.x + size.x) / 2
                    && abs(other.middle.y - middle.y) < (other.size.y + size.y) / 2 - 0.5f)
                {
                    const up = middle.y - (other.middle.y - (other.size.y + size.y) / 2);
                    middle.y -= up;
                    shift += up;
                    free = false;
                }
        }
        placed = true;
    }

    void draw(Vec2 window, const ref Font font, ref Quad[] quads) const
    {
        if (!visible)
            return;
        const diagonal = sqrt(window.x * window.x + window.y * window.y);
        const scale = height * diagonal / font.height, wide = font.widthOf(text) * scale, high = font.height * scale;
        const x = clamp(middle.x - wide / 2, 0, max(0, window.x - wide)), y = clamp(middle.y - high / 2, 0, max(0, window.y - high));
        const shadow = 0.002f * diagonal;
        void put(Vec2 corner, Vec4 colour)
        {
            Quad[] letters;
            font.write(text, Vec2(0, 0), colour, letters);
            foreach (ref quad; letters)
            {
                quad.place = Vec4(quad.place.x * scale + corner.x, quad.place.y * scale + corner.y, quad.place.z * scale + corner.x,
                    quad.place.w * scale + corner.y);
                quads ~= quad;
            }
        }
        put(Vec2(round(x + shadow), round(y + shadow)), Vec4(0, 0, 0, alpha / 2));
        put(Vec2(round(x), round(y)), Vec4(colour.x, colour.y, colour.z, alpha));
    }
}

unittest // three numbers at one moment stand above each other and stay so
{
    import engine.scene.font : Letter;
    import engine.scene.frame : Camera;

    Font font = {height: 20};
    font.letters['1'] = Letter(Vec4(0, 0, 1, 1), 0, 0, 10, 20, 10);
    const projection = Camera(Vec3(0, 0, 0)).projection(4 / 3.0f);
    auto numbers = new Number[3];
    foreach (ref one; numbers)
        one = Number(Vec3(10, 0, 0), "1");
    foreach (moment; 0 .. 2)
    {
        foreach (ref one; numbers)
        {
            one.age = moment;
            one.find(projection, Vec2(800, 600), font, numbers);
        }
        foreach (i; 1 .. 3)                     // a line is 0.018333 of the diagonal, 1000
            assert(abs(numbers[i - 1].middle.y - numbers[i].middle.y - 18.3333) < 0.01);
    }
}

unittest // a number: how it grows, rises and fades
{
    Number critical = {kind: NumberKind.critical};
    critical.age = 0.15;
    assert(abs(critical.height - 0.055) < 1e-6 && critical.alpha == 1 && critical.rise == 0);
    critical.age = 0.9;
    assert(abs(critical.height - 0.0275) < 1e-6);
    Number plain = {kind: NumberKind.damage};
    plain.age = 1.13;
    assert(abs(plain.alpha - 0.5) < 1e-5 && abs(plain.rise - 1.50667) < 1e-4);
}
