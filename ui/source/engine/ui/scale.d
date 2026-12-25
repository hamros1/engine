/// How large a unit of the interface is in a window.
module engine.ui.scale;

import std.algorithm : clamp;

/// Units to the pixels of a window that is this high: WoW's automatic scale, at least 0.9 of the height. A player's own choice comes with the settings.
float pixelsPerUnit(float windowHeight) pure nothrow @nogc @safe
{
    return windowHeight / 768 * clamp(768 / windowHeight, 0.9f, 1.0f);
}

/// Pixels of a unit for what hangs over units in the world.
float pixelsInWorld(float width, float height) pure nothrow @nogc @safe
{
    import std.math : sqrt;

    return sqrt(width * width + height * height) / 1280;
}

@safe unittest // WoW's automatic scale: one to one up to 768 lines, 0.9 of it above 853
{
    assert(pixelsPerUnit(768) == 1 && pixelsPerUnit(800) > 0.9999 && pixelsPerUnit(800) < 1.0001);
    assert(pixelsPerUnit(1080) > 1.2655 && pixelsPerUnit(1080) < 1.2657);
}
