/// Sounds in WAV files, with whole numbers of 8 or 16 bits.
module engine.formats.wav;

import engine.assets.sound : SoundData;
import engine.core.bytes : ByteReader, WireException;

SoundData readWav(const(ubyte)[] file) pure @safe
{
    auto reader = ByteReader(file);
    if (reader.take(4) != "RIFF")
        throw new WireException("not a WAV file");
    reader.get!uint;                // the size of the whole, which many files have wrong
    if (reader.take(4) != "WAVE")
        throw new WireException("not a WAV file");
    SoundData sound;
    uint bits;
    while (reader.remaining >= 8)
    {
        const name = reader.take(4);
        const size = reader.get!uint;
        if (name == "data")
        {
            if (bits == 0)
                throw new WireException("a WAV file with sound before its format");
            // some files promise a little more than they have
            const there = size < reader.remaining ? size : reader.remaining;
            sound.samples = samplesOf(reader.take(there), bits, sound.channels);
            return sound;
        }
        auto part = ByteReader(reader.take(size));
        if (size % 2 && reader.remaining)
            reader.get!ubyte;
        if (name != "fmt ")
            continue;
        if (part.get!ushort != 1)
            throw new WireException("a WAV file that is compressed");
        sound.channels = part.get!ushort;
        sound.rate = part.get!uint;
        part.get!uint;
        part.get!ushort;
        bits = part.get!ushort;
        if (sound.channels < 1 || sound.channels > 2 || sound.rate < 4_000 || sound.rate > 192_000 || bits != 8 && bits != 16)
            throw new WireException("a WAV file of a kind that we do not read");
    }
    throw new WireException("a WAV file without sound");
}

private immutable(short)[] samplesOf(const(ubyte)[] bytes, uint bits, uint channels) pure @safe
{
    const count = bytes.length / (bits / 8) / channels * channels;
    auto samples = new short[count];
    foreach (i, ref sample; samples)
        sample = bits == 8 ? cast(short)((bytes[i] - 128) * 256) : cast(short)(bytes[i * 2] | bytes[i * 2 + 1] << 8);
    return samples.idup;
}

@safe pure unittest
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    static ubyte[] made(ushort encoding, ushort channels, ushort bits, const ubyte[] data, uint promised)
    {
        ByteWriter w;
        w.raw(['R', 'I', 'F', 'F']);
        w.put(0u);
        w.raw(['W', 'A', 'V', 'E', 'j', 'u', 'n', 'k']);
        w.put(1u);
        w.raw([9, 0]);              // parts have an even size
        w.raw(['f', 'm', 't', ' ']);
        w.put(16u);
        w.put(encoding);
        w.put(channels);
        w.put(22_050u);
        w.put(0u);
        w.put(ushort(0));
        w.put(bits);
        w.raw(['d', 'a', 't', 'a']);
        w.put(promised);
        w.raw(data);
        return w.bytes.dup;
    }

    const sound = readWav(made(1, 1, 16, [1, 0, 0xFF, 0xFF, 0, 0x80], 6));
    assert(sound.rate == 22_050 && sound.frames == 3 && sound.samples == [1, -1, -32_768]);
    assert(readWav(made(1, 1, 8, [128, 0, 255], 99)).samples == [0, -32_768, 32_512]);
    assert(readWav(made(1, 2, 16, [1, 0, 2, 0, 3, 0], 6)).frames == 1);             // half a frame is left out
    assertThrown!WireException(readWav(made(2, 1, 16, [1, 0], 2)));
    assertThrown!WireException(readWav(made(1, 3, 16, [1, 0], 2)));
    const whole = made(1, 1, 16, [1, 0], 2);
    foreach (length; 0 .. whole.length - 2)
        assertThrown!WireException(readWav(whole[0 .. length]));
}
