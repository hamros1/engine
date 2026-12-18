/// Writes a picture as a PNG file.
module engine.apps.studio.png;

import std.bitmanip : nativeToBigEndian;
import std.digest.crc : crc32Of;
import std.zlib : compress;

/// Four bytes a pixel, the top row first. The alpha is left out.
ubyte[] toPng(const(ubyte)[] pixels, uint width, uint height)
{
    ubyte[] rows;
    rows.reserve(size_t(height) * (width * 3 + 1));
    foreach (y; 0 .. height)
    {
        rows ~= 0;
        foreach (x; 0 .. width)
            rows ~= pixels[(size_t(y) * width + x) * 4 .. (size_t(y) * width + x) * 4 + 3];
    }
    ubyte[] header = nativeToBigEndian(width).dup ~ nativeToBigEndian(height).dup ~ cast(ubyte[])[8, 2, 0, 0, 0];
    return cast(ubyte[]) "\x89PNG\r\n\x1A\n".dup ~ chunk("IHDR", header) ~ chunk("IDAT", cast(ubyte[]) compress(rows)) ~ chunk("IEND", null);
}

private ubyte[] chunk(string name, const(ubyte)[] content)
{
    const all = cast(const(ubyte)[]) name ~ content;
    const check = crc32Of(all);
    return nativeToBigEndian(cast(uint) content.length).dup ~ all ~ [check[3], check[2], check[1], check[0]];
}

unittest // the end of every PNG file, as the standard gives it
{
    assert(chunk("IEND", null) == [0, 0, 0, 0, 'I', 'E', 'N', 'D', 0xAE, 0x42, 0x60, 0x82]);
}
