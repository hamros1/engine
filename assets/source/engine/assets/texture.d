/// A picture with its smaller copies, ready for the graphics card.
module engine.assets.texture;

enum PixelFormat : ubyte
{
    rgba8,
    bc1,        /// 4 bits a pixel, opaque
    bc1Cutout,  /// the same with pixels that are either there or not
    bc2,        /// 8 bits a pixel, coarse alpha
    bc3,        /// 8 bits a pixel, smooth alpha
}

struct TextureData
{
    PixelFormat format;
    uint width, height;
    /// The largest first, each half as wide and high as the one before. The first row is the top of the picture.
    const(ubyte)[][] levels;
}

/// Bytes of one picture of that size.
size_t sizeOf(PixelFormat format, uint width, uint height) pure nothrow @nogc @safe
{
    const size_t blocks = size_t((width + 3) / 4) * ((height + 3) / 4);
    final switch (format)
    {
    case PixelFormat.rgba8:
        return size_t(width) * height * 4;
    case PixelFormat.bc1:
    case PixelFormat.bc1Cutout:
        return blocks * 8;
    case PixelFormat.bc2:
    case PixelFormat.bc3:
        return blocks * 16;
    }
}

/// Width or height of a level.
uint sideOf(uint side, size_t level) pure nothrow @nogc @safe
{
    const smaller = side >> level;
    return smaller ? smaller : 1;
}

@safe pure unittest
{
    assert(sizeOf(PixelFormat.rgba8, 8, 2) == 64);
    assert(sizeOf(PixelFormat.bc1, 8, 8) == 32 && sizeOf(PixelFormat.bc3, 8, 8) == 64);
    assert(sizeOf(PixelFormat.bc1, 1, 1) == 8 && sizeOf(PixelFormat.bc2, 5, 4) == 32);
    assert(sideOf(256, 0) == 256 && sideOf(256, 3) == 32 && sideOf(2, 5) == 1);
}
