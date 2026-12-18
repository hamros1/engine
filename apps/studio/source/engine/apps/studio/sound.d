/// The sounds of a fight, from the developer's own WoW files.
module engine.apps.studio.sound;

import engine.apps.studio.tables : LookTables;
import engine.assets.files : FileSource;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.sounds : SoundTables;
import engine.client.speaker : Speaker;
import engine.formats.wav : readWav;
import engine.platform.audio : audioRate;

SoundTables soundsOf(const LookTables tables)
{
    return SoundTables(tables.spellSounds, tables.weaponSounds, tables.armourSounds, tables.fizzleSounds, tables.eventSounds);
}

Speaker speakerOf(Mixer mixer, FileSource files, const LookTables tables)
{
    auto read = new SoundData[][](tables.sounds.length);
    SoundData[string] done;
    foreach (ref row; tables.soundFiles)
    {
        if (row.file !in done)
            done[row.file] = readWav(files.read(row.file));
        read[row.sound.value - 1] ~= done[row.file];
    }
    return new Speaker(mixer, tables.sounds, tables.soundGroups, read);
}

/// What was mixed, as a WAV file.
ubyte[] toWav(const(float)[] samples)
{
    import std.bitmanip : nativeToLittleEndian;

    ubyte[] number(T)(T value)
    {
        return nativeToLittleEndian(value).dup;
    }
    const size = cast(uint) samples.length * 2;
    auto file = cast(ubyte[]) "RIFF".dup ~ number(size + 36) ~ cast(ubyte[]) "WAVEfmt ".dup ~ number(16u) ~ number(ushort(1)) ~ number(ushort(2))
        ~ number(audioRate) ~ number(audioRate * 4) ~ number(ushort(4)) ~ number(ushort(16)) ~ cast(ubyte[]) "data".dup ~ number(size);
    file.reserve(file.length + size);
    foreach (sample; samples)
        file ~= nativeToLittleEndian(cast(short)(sample * 32_767))[];
    return file;
}

unittest // the reader understands what was written
{
    const sound = readWav(toWav([0, 1, -1, 0.5]));
    assert(sound.rate == audioRate && sound.channels == 2 && sound.samples == [0, 32_767, -32_767, 16_383]);
}
