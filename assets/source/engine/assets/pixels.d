/// Pictures of plain pixels, four bytes each: putting one on another, and making smaller copies.
module engine.assets.pixels;

import engine.assets.texture : PixelFormat, sideOf, TextureData;

struct Pixels
{
    uint width, height;
    ubyte[] bytes;

    this(uint width, uint height) pure nothrow @safe
    {
        this.width = width;
        this.height = height;
        bytes = new ubyte[size_t(width) * height * 4];
    }

    /// Puts the picture there, as large as asked for, by its alpha. The picture must be plain pixels.
    void paste(const TextureData picture, uint left, uint top, uint w, uint h) pure @safe
    in (picture.format == PixelFormat.rgba8 && left + w <= width && top + h <= height)
    {
        const source = picture.levels[0];
        foreach (y; 0 .. h)
            foreach (x; 0 .. w)
            {
                const from = (size_t(y * picture.height / h) * picture.width + x * picture.width / w) * 4;
                const to = (size_t(top + y) * width + left + x) * 4;
                const uint alpha = source[from + 3];
                foreach (i; 0 .. 3)
                    bytes[to + i] = cast(ubyte)((source[from + i] * alpha + bytes[to + i] * (255 - alpha) + 127) / 255);
                if (alpha > bytes[to + 3])
                    bytes[to + 3] = cast(ubyte) alpha;
            }
    }

    /// With all smaller copies.
    TextureData finished() const pure @safe
    {
        auto result = TextureData(PixelFormat.rgba8, width, height, [bytes.dup]);
        for (uint level = 1; (width | height) >> level; level++)
            result.levels ~= half(result.levels[$ - 1], sideOf(width, level - 1), sideOf(height, level - 1));
        return result;
    }
}

private ubyte[] half(const(ubyte)[] from, uint width, uint height) pure @safe
{
    const w = width > 1 ? width / 2 : 1, h = height > 1 ? height / 2 : 1;
    auto result = new ubyte[size_t(w) * h * 4];
    foreach (y; 0 .. h)
        foreach (x; 0 .. w)
            foreach (i; 0 .. 4)
            {
                uint sum = 2;
                foreach (dy; 0 .. 2)
                    foreach (dx; 0 .. 2)
                    {
                        const sx = x * 2 + dx < width ? x * 2 + dx : width - 1, sy = y * 2 + dy < height ? y * 2 + dy : height - 1;
                        sum += from[(size_t(sy) * width + sx) * 4 + i];
                    }
                result[(size_t(y) * w + x) * 4 + i] = cast(ubyte)(sum / 4);
            }
    return result;
}

@safe pure unittest // a picture of one pixel, stretched over the right half
{
    auto all = Pixels(4, 2);
    all.paste(TextureData(PixelFormat.rgba8, 1, 1, [[200, 100, 0, 255]]), 2, 0, 2, 2);
    assert(all.bytes[0 .. 8] == [0, 0, 0, 0, 0, 0, 0, 0] && all.bytes[8 .. 12] == [200, 100, 0, 255]);
    all.paste(TextureData(PixelFormat.rgba8, 1, 1, [[0, 0, 100, 51]]), 3, 0, 1, 1);     // a fifth
    assert(all.bytes[12 .. 16] == [160, 80, 20, 255]);

    const done = all.finished;
    assert(done.levels.length == 3 && done.levels[1].length == 8 && done.levels[2].length == 4);
    assert(done.levels[1][0 .. 4] == [0, 0, 0, 0] && done.levels[1][4 .. 8] == [190, 95, 5, 255]);
}
