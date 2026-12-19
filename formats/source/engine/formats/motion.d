/// The bones of WoW's models and their clips. Some clips lie in files of their own.
module engine.formats.motion;

import engine.assets.animation : Bone, BoneMotion, BoneRole, Clip, Marker, Track;
import engine.core.bytes : ByteReader, WireException;
import engine.core.math : normalized, Quat, Vec3, Vec4;
import engine.formats.foreign : at, range, vector;
import std.algorithm : canFind, sort;
import std.format : format;

private enum : size_t
{
    sequenceSize = 64, boneSize = 88, eventSize = 36,
}

private struct Sequence
{
    ushort number, variation, alias_;
    uint length, flags, weight, blend;
    float speed = 0;
}

private enum uint inModel = 0x20, isAlias = 0x40;

/// The file of a clip that is not inside the model's.
string clipPathOf(string modelPath, uint number, uint variation) pure @safe
{
    return format("%s%04d-%02d.anim", modelPath[0 .. $ - ".m2".length], number, variation);
}

Bone[] readBones(const(ubyte)[] file) pure @safe
{
    Bone[] bones;
    auto list = elements(file, 0x2C, boneSize);
    while (!list.empty)
    {
        auto one = ByteReader(list.take(boneSize));
        const role = one.get!int;
        one.take(4);
        const parent = one.get!short;
        if (parent < -1 || parent >= cast(int) bones.length)
            throw new WireException("a bone before its parent");
        one.take(0x4C - 10);
        bones ~= Bone(parent, vector(one), roleOf(role));
    }
    return bones;
}

private BoneRole roleOf(int key) pure nothrow @nogc @safe
{
    switch (key)
    {
    case 4: return BoneRole.spine;
    case 5: return BoneRole.waist;
    case 6: return BoneRole.head;
    case 8: .. case 12: return BoneRole.rightFinger;
    case 13: .. case 17: return BoneRole.leftFinger;
    case 26: return BoneRole.root;
    default: return BoneRole.none;
    }
}

/// All variations of the clips with these numbers. Asks for the files that it needs beside the model's.
Clip[] readClips(const(ubyte)[] file, const uint[] numbers, scope const(ubyte)[] delegate(uint number, uint variation) external)
{
    const sequences = readSequences(file);
    const boneCount = elements(file, 0x2C, boneSize).remaining / boneSize;
    Clip[] clips;
    foreach (i, wanted; sequences)
    {
        if (!numbers.canFind(wanted.number))
            continue;
        size_t source = i;
        foreach (step; 0 .. sequences.length)
        {
            if (!(sequences[source].flags & isAlias) || sequences[source].alias_ == source)
                break;
            source = sequences[source].alias_;
            if (source >= sequences.length)
                throw new WireException("a clip that stands for one that does not exist");
        }
        const from = &sequences[source];
        const keys = from.flags & inModel ? file : external(from.number, from.variation);
        if (from.length == 0)
            throw new WireException("a clip without length");
        Clip clip = {number: wanted.number, variation: wanted.variation, length: from.length, blend: wanted.blend, weight: wanted.weight,
            groundSpeed: from.speed};
        foreach (bone; 0 .. boneCount)
            clip.bones ~= readMotion(file, keys, elementAt(file, 0x2C, boneSize, bone), source);
        clip.markers = readMarkers(file, keys, source);
        clips ~= clip;
    }
    return clips;
}

private Sequence[] readSequences(const(ubyte)[] file) pure @safe
{
    Sequence[] sequences;
    auto list = elements(file, 0x1C, sequenceSize);
    while (!list.empty)
    {
        auto one = ByteReader(list.take(sequenceSize));
        Sequence s;
        s.number = one.get!ushort;
        s.variation = one.get!ushort;
        s.length = one.get!uint;
        s.speed = one.get!float;
        s.flags = one.get!uint;
        s.weight = one.get!uint;
        one.take(8);
        s.blend = one.get!uint;
        one.take(0x3E - 0x20);
        s.alias_ = one.get!ushort;
        if (!(s.speed >= 0 && s.speed < 1000))
            throw new WireException("a clip with an impossible speed");
        sequences ~= s;
    }
    return sequences;
}

private BoneMotion readMotion(const(ubyte)[] file, const(ubyte)[] keys, size_t bone, size_t sequence) pure @safe
{
    static Quat turnOf(ref ByteReader reader)
    {
        float next()
        {
            return reader.get!ushort / 32767.5f - 1;
        }
        const x = next(), y = next(), z = next(), w = next();
        return Quat(normalized(Vec4(x, y, z, w), Vec4(0, 0, 0, 1)).tupleof);
    }
    return BoneMotion(readTrack!(vector, 12)(file, keys, bone + 0x10, sequence), readTrack!(turnOf, 8)(file, keys, bone + 0x24, sequence),
        readTrack!(vector, 12)(file, keys, bone + 0x38, sequence));
}

/// A track has one list of times and one of values for each clip. Tracks that run on a clock of their own are left out.
private auto readTrack(alias read, size_t size)(const(ubyte)[] file, const(ubyte)[] keys, size_t track, size_t sequence)
{
    alias T = typeof(read(*new ByteReader));
    Track!T result;
    const ownClock = at(file, track + 2).get!short >= 0;
    if (ownClock)
        return result;
    result.times = readTimes(file, keys, track + 4, sequence);
    if (result.times.length == 0)
        return result;
    auto values = nested(file, keys, track + 12, sequence, size);
    T[] read_;
    while (!values.empty)
        read_ ~= read(values);
    if (read_.length != result.times.length)
        throw new WireException("a track with more times than values, or fewer");
    result.values = read_;
    return result;
}

private uint[] readTimes(const(ubyte)[] file, const(ubyte)[] keys, size_t lists, size_t sequence) pure @safe
{
    uint[] times;
    auto list = nested(file, keys, lists, sequence, 4);
    while (!list.empty)
    {
        const time = list.get!uint;
        if (times.length && time < times[$ - 1])
            throw new WireException("a track that goes back in time");
        times ~= time;
    }
    return times;
}

private Marker[] readMarkers(const(ubyte)[] file, const(ubyte)[] keys, size_t sequence) pure @safe
{
    Marker[] markers;
    auto list = elements(file, 0x100, eventSize);
    while (!list.empty)
    {
        auto one = ByteReader(list.take(eventSize));
        const raw = one.take(4);
        string name;
        foreach (letter; raw)
            name ~= char(letter & 127);
        markers ~= markersOf(file, keys, one, neutral(name), sequence);
    }
    markers.sort!((a, b) => a.at != b.at ? a.at < b.at : a.name < b.name);
    return markers;
}

/// The moments that we use: when the other one reacts to a strike, when it is heard and when it lands, and when a foot comes down. The rest keep WoW's
/// names.
private string neutral(string name) pure @safe
{
    switch (name)
    {
    case "$CSL": return "releaseLeft";
    case "$CSR": return "releaseRight";
    case "$CST": return "releaseChest";
    case "$CPP": return "react";
    case "$CSS": return "swing";
    case "$FSD": return "step";
    case "$CAH", "$AH0", "$AH1", "$AH2", "$AH3": return "hit";
    default: return name;
    }
}

private Marker[] markersOf(const(ubyte)[] file, const(ubyte)[] keys, ref ByteReader event, string name, size_t sequence) pure @safe
{
    event.take(4 + 4 + 12 + 4);
    const count = event.get!uint, offset = event.get!uint;
    if (sequence >= count)
        return null;
    auto list = ByteReader(range(file, offset, count, 8)[sequence * 8 .. $]);
    const times = list.get!uint, where = list.get!uint;
    Marker[] markers;
    auto stored = ByteReader(range(keys, where, times, 4));
    while (!stored.empty)
        markers ~= Marker(name, stored.get!uint);
    return markers;
}

/// The list of one clip inside a list of lists. The outer one is always in the model's file.
private ByteReader nested(const(ubyte)[] file, const(ubyte)[] keys, size_t lists, size_t sequence, size_t size) pure @safe
{
    auto outer = elements(file, lists, 8);
    if (outer.remaining / 8 <= sequence)
        return ByteReader(null);
    outer.take(sequence * 8);
    const count = outer.get!uint, offset = outer.get!uint;
    return ByteReader(count ? range(keys, offset, count, size) : null);
}

private ByteReader elements(const(ubyte)[] file, size_t header, size_t size) pure @safe
{
    auto reader = at(file, header);
    const count = reader.get!uint, offset = reader.get!uint;
    return ByteReader(range(file, offset, count, size));
}

private size_t elementAt(const(ubyte)[] file, size_t header, size_t size, size_t number) pure @safe
{
    return at(file, header + 4).get!uint + number * size;
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    /// Two bones and three clips: number 5 inside the file, 6 outside it, and 7, which stands for 5.
    private immutable(ubyte)[][2] sample(string marker = "$HIT")
    {
        ByteWriter data, outside;
        uint here()
        {
            return cast(uint)(0x130 + data.bytes.length);
        }
        void put(T)(ref ByteWriter w, const T[] values)
        {
            foreach (value; values)
                w.put(value);
        }
        const timesInside = here;
        put(data, [0u, 500u]);
        const movesInside = here;
        put(data, [0f, 0, 0, 1, 2, 3]);
        const turnsInside = here;
        put(data, cast(ushort[])[32768, 32768, 32768, 65535, 32768, 32768, 65535, 32768]);
        outside.put(0u);
        put(outside, [250u]);
        put(outside, [7f, 8, 9]);
        const outerTimes = here;
        put(data, [2u, timesInside, 1u, 4u, 0u, 0u]);
        const outerMoves = here;
        put(data, [2u, movesInside, 1u, 8u, 0u, 0u]);
        const outerTurnTimes = here;
        put(data, [2u, timesInside, 0u, 0u, 0u, 0u]);
        const outerTurns = here;
        put(data, [2u, turnsInside, 0u, 0u, 0u, 0u]);

        const sequences = here;
        static struct S
        {
            ushort number;
            uint length, flags;
            ushort alias_;
        }
        foreach (s; [S(5, 1000, 0x20, 0), S(6, 800, 0, 0), S(7, 1, 0x40, 0)])
        {
            put(data, [s.number, ushort(0)]);
            data.put(s.length);
            data.put(2.5f);
            put(data, [s.flags, 100u, 0u, 0u, 150u]);
            data.raw(new ubyte[28]);
            put(data, [ushort(0), s.alias_]);
        }
        const bones = here;
        foreach (bone; 0 .. 2)
        {
            data.put(bone ? 4 : 26);
            data.put(0u);
            put(data, [cast(short)(bone - 1), short(0)]);
            data.put(0u);
            put(data, [short(1), short(-1)]);
            put(data, bone ? [3u, outerTimes, 3u, outerMoves] : [0u, 0u, 0u, 0u]);
            put(data, [short(1), short(-1)]);
            put(data, bone ? [3u, outerTurnTimes, 3u, outerTurns] : [0u, 0u, 0u, 0u]);
            put(data, [short(1), short(-1)]);
            put(data, [0u, 0u, 0u, 0u]);
            put(data, [0f, 0, bone]);
        }
        const hits = here;
        put(data, [1u, timesInside + 4, 0u, 0u, 0u, 0u]);
        const events = here;
        data.raw(cast(const(ubyte)[]) marker);
        data.raw(new ubyte[24]);
        put(data, [3u, hits]);

        ByteWriter file;
        while (file.bytes.length < 0x130)
            switch (file.bytes.length)
            {
            case 0x1C: put(file, [3u, sequences]); break;
            case 0x2C: put(file, [2u, bones]); break;
            case 0x100: put(file, [1u, events]); break;
            default: file.put(0u); break;
            }
        file.raw(data.bytes);
        return [file.bytes.idup, outside.bytes.idup];
    }
}

unittest // bones, both kinds of clip, the one that stands for another, and a marker
{
    import std.math : isClose;

    const files = sample;
    const bones = readBones(files[0]);
    assert(bones == [Bone(-1, Vec3(0, 0, 0), BoneRole.root), Bone(0, Vec3(0, 0, 1), BoneRole.spine)]);

    uint asked;
    const clips = readClips(files[0], [5, 6, 7], (number, variation) {
        asked = number;
        return files[1];
    });
    assert(clips.length == 3 && asked == 6);
    const inside = clips[0].bones[1];
    assert(clips[0].length == 1000 && clips[0].blend == 150 && clips[0].groundSpeed == 2.5 && clips[0].weight == 100);
    assert(inside.move.times == [0, 500] && inside.move.values[1] == Vec3(1, 2, 3));
    assert(isClose(inside.turn.values[0].w, 1, 1e-4) && isClose(inside.turn.values[1].z, 1, 1e-4));
    assert(clips[0].bones[0].move.times.length == 0 && clips[0].markers == [Marker("$HIT", 500)]);
    assert(clips[1].bones[1].move.times == [250] && clips[1].bones[1].move.values == [Vec3(7, 8, 9)] && clips[1].markers.length == 0);
    assert(clips[2].number == 7 && clips[2].length == 1000 && clips[2].bones[1].move.times == [0, 500]);
    assert(readClips(files[0], [99], null).length == 0);
    assert(clipPathOf("a/man.m2", 17, 1) == "a/man0017-01.anim");
}

unittest // Translate the release marker while reading the event list.
{
    const files = sample("$CSL");
    const clips = readClips(files[0], [5], null);
    assert(clips[0].markers == [Marker("releaseLeft", 500)]);
    assert(neutral("$CSR") == "releaseRight" && neutral("$CST") == "releaseChest");
}

unittest // shortened and damaged files
{
    const files = sample;
    void tryIt(const(ubyte)[] file, const(ubyte)[] outside)
    {
        readBones(file);
        readClips(file, [5, 6, 7], (number, variation) => outside);
    }
    foreach (length; 0 .. 0x130)
        if (length < 0x108)
            assertThrown!WireException(tryIt(files[0][0 .. length], files[1]));
    assertThrown!WireException(tryIt(files[0][0 .. $ - 60], files[1]));
    foreach (length; 0 .. files[1].length)
        assertThrown!WireException(tryIt(files[0], files[1][0 .. length]));
    foreach (i; 0 .. files[0].length)
    {
        auto damaged = files[0].dup;
        damaged[i] ^= 0xA5;
        try
            tryIt(damaged, files[1]);
        catch (WireException)
        {
        }
    }
}
