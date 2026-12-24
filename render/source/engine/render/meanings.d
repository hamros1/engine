/// What the words of assets mean to the graphics card.
module engine.render.meanings;

import engine.assets.model : Blend;
import engine.assets.texture : PixelFormat;
import engine.gpu.gpu : BlendMode, TextureFormat;

package TextureFormat formatOf(PixelFormat format) pure nothrow @nogc @safe
{
    final switch (format)
    {
    case PixelFormat.rgba8: return TextureFormat.rgba8;
    case PixelFormat.bc1: return TextureFormat.bc1;
    case PixelFormat.bc1Cutout: return TextureFormat.bc1Cutout;
    case PixelFormat.bc2: return TextureFormat.bc2;
    case PixelFormat.bc3: return TextureFormat.bc3;
    }
}

package BlendMode blendOf(Blend blend) pure nothrow @nogc @safe
{
    final switch (blend)
    {
    case Blend.opaque:
    case Blend.cutout: return BlendMode.none;
    case Blend.alpha: return BlendMode.alpha;
    case Blend.add: return BlendMode.add;
    case Blend.addAlpha: return BlendMode.addAlpha;
    case Blend.multiply: return BlendMode.multiply;
    case Blend.multiplyTwice: return BlendMode.multiplyTwice;
    }
}
