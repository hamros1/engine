/// WoW's light over the day: rows of colours and numbers, each with up to 16 times. A day has 2,880 half minutes.
module engine.formats.light;

import engine.assets.light : Light;
import engine.core.bytes : WireException;
import engine.core.math : lerp, Vec3;
import engine.formats.dbc : Dbc;

enum uint noon = 1440;

/// The set is a number of LightParams. The tables are LightIntBand and LightFloatBand.
Light lightAt(const Dbc colours, const Dbc numbers, uint set, uint time) pure @safe
{
    Vec3 colour(uint band)
    {
        Vec3 unpack(uint row, uint column)
        {
            const packed = colours.get!uint(row, column);
            return Vec3(packed >> 16 & 255, packed >> 8 & 255, packed & 255) / 255;
        }
        return valueAt!unpack(colours, set * 18 - 17 + band, time);
    }
    float number(uint band)
    {
        float plain(uint row, uint column)
        {
            return numbers.get!float(row, column);
        }
        return valueAt!plain(numbers, set * 6 - 5 + band, time);
    }

    Light light;
    light.sun = colour(0);
    light.ambient = colour(1);
    foreach (i, ref band; light.sky)
        band = colour(cast(uint) i + 2);
    light.fogEnd = number(0) / 36;      // stored in inches
    light.fogStart = light.fogEnd * number(1);
    light.towardsSun = towardsSun(time);
    return light;
}

/// Not where the sun stands in the sky: the light always comes from the same side and only rises and sinks a little.
private Vec3 towardsSun(uint time) pure nothrow @nogc @safe
{
    import std.math : abs, cos, PI, sin;

    // 127 degrees from straight up at midnight and noon, 110 at six and eighteen o'clock
    const half = time % 1440 / 720.0f;
    const fall = lerp(127.0f, 110.0f, half < 1 ? half : 2 - half) * float(PI) / 180;
    const side = 225 * float(PI) / 180;
    return Vec3(cos(side) * sin(fall), sin(side) * sin(fall), cos(fall)) * -1;
}

private auto valueAt(alias read)(const Dbc table, uint id, uint time)
{
    foreach (row; 0 .. table.rows)
    {
        if (table.get!uint(row, 0) != id)
            continue;
        const count = table.get!uint(row, 1);
        if (count == 0 || count > 16)
            throw new WireException("a row of light without times");
        uint before = count - 1, after = 0;     // round midnight, unless a time lies on both sides
        foreach (i; 0 .. count)
            if (table.get!uint(row, 2 + i) <= time)
            {
                before = i;
                after = (i + 1) % count;
            }
        const from = table.get!uint(row, 2 + before), to = table.get!uint(row, 2 + after);
        const span = (to + 2880 - from) % 2880, gone = (time + 2880 - from) % 2880;
        return lerp(read(row, 18 + before), read(row, 18 + after), span == 0 ? 0 : float(gone) / span);
    }
    throw new WireException("no such row of light");
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;

    /// Rows with two times, 720 and 2160. A colour is the band in red, then in green.
    private Dbc sample(uint rows, bool colours)
    {
        ByteWriter w;
        w.raw(['W', 'D', 'B', 'C']);
        foreach (value; [rows, 34u, 136u, 1u])
            w.put(value);
        foreach (row; 0 .. rows)
        {
            foreach (value; [row + 1, 2u, 720u, 2160u])
                w.put(value);
            foreach (i; 4 .. 18)
                w.put(0u);
            if (colours)
            {
                w.put(row << 16);
                w.put(row << 8);
            }
            else
            {
                w.put(row == 0 ? 3600f : 0.5f);
                w.put(row == 0 ? 7200f : 0.5f);
            }
            foreach (i; 20 .. 34)
                w.put(0u);
        }
        w.put(ubyte(0));
        return Dbc(w.bytes);
    }
}

unittest // at a stored time, half way, and half way round midnight
{
    import engine.core.math : length;
    import std.math : abs;

    const colours = sample(18, true), numbers = sample(6, false);
    const morning = lightAt(colours, numbers, 1, 720);
    assert(morning.sky[0] == Vec3(2, 0, 0) / 255 && morning.fogEnd == 100 && morning.fogStart == 50);
    const middle = lightAt(colours, numbers, 1, noon);
    assert(length(middle.sky[5] - Vec3(3.5, 3.5, 0) / 255) < 1e-6 && middle.fogEnd == 150);
    assert(length(lightAt(colours, numbers, 1, 0).ambient - Vec3(0.5, 0.5, 0) / 255) < 1e-6);
    // 37 degrees above the horizon, from the side where x and y grow
    assert(abs(middle.towardsSun.z - 0.6018) < 1e-3 && abs(middle.towardsSun.x - 0.5647) < 1e-3 && middle.towardsSun.y > 0.56);
}
