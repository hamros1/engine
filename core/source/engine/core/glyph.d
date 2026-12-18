/// The letters of a font at one size, as the system draws them.
module engine.core.glyph;

/// All numbers are in pixels.
struct Glyph
{
    dchar code;
    int left, top;                  /// from the pen to the picture's left side, and from the base line up to its top
    uint width, height;
    float advance = 0;              /// to the next letter's pen
    const(ubyte)[] cover;           /// 0 to 255, row by row from the top
}

struct Glyphs
{
    float ascent = 0, descent = 0;  /// above and below the base line, both positive
    const(Glyph)[] all;
    float[ulong] kerning;           /// by pair: the left letter times 2^32 plus the right one
}

ulong pairOf(dchar left, dchar right) pure nothrow @nogc @safe
{
    return ulong(left) << 32 | right;
}
