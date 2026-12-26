/// Fonts through FreeType, which WoW uses too. The same library and the same letters on every system.
module engine.platform.freetype;

import core.stdc.config : c_long, c_ulong;
import engine.core.glyph : Glyph, Glyphs, pairOf;
import std.conv : text;

/// Draws these letters of a font file at that height in pixels, without hinting, as WoW does. Letters that the font lacks are left out.
Glyphs drawGlyphs(const(ubyte)[] file, uint height, const(dchar)[] letters)
{
    void* library;
    check(FT_Init_FreeType(&library), "start");
    scope (exit)
        FT_Done_FreeType(library);
    Face* face;
    check(FT_New_Memory_Face(library, file.ptr, cast(c_long) file.length, 0, &face), "read the font");
    scope (exit)
        FT_Done_Face(face);
    check(FT_Set_Pixel_Sizes(face, 0, height), "use that size");

    Glyphs result;
    result.ascent = float(height) * face.ascender / face.unitsPerEm;
    result.descent = -float(height) * face.descender / face.unitsPerEm;
    uint[] indices;
    foreach (letter; letters)
    {
        const index = FT_Get_Char_Index(face, letter);
        if (index == 0)
            continue;
        enum render = 4, noHinting = 2, noBitmap = 8;
        check(FT_Load_Glyph(face, index, render | noHinting | noBitmap), "draw a letter");
        const slot = face.glyph;
        Glyph glyph = {code: letter, left: slot.left, top: slot.top, width: slot.bitmap.width, height: slot.bitmap.rows};
        glyph.advance = slot.advanceX / 64.0f;
        foreach (row; 0 .. slot.bitmap.rows)
        {
            const start = slot.bitmap.buffer + ptrdiff_t(row) * slot.bitmap.pitch;
            glyph.cover ~= start[0 .. slot.bitmap.width];
        }
        result.all ~= glyph;
        indices ~= index;
    }
    foreach (i, left; indices)
        foreach (j, right; indices)
        {
            c_long[2] way;
            enum unfitted = 1;
            if (FT_Get_Kerning(face, left, right, unfitted, &way) == 0 && way[0])
                result.kerning[pairOf(result.all[i].code, result.all[j].code)] = way[0] / 64.0f;
        }
    return result;
}

private void check(int error, string what)
{
    if (error)
        throw new Exception(text("FreeType could not ", what, ": error ", error));
}

// The beginnings of FreeType's public records on a 64-bit system, as far as they are used. Its long has 64 bits on Linux and 32 on Windows
private struct Face
{
    c_long faces, index, flags, style, glyphs;
    const(char)* family, styleName;
    int fixedSizes;
    void* availableSizes;
    int charmaps;
    void* charmapList;
    void*[2] generic;
    c_long[4] box;
    ushort unitsPerEm;
    short ascender, descender, height, maxWidth, maxHeight, underline, underlineThickness;
    Slot* glyph;
    Size* size;
}

private struct Size
{
    void* face;
    void*[2] generic;
    ushort wide, high;
    c_long scaleX, scaleY;
}

private struct Bitmap
{
    uint rows, width;
    int pitch;
    const(ubyte)* buffer;
    ushort greys;
    ubyte pixelMode, paletteMode;
    void* palette;
}

private struct Slot
{
    void* library, face, next;
    uint index;
    void*[2] generic;
    c_long[8] metrics;
    c_long linearX, linearY, advanceX, advanceY;
    uint format;
    Bitmap bitmap;
    int left, top;
}

private extern (C) nothrow @nogc
{
    int FT_Init_FreeType(void** library);
    int FT_Done_FreeType(void* library);
    int FT_New_Memory_Face(void* library, const(ubyte)* file, c_long length, c_long index, Face** face);
    int FT_Done_Face(Face* face);
    int FT_Set_Pixel_Sizes(Face* face, uint width, uint height);
    uint FT_Get_Char_Index(Face* face, c_ulong letter);
    int FT_Load_Glyph(Face* face, uint index, int flags);
    int FT_Get_Kerning(Face* face, uint left, uint right, uint mode, c_long[2]* way);
}
