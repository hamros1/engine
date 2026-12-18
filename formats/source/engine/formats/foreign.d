/// Helpers for files that point at their own parts by offset. Every offset and count is checked.
module engine.formats.foreign;

import engine.core.bytes : ByteReader, WireException;
import engine.core.math : Vec3;

pure @safe:

/// The file from an offset on.
ByteReader at(const(ubyte)[] file, size_t offset)
{
    if (offset > file.length)
        throw new WireException("an offset outside the file");
    return ByteReader(file[offset .. $]);
}

/// So many elements of that size at an offset.
const(ubyte)[] range(const(ubyte)[] file, size_t offset, size_t count, size_t size)
{
    if (count > file.length / size)
        throw new WireException("more elements than the file can hold");
    return at(file, offset).take(count * size);
}

/// Text up to a zero byte. WoW's names are plain letters; anything else is refused.
string nameAt(const(ubyte)[] file, size_t offset)
{
    auto reader = at(file, offset);
    string name;
    for (;;)
    {
        const c = reader.get!ubyte;
        if (c == 0)
            return name;
        if (c >= 128)
            throw new WireException("a file name with strange letters");
        name ~= char(c);
    }
}

/// A WoW path in our form: lower case, '/' between folders.
string pathOf(string name)
{
    import std.algorithm : map;
    import std.array : array;
    import std.ascii : toLower;

    return name.map!(c => c == '\\' ? '/' : cast(char) toLower(c)).array;
}

/// Placed models are often listed under an older ending.
string modelPathOf(string name)
{
    import std.algorithm : endsWith;

    const path = pathOf(name);
    return path.endsWith(".mdx") || path.endsWith(".mdl") ? path[0 .. $ - 4] ~ ".m2" : path;
}

Vec3 vector(ref ByteReader reader)
{
    const x = reader.get!float, y = reader.get!float, z = reader.get!float;
    if (!(x * 0 == 0 && y * 0 == 0 && z * 0 == 0))
        throw new WireException("a position that is not a number");
    return Vec3(x, y, z);
}

/// The parts of a file that is a row of tagged chunks. Tags are stored backwards.
const(ubyte)[][string] chunks(const(ubyte)[] file)
{
    const(ubyte)[][string] found;
    auto reader = ByteReader(file);
    while (!reader.empty)
    {
        const tag = tagOf(reader);
        const body_ = reader.take(reader.get!uint);
        if (tag !in found)
            found[tag] = body_;
    }
    return found;
}

string tagOf(ref ByteReader reader)
{
    const raw = reader.take(4);
    return [char(raw[3] & 127), char(raw[2] & 127), char(raw[1] & 127), char(raw[0] & 127)].idup;
}

const(ubyte)[] need(const(ubyte[][string]) chunks, string tag)
{
    if (auto found = tag in chunks)
        return *found;
    throw new WireException("no chunk " ~ tag);
}

unittest
{
    import std.exception : assertThrown;

    const ubyte[] file = ['D', 'H', 'O', 'M', 2, 0, 0, 0, 7, 8, 'X', 'T', 'O', 'M', 0, 0, 0, 0];
    const found = chunks(file);
    assert(found.length == 2 && need(found, "MOHD") == [7, 8] && need(found, "MOTX").length == 0);
    assertThrown!WireException(need(found, "MVER"));
    assertThrown!WireException(chunks(file[0 .. 9]));

    assert(pathOf("World\\A.BLP") == "world/a.blp");
    assert(modelPathOf("World\\Tree.MDX") == "world/tree.m2" && modelPathOf("a.m2") == "a.m2");
    const ubyte[] names = ['a', 'b', 0, 'c'];
    assert(nameAt(names, 0) == "ab" && nameAt(names, 1) == "b");
    assertThrown!WireException(nameAt(names, 3));
    assertThrown!WireException(nameAt(names, 5));
    assertThrown!WireException(range(names, 2, 3, 1));
    assertThrown!WireException(range(names, 0, size_t.max, 48));
}
