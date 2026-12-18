/// A font at one size: one picture with all its letters, and where each goes. The rules are WoW's (GxuFontFont.cpp, GxuFontTextureCache.cpp).
module engine.scene.font;

import engine.core.glyph : Glyph, Glyphs, pairOf;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : Quad;
import engine.scene.frame : AssetId;
import std.algorithm : max, min;
import std.math : ceil, floor;

struct Letter
{
    Vec4 part;              /// of the picture
    float left = 0, top = 0, width = 0, height = 0;     /// from the pen and the top of the line, in pixels
    float advance = 0;
}

struct Font
{
    AssetId picture;
    float height = 0;       /// of a line, in pixels
    Letter[dchar] letters;
    float[ulong] kerning;

    /// From this letter's pen to the next one's: always whole pixels, and at least one between two letters.
    float step(dchar letter, dchar next) const @safe
    {
        const found = letter in letters;
        if (!found)
            return 0;
        return ceil(floor(found.advance) + 1 + min(0, kerning.get(pairOf(letter, next), 0)));
    }

    float widthOf(const(char)[] text) const @safe
    {
        float width = 0;
        dchar before = 0;
        foreach (dchar letter; text)
        {
            if (before)
                width += step(before, letter);
            before = letter;
        }
        return before ? width + step(before, 0) : 0;
    }

    /// Adds a line of text whose upper left corner is there.
    void write(const(char)[] text, Vec2 at, Vec4 colour, ref Quad[] quads) const @safe
    {
        float pen = at.x;
        dchar before = 0;
        foreach (dchar letter; text)
        {
            if (before)
                pen += step(before, letter);
            before = letter;
            const found = letter in letters;
            if (!found || found.width == 0)
                continue;
            const left = pen + found.left, top = at.y + found.top;
            Quad quad = {place: Vec4(left, top, left + found.width, top + found.height), part: found.part, colour: colour, picture: picture};
            quads ~= quad;
        }
    }
}

/// The picture of a font, four bytes a pixel.
struct Sheet
{
    uint width, height;
    ubyte[] pixels;
}

/// Puts all letters into one picture. Rings is 0, 1 for WoW's outline or 2 for its thick one, whose second ring is half as strong.
Font makeFont(const Glyphs glyphs, uint pixels, uint rings, AssetId picture, out Sheet sheet) @safe
{
    enum uint wide = 512;
    Font font = {picture: picture, height: pixels};
    foreach (pair, way; glyphs.kerning)
        font.kerning[pair] = way;
    const base = floor(pixels * glyphs.ascent / (glyphs.ascent + glyphs.descent) + 0.5f);

    sheet.width = wide;
    uint x = 1, y = 1, tallest;
    uint[2][] corners;
    foreach (ref glyph; glyphs.all)
    {
        const width = glyph.width + 2 * rings, height = glyph.height + 2 * rings;
        if (x + width + 1 > wide)
        {
            x = 1;
            y += tallest + 1;
            tallest = 0;
        }
        corners ~= [x, y];
        x += width + 1;
        tallest = max(tallest, height);
    }
    sheet.height = y + tallest + 1;
    sheet.pixels.length = size_t(wide) * sheet.height * 4;

    foreach (i, ref glyph; glyphs.all)
    {
        Letter letter = {advance: glyph.advance, left: glyph.left - float(rings), top: base - glyph.top - rings};
        if (glyph.width && glyph.height)
        {
            letter.width = glyph.width + 2 * rings;
            letter.height = glyph.height + 2 * rings;
            paint(glyph, rings, corners[i], sheet);
            const corner = corners[i];
            letter.part = Vec4(corner[0] / float(wide), corner[1] / float(sheet.height), (corner[0] + letter.width) / wide,
                (corner[1] + letter.height) / sheet.height);
        }
        font.letters[glyph.code] = letter;
    }
    return font;
}

/// White letters with black rings, so that a colour laid over them leaves the rings black.
private void paint(const ref Glyph glyph, int rings, uint[2] corner, ref Sheet sheet) @safe
{
    int cover(int x, int y)
    {
        return x < 0 || y < 0 || x >= glyph.width || y >= glyph.height ? 0 : glyph.cover[y * glyph.width + x];
    }
    foreach (y; 0 .. cast(int) glyph.height + 2 * rings)
        foreach (x; 0 .. cast(int) glyph.width + 2 * rings)
        {
            const own = cover(x - rings, y - rings);
            int ring;
            foreach (dy; -rings .. rings + 1)
                foreach (dx; -rings .. rings + 1)
                {
                    const inner = dx >= -1 && dx <= 1 && dy >= -1 && dy <= 1;
                    ring = max(ring, cover(x - rings + dx, y - rings + dy) * (inner ? 15 : 7) / 15);
                }
            const alpha = rings ? own + ring * (255 - own) / 255 : own;
            const white = !rings ? 255 : alpha ? own * 255 / alpha : 0;
            const at = (size_t(corner[1] + y) * sheet.width + corner[0] + x) * 4;
            sheet.pixels[at .. at + 3] = cast(ubyte) white;
            sheet.pixels[at + 3] = cast(ubyte) alpha;
        }
}

version (unittest)
{
    private Glyphs two() @safe
    {
        const ubyte[] dot = [255];
        Glyphs glyphs = {ascent: 12, descent: 4};
        glyphs.all = [Glyph('a', 0, 1, 1, 1, 5.7, dot), Glyph('b', 1, 1, 1, 1, 6, dot), Glyph(' ', 0, 0, 0, 0, 3)];
        glyphs.kerning[pairOf('a', 'b')] = -1.5;
        glyphs.kerning[pairOf('b', 'a')] = 2;
        return glyphs;
    }
}

@safe unittest // steps are whole pixels; only kerning that brings letters together counts
{
    Sheet sheet;
    const font = makeFont(two, 16, 0, AssetId(5), sheet);
    assert(font.step('a', 'a') == 6 && font.step('a', 'b') == 5 && font.step('b', 'a') == 7 && font.step('?', 'a') == 0);
    assert(font.widthOf("ab a") == 5 + 7 + 4 + 6);
    Quad[] quads;
    font.write("ab ", Vec2(100, 50), Vec4(1, 0, 0, 1), quads);
    // the base line is 12 of 16 pixels down, and the dot stands on it
    assert(quads.length == 2 && quads[0].place == Vec4(100, 61, 101, 62) && quads[1].place == Vec4(106, 61, 107, 62));
}

@safe unittest // one ring around a dot is black and solid, the second half as strong
{
    Sheet sheet;
    const font = makeFont(two, 16, 2, AssetId(5), sheet);
    const letter = font.letters['a'];
    assert(letter.width == 5 && letter.left == -2 && letter.top == 9);
    ubyte[4] at(uint x, uint y) @safe
    {
        const i = ((1 + y) * sheet.width + 1 + x) * 4;
        return [sheet.pixels[i], sheet.pixels[i + 1], sheet.pixels[i + 2], sheet.pixels[i + 3]];
    }
    assert(at(2, 2) == [255, 255, 255, 255] && at(1, 1) == [0, 0, 0, 255] && at(0, 2) == [0, 0, 0, 119]);
}
