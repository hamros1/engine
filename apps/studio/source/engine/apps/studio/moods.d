/// The moods of a place that has several: a sky and a light each, what drifts in its air, and the colours of all that is built there.
module engine.apps.studio.moods;

import engine.apps.studio.scenery : DaylightDef;
import engine.apps.studio.shapes : moodColours, moodPicture, paletteWidth;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : lerp, Vec3;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.render.renderer : Renderer;
import std.algorithm : clamp;

/// Each mood has the same twelve places in the same order, dark wood first, so that a world keeps its sense when its mood changes. After them comes the
/// colour of what glows.
@Table("mood_colours") struct MoodColourDef
{
    @Key @Numbered uint id;
    @Ref!DaylightDef uint mood;
    ubyte place;                /// from 1
    @MaxLength(24) string title;
    Vec3 colour;
}

/// One line for each colour that can be chosen: that one, darker, lighter, and then all of them, always the same.
TextureData paletteOf(const MoodColourDef[] rows, uint mood)
{
    Vec3[moodColours + 1] colours;
    foreach (ref row; rows)
        if (row.mood == mood)
            colours[row.place - 1] = row.colour;
    ubyte[] pixels;
    void put(Vec3 colour)
    {
        foreach (part; [colour.x, colour.y, colour.z])
            pixels ~= cast(ubyte)(clamp(part, 0.0f, 1.0f) * 255 + 0.5f);
        pixels ~= 255;
    }
    foreach (chosen; colours[0 .. moodColours])
    {
        put(chosen);
        put(chosen * 0.62f);
        put(lerp(chosen, Vec3(1, 1, 1), 0.22f));
        foreach (colour; colours)
            put(colour);
    }
    return TextureData(PixelFormat.rgba8, paletteWidth, moodColours, [pixels]);
}

/// From here on everything of moods is drawn in the colours of this one.
void paint(Renderer renderer, const MoodColourDef[] rows, uint mood)
{
    renderer.add(moodPicture, paletteOf(rows, mood), false, false);
}

/// How much further down its line is, for Instance.dye. From 0, as a piece names its colour.
float lineOf(uint dye) { return dye / float(moodColours); }

unittest // the second colour of the second mood: its line begins with it, then 62 of 100 of it, and in every line it stands in the fifth column
{
    const rows = [MoodColourDef(1, 1, 2, "", Vec3(1, 1, 1)), MoodColourDef(2, 2, 2, "", Vec3(0.4f, 0.2f, 0)), MoodColourDef(3, 2, 13, "", Vec3(1, 0, 0))];
    const picture = paletteOf(rows, 2);
    assert(picture.levels[0].length == 16 * 12 * 4);
    ubyte[] at(uint line, uint column) { return picture.levels[0][(line * 16 + column) * 4 .. (line * 16 + column) * 4 + 3].dup; }
    assert(at(1, 0) == [102, 51, 0] && at(1, 1) == [63, 32, 0] && at(7, 4) == [102, 51, 0] && at(7, 15) == [255, 0, 0]);
    assert(at(1, 2) == [136, 96, 56]);          // 0.4 * 0.78 + 0.22, and so on
}
