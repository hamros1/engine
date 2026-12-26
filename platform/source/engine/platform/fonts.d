/// Draws the letters of a font file.
module engine.platform.fonts;

public import engine.platform.freetype : drawGlyphs;

import engine.core.glyph : Glyphs;

static assert(is(typeof(drawGlyphs((const(ubyte)[]).init, 12u, "abc"d)) == Glyphs));

unittest // a font that nearly every system has: an M is wider than an i, both stand on the base line, and nonsense is refused
{
    import std.exception : assertThrown;
    import std.file : exists, read;
    import std.stdio : writeln;

    assertThrown(drawGlyphs([1, 2, 3], 12, "a"d));
    version (Windows)
        enum path = "C:/Windows/Fonts/arial.ttf";
    else
        enum path = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf";
    if (!exists(path))
    {
        writeln("SKIPPED: drawing letters needs ", path);
        return;
    }
    enum dchar nobody = 0xFFFE;         // the third letter is in no font
    const glyphs = drawGlyphs(cast(const(ubyte)[]) read(path), 20, ['M', 'i', nobody]);
    assert(glyphs.all.length == 2);
    const wide = glyphs.all[0], thin = glyphs.all[1];
    assert(wide.advance > 2 * thin.advance && wide.top == wide.height && wide.cover.length == wide.width * wide.height);
    assert(glyphs.ascent > 15 && glyphs.ascent < 22 && glyphs.descent > 3 && glyphs.descent < 7);
}
