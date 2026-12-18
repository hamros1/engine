/// WoW's archives: files packed together and found by a hash of their name. Only what the art of 3.3.5a needs: zlib, no encrypted files.
module engine.formats.mpq;

import engine.assets.files : FileSource;
import engine.core.bytes : ByteReader, WireException;

/// Reads that many bytes there. Fewer only at the end of the archive.
alias ReadAt = immutable(ubyte)[] delegate(ulong offset, size_t length);

private enum : uint
{
    compressed = 0x200,
    oddlyCompressed = 0x100,
    encrypted = 0x1_0000,
    patchFile = 0x10_0000,
    single = 0x100_0000,        /// not cut into sectors
    deleted = 0x200_0000,
    exists = 0x8000_0000,
}

private struct Block
{
    ulong offset;
    uint packed, size, flags;
}

/// One archive. A mark that says "deleted" is treated as "not here", so a lower archive still shows the file.
final class Mpq : FileSource
{
    private enum maxEntries = 1 << 20, maxFile = 1 << 28;
    private ReadAt readAt;
    private size_t sector;
    private Block[] blocks;
    private uint[ulong] byName;

    this(ReadAt readAt)
    {
        this.readAt = readAt;
        auto header = ByteReader(exactly(0, 44));
        if (header.take(4) != "MPQ\x1A")
            throw new WireException("not an MPQ archive");
        header.take(8);
        const version_ = header.get!ushort, shift = header.get!ushort;
        const hashOffset = header.get!uint, blockOffset = header.get!uint;
        const hashCount = header.get!uint, blockCount = header.get!uint;
        if (version_ > 1 || shift > 12 || hashCount > maxEntries || blockCount > maxEntries)
            throw new WireException("an MPQ archive of an unknown kind");
        ulong highOffset, hashHigh, blockHigh;
        if (version_ == 1)
        {
            highOffset = header.get!ulong;
            hashHigh = ulong(header.get!ushort) << 32;
            blockHigh = ulong(header.get!ushort) << 32;
        }
        sector = size_t(512) << shift;

        auto words = decrypt(exactly(hashHigh + hashOffset, hashCount * 16), hash("(hash table)", 3));
        foreach (i; 0 .. hashCount)
        {
            const entry = words[i * 4 .. i * 4 + 4];
            const name = entry[0] | ulong(entry[1]) << 32;
            const neutral = (entry[2] & 0xFFFF) == 0;
            if (entry[3] < blockCount && (neutral || name !in byName))
                byName[name] = entry[3];
        }
        words = decrypt(exactly(blockHigh + blockOffset, blockCount * 16), hash("(block table)", 3));
        auto high = ByteReader(highOffset ? exactly(highOffset, blockCount * 2) : null);
        blocks.length = blockCount;
        foreach (i, ref block; blocks)
            block = Block(words[i * 4] | ulong(highOffset ? high.get!ushort : 0) << 32, words[i * 4 + 1], words[i * 4 + 2],
                words[i * 4 + 3]);
    }

    bool has(scope const(char)[] path)
    {
        return find(path) !is null;
    }

    immutable(ubyte)[] read(scope const(char)[] path)
    {
        const block = find(path);
        if (!block)
            throw new WireException("no file " ~ path.idup);
        if (block.flags & (encrypted | oddlyCompressed) || block.size > maxFile || block.packed > maxFile)
            throw new WireException("a file packed in an unknown way: " ~ path.idup);
        const raw = exactly(block.offset, block.packed);
        if (!(block.flags & compressed))
        {
            if (raw.length < block.size)
                throw new WireException("a file shorter than it says");
            return raw[0 .. block.size];
        }
        if (block.flags & single)
            return unpack(raw, block.size);

        const count = (block.size + sector - 1) / sector;
        auto offsets = ByteReader(raw);
        immutable(ubyte)[] whole;
        size_t from = offsets.get!uint;
        foreach (i; 0 .. count)
        {
            const to = offsets.get!uint;
            if (from > to || to > raw.length)
                throw new WireException("a sector outside its file");
            const left = block.size - whole.length;
            whole ~= unpack(raw[from .. to], left < sector ? left : sector);
            from = to;
        }
        return whole;
    }

    private const(Block)* find(scope const(char)[] path) const
    {
        const number = (hash(path, 1) | ulong(hash(path, 2)) << 32) in byName;
        if (!number)
            return null;
        const block = &blocks[*number];
        return block.flags & exists && !(block.flags & (deleted | patchFile)) ? block : null;
    }

    private immutable(ubyte)[] exactly(ulong offset, size_t length)
    {
        auto bytes = readAt(offset, length);
        if (bytes.length != length)
            throw new WireException("unexpected end of the archive");
        return bytes;
    }
}

/// Packed data begins with a byte that names the method. Data that would not have become shorter is stored as it is.
private immutable(ubyte)[] unpack(immutable(ubyte)[] packed, size_t size)
{
    import std.zlib : uncompress, ZlibException;

    if (packed.length >= size)
        return packed[0 .. size];
    if (packed.length == 0 || packed[0] != 2)
        throw new WireException("an unknown compression");
    const(void)[] whole;
    try
        whole = uncompress(packed[1 .. $], size);
    catch (ZlibException)
        throw new WireException("damaged compressed data");
    if (whole.length != size)
        throw new WireException("compressed data of the wrong length");
    return cast(immutable(ubyte)[]) whole.idup;
}

/// The format's fixed table of pseudo-random numbers.
private immutable uint[0x500] scramble = () {
    uint[0x500] table;
    uint seed = 0x10_0001;
    uint next()
    {
        seed = (seed * 125 + 3) % 0x2A_AAAB;
        return seed & 0xFFFF;
    }
    foreach (i; 0 .. 256)
        foreach (kind; 0 .. 5)
        {
            const high = next() << 16;
            table[kind * 256 + i] = high | next();
        }
    return table;
}();

private uint hash(scope const(char)[] name, uint kind) pure nothrow @nogc @safe
{
    import std.ascii : toUpper;

    uint a = 0x7FED_7FED, b = 0xEEEE_EEEE;
    foreach (letter; name)
    {
        const ubyte c = letter == '/' ? '\\' : cast(ubyte) toUpper(letter);
        a = scramble[kind * 256 + c] ^ (a + b);
        b = c + a + b + (b << 5) + 3;
    }
    return a;
}

private uint[] decrypt(const(ubyte)[] bytes, uint key) pure @safe
{
    auto reader = ByteReader(bytes);
    auto words = new uint[bytes.length / 4];
    uint seed = 0xEEEE_EEEE;
    foreach (ref word; words)
    {
        seed += scramble[0x400 + (key & 0xFF)];
        word = reader.get!uint ^ (key + seed);
        key = ((~key << 21) + 0x1111_1111) | (key >> 11);
        seed = word + seed + (seed << 5) + 3;
    }
    return words;
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    private void encrypt(ref ByteWriter to, const uint[] words, uint key)
    {
        uint seed = 0xEEEE_EEEE;
        foreach (word; words)
        {
            seed += scramble[0x400 + (key & 0xFF)];
            to.put(word ^ (key + seed));
            key = ((~key << 21) + 0x1111_1111) | (key >> 11);
            seed = word + seed + (seed << 5) + 3;
        }
    }

    /// An archive with one plain file, "A\\plain.txt", and one of 700 zeros in two sectors, "big".
    private immutable(ubyte)[] sample()
    {
        import std.zlib : compress;

        const zeros = new ubyte[700];
        const first = [ubyte(2)] ~ cast(const(ubyte)[]) compress(zeros[0 .. 512]);
        const second = [ubyte(2)] ~ cast(const(ubyte)[]) compress(zeros[512 .. $]);
        const uint start = 12, middle = cast(uint)(start + first.length), end = cast(uint)(middle + second.length);

        ByteWriter w;
        w.raw(cast(const(ubyte)[]) "MPQ\x1A");
        w.put(32u);
        w.put(0u);
        w.put(ushort(0));
        w.put(ushort(0));
        const uint plainAt = 64, bigAt = 70, tablesAt = bigAt + end;
        foreach (value; [tablesAt, tablesAt + 64, 4, 2])
            w.put(value);
        w.raw(new ubyte[plainAt - 32]);
        w.raw(cast(const(ubyte)[]) "hello!");
        foreach (value; [start, middle, end])
            w.put(value);
        w.raw(first);
        w.raw(second);
        const none = [0u, 0, 0, uint.max];
        encrypt(w, [hash("a/plain.txt", 1), hash("a/plain.txt", 2), 0, 0] ~ none ~ [hash("big", 1), hash("big", 2), 0, 1] ~ none,
            hash("(hash table)", 3));
        encrypt(w, [plainAt, 6, 6, exists, bigAt, end, 700, exists | compressed], hash("(block table)", 3));
        return w.bytes.idup;
    }

    private Mpq open(immutable(ubyte)[] bytes)
    {
        import std.algorithm : min;

        return new Mpq((offset, length) {
            const from = min(offset, bytes.length);
            return bytes[from .. min(from + length, $)];
        });
    }
}

unittest // known values of the format: the keys of its two tables
{
    assert(hash("(hash table)", 3) == 0xC3AF_3770 && hash("(block table)", 3) == 0xEC83_B3A3);
}

unittest // files are found whatever the case and the slashes, and put together from sectors
{
    auto archive = open(sample);
    assert(archive.read("a/plain.txt") == "hello!" && archive.has("A\\PLAIN.TXT"));
    const big = archive.read("big");
    assert(big.length == 700 && big == new ubyte[700]);
    assert(!archive.has("c"));
    assertThrown!WireException(archive.read("c"));
}

unittest // every shortened archive, and noise in every byte, gives an error or an answer, never a crash
{
    const whole = sample;
    foreach (length; 0 .. whole.length)
        assertThrown!WireException(open(whole[0 .. length]));
    foreach (i; 0 .. whole.length)
    {
        auto damaged = whole.dup;
        damaged[i] ^= 0x5A;
        try
        {
            auto archive = open(damaged.idup);
            archive.read("a/plain.txt");
            archive.read("big");
        }
        catch (WireException)
        {
        }
    }
}
