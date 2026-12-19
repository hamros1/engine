/// Files on disk.
module engine.platform.files;

import std.stdio : File;

/// A large file that is read in pieces. Stays open as long as someone holds it.
final class OpenFile
{
    private File file;

    this(string path)
    {
        file = File(path, "rb");
    }

    /// Fewer bytes than asked for only at the end of the file.
    immutable(ubyte)[] readAt(ulong offset, size_t length)
    {
        if (offset >= file.size || length == 0)
            return null;
        file.seek(offset);
        auto bytes = new ubyte[length];
        return cast(immutable(ubyte)[]) file.rawRead(bytes);
    }
}

string readTextFile(string path)
{
    import std.file : readText;

    return readText(path);
}

bool fileExists(string path)
{
    import std.file : exists;

    return exists(path);
}

/// Everything in a folder, by file name, without what lies in folders below it.
immutable(ubyte)[][string] filesIn(string folder)
{
    import std.file : dirEntries, read, SpanMode;
    import std.path : baseName;

    immutable(ubyte)[][string] files;
    foreach (entry; dirEntries(folder, SpanMode.shallow))
        if (entry.isFile)
            files[baseName(entry.name)] = cast(immutable(ubyte)[]) read(entry.name);
    return files;
}

/// A setting of this machine: a line of text in the folder "local", which git ignores. Empty when it is not there.
string localSetting(string root, string name)
{
    import std.file : exists, readText;
    import std.path : buildPath;
    import std.string : strip;

    const path = buildPath(root, "local", name ~ ".txt");
    return exists(path) ? readText(path).strip : "";
}

unittest
{
    import std.file : deleteme, remove, write;

    const path = deleteme;
    write(path, "hello");
    scope (exit)
        remove(path);
    auto file = new OpenFile(path);
    assert(file.readAt(1, 3) == "ell" && file.readAt(3, 10) == "lo" && file.readAt(9, 1) == null);
}
