/// WoW's pictures. Compressed ones are copied as they are, others become plain pixels.
module engine.formats.blp;

import engine.assets.texture : PixelFormat, sideOf, sizeOf, TextureData;
import engine.core.bytes : ByteReader, WireException;
import engine.formats.foreign : at;

private enum maxSide = 4096;

TextureData readBlp(const(ubyte)[] file) pure @safe
{
    auto reader = ByteReader(file);
    if (reader.take(4) != "BLP2" || reader.get!uint != 1)
        throw new WireException("not a BLP2 picture");
    const encoding = reader.get!ubyte, alphaBits = reader.get!ubyte, kind = reader.get!ubyte;
    reader.get!ubyte;
    const width = reader.get!uint, height = reader.get!uint;
    if (width == 0 || height == 0 || width > maxSide || height > maxSide)
        throw new WireException("a picture of an impossible size");
    uint[16] offsets, sizes;
    foreach (ref offset; offsets)
        offset = reader.get!uint;
    foreach (ref size; sizes)
        size = reader.get!uint;

    TextureData result;
    result.width = width;
    result.height = height;
    result.format = formatOf(encoding, alphaBits, kind);
    foreach (level; 0 .. 16)
    {
        if (offsets[level] == 0 || sizes[level] == 0)
            break;
        const w = sideOf(width, level), h = sideOf(height, level);
        auto stored = at(file, offsets[level]);
        if (encoding == 2)
            result.levels ~= stored.take(sizeOf(result.format, w, h)).idup;
        else if (encoding == 1)
            result.levels ~= fromPalette(file, stored, size_t(w) * h, alphaBits);
        else
            result.levels ~= fromRaw(stored, size_t(w) * h);
        if (w == 1 && h == 1)
            break;
    }
    if (result.levels.length == 0)
        throw new WireException("a picture without a picture");
    return result;
}

private PixelFormat formatOf(ubyte encoding, ubyte alphaBits, ubyte kind) pure @safe
{
    if (alphaBits != 0 && alphaBits != 1 && alphaBits != 4 && alphaBits != 8)
        throw new WireException("an unknown number of alpha bits");
    if (encoding == 1 || encoding == 3)
        return PixelFormat.rgba8;
    if (encoding == 2 && kind == 0)
        return alphaBits ? PixelFormat.bc1Cutout : PixelFormat.bc1;
    if (encoding == 2 && kind == 1)
        return PixelFormat.bc2;
    if (encoding == 2 && kind == 7)
        return PixelFormat.bc3;
    throw new WireException("an unknown picture encoding");
}

/// One byte a pixel names a colour; then all alpha values, the lowest bits of a byte first.
private const(ubyte)[] fromPalette(const(ubyte)[] file, ref ByteReader stored, size_t count, ubyte alphaBits) pure @safe
{
    auto palette = at(file, 148).take(1024);
    const indices = stored.take(count);
    const alpha = stored.take((count * alphaBits + 7) / 8);
    auto pixels = new ubyte[count * 4];
    foreach (i, index; indices)
    {
        pixels[i * 4] = palette[index * 4 + 2];
        pixels[i * 4 + 1] = palette[index * 4 + 1];
        pixels[i * 4 + 2] = palette[index * 4];
        ubyte a = 255;
        if (alphaBits == 8)
            a = alpha[i];
        else if (alphaBits == 4)
            a = cast(ubyte)((alpha[i / 2] >> (i % 2 * 4) & 15) * 17);
        else if (alphaBits == 1)
            a = alpha[i / 8] >> (i % 8) & 1 ? 255 : 0;
        pixels[i * 4 + 3] = a;
    }
    return pixels;
}

private const(ubyte)[] fromRaw(ref ByteReader stored, size_t count) pure @safe
{
    auto pixels = stored.take(count * 4).dup;
    foreach (i; 0 .. count)
    {
        const blue = pixels[i * 4];
        pixels[i * 4] = pixels[i * 4 + 2];
        pixels[i * 4 + 2] = blue;
    }
    return pixels;
}

version (unittest)
{
    import std.exception : assertThrown;

    private immutable(ubyte)[] picture(ubyte encoding, ubyte alphaBits, ubyte kind, uint width, uint height, const ubyte[][] levels)
    {
        import engine.core.bytes : ByteWriter;

        ByteWriter w;
        w.raw(['B', 'L', 'P', '2', 1, 0, 0, 0, encoding, alphaBits, kind, 1]);
        w.put(width);
        w.put(height);
        uint offset = 148 + 1024;
        foreach (i; 0 .. 16)
        {
            w.put(i < levels.length ? offset : 0);
            offset += i < levels.length ? cast(uint) levels[i].length : 0;
        }
        foreach (i; 0 .. 16)
            w.put(i < levels.length ? cast(uint) levels[i].length : 0);
        foreach (i; 0 .. 256)       // blue i, green 2, red 1
            w.raw([cast(ubyte) i, 2, 1, 99]);
        foreach (level; levels)
            w.raw(level);
        return w.bytes.idup;
    }
}

unittest // a palette with 8, 4, 1 and no bits of alpha
{
    assert(readBlp(picture(1, 8, 8, 2, 1, [[5, 6, 70, 80], [7, 9]])).levels == [[1, 2, 5, 70, 1, 2, 6, 80], [1, 2, 7, 9]]);
    assert(readBlp(picture(1, 4, 8, 2, 1, [[5, 6, 0xF1]])).levels == [[1, 2, 5, 17, 1, 2, 6, 255]]);
    assert(readBlp(picture(1, 1, 8, 2, 1, [[5, 6, 0b10]])).levels == [[1, 2, 5, 0, 1, 2, 6, 255]]);
    assert(readBlp(picture(1, 0, 8, 2, 1, [[5, 6]])).levels == [[1, 2, 5, 255, 1, 2, 6, 255]]);
}

unittest // raw pixels change blue and red; blocks stay as they are
{
    assert(readBlp(picture(3, 8, 0, 1, 1, [[10, 20, 30, 40]])).levels == [[30, 20, 10, 40]]);
    const ubyte[] block = [1, 2, 3, 4, 5, 6, 7, 8];
    const plain = readBlp(picture(2, 0, 0, 4, 4, [block, block, block]));
    assert(plain.format == PixelFormat.bc1 && plain.levels == [block, block, block]);
    assert(readBlp(picture(2, 1, 0, 4, 4, [block])).format == PixelFormat.bc1Cutout);
    assert(readBlp(picture(2, 8, 1, 4, 4, [block ~ block])).format == PixelFormat.bc2);
    assert(readBlp(picture(2, 8, 7, 4, 4, [block ~ block])).format == PixelFormat.bc3);
}

unittest // shortened and wrong files
{
    const whole = picture(1, 8, 8, 2, 1, [[5, 6, 70, 80], [7, 9]]);
    foreach (length; 0 .. whole.length)
        assertThrown!WireException(readBlp(whole[0 .. length]));
    assertThrown!WireException(readBlp(picture(2, 0, 3, 4, 4, [new ubyte[16]])));
    assertThrown!WireException(readBlp(picture(1, 0, 0, 0, 4, [new ubyte[16]])));
    assertThrown!WireException(readBlp(picture(1, 0, 0, 1 << 20, 1 << 20, [new ubyte[16]])));
    assertThrown!WireException(readBlp(picture(1, 0, 0, 4, 4, [])));
}
