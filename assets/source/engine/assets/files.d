/// Where files come from. A path is lower case, relative, separated by '/' and without "..".
module engine.assets.files;

interface FileSource
{
    bool has(scope const(char)[] path);
    /// Throws WireException when there is no such file.
    immutable(ubyte)[] read(scope const(char)[] path);
}

/// Files held in memory.
final class MemorySource : FileSource
{
    private immutable(ubyte)[][string] files;

    this(immutable(ubyte)[][string] files)
    {
        this.files = files;
    }

    bool has(scope const(char)[] path)
    {
        return (path in files) !is null;
    }

    immutable(ubyte)[] read(scope const(char)[] path)
    {
        import engine.core.bytes : WireException;

        if (auto found = path in files)
            return *found;
        throw new WireException("no file " ~ path.idup);
    }
}

/// Several sources as one. The last that has a file wins.
final class LayeredSource : FileSource
{
    private FileSource[] layers;

    this(FileSource[] layers)
    {
        this.layers = layers;
    }

    bool has(scope const(char)[] path)
    {
        return find(path) !is null;
    }

    immutable(ubyte)[] read(scope const(char)[] path)
    {
        import engine.core.bytes : WireException;

        if (auto source = find(path))
            return source.read(path);
        throw new WireException("no file " ~ path.idup);
    }

    private FileSource find(scope const(char)[] path)
    {
        foreach_reverse (layer; layers)
            if (layer.has(path))
                return layer;
        return null;
    }
}

unittest // the last layer wins, and what only a lower one has is still found
{
    import engine.core.bytes : WireException;
    import std.exception : assertThrown;

    auto below = new MemorySource(["a": [1], "b": [2]]);
    auto above = new MemorySource(["b": [3]]);
    auto both = new LayeredSource([below, above]);
    assert(both.read("a") == [1] && both.read("b") == [3]);
    assert(both.has("a") && !both.has("c"));
    assertThrown!WireException(both.read("c"));
}
