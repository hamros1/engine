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

/// A setting that some tests need. Without it a line says that they are SKIPPED.
string testSetting(string root, string name, string tests)
{
    import std.stdio : writeln;

    const setting = localSetting(root, name);
    if (!setting.length)
        writeln("SKIPPED: ", tests, " need local/", name, ".txt");
    return setting;
}

/// Keeps it for the next start.
void keepSetting(string root, string name, string text)
{
    import std.file : mkdirRecurse, write;
    import std.path : buildPath;

    const folder = buildPath(root, "local");
    mkdirRecurse(folder);
    write(buildPath(folder, name ~ ".txt"), text);
}

unittest // what is kept is there at the next start
{
    import std.file : deleteme, rmdirRecurse;

    const root = deleteme;
    scope (exit)
        rmdirRecurse(root);
    assert(localSetting(root, "keys") == "");
    keepSetting(root, "keys", "a = b\n");
    assert(localSetting(root, "keys") == "a = b");
}

unittest
{
    import std.file : deleteme, remove, write;

    const path = deleteme;
    write(path, "hello");
    scope (exit)
        remove(path);
    auto file = new OpenFile(path);
    scope (exit)
        destroy(file);          // Windows does not remove a file that is open
    assert(file.readAt(1, 3) == "ell" && file.readAt(3, 10) == "lo" && file.readAt(9, 1) == null);
}
