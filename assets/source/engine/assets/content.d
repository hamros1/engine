/// The tables and files that belong together. This is the only place in the programs that knows the folders under data.
module engine.assets.content;

import engine.assets.files : FileSource, MemorySource;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.core.tabletext : added, loadTables, patched, rowNames;
import engine.platform.files : fileExists, filesIn, localSetting, readTextFile;
import std.algorithm : canFind, countUntil;
import std.array : join;
import std.path : buildPath;
import std.traits : getUDAs;

@Table("content_sets") struct ContentSetDef
{
    @Key @Numbered uint id;
    @MaxLength(16) string[] folders;
    @MaxLength(16) string[] adds;       /// folders containing only new rows
    @MaxLength(16) string[] maps;       /// what is there of each place, in a folder of its own
    @MaxLength(32) string[] whole;      /// tables that the last folder replaces instead of changing
    @MaxLength(80) string files;
}

/// Nobody may ask which set it is. What differs between sets is in their rows.
struct Content
{
    private string data;
    private ContentSetDef set;

    /// The one that local/content.txt of this copy of the repository names, or else the first.
    static Content chosen(string root)
    {
        return named(root, localSetting(root, "content"));
    }

    /// The first, if there is no name.
    static Content named(string root, string name = "")
    {
        struct Sets
        {
            ContentSetDef[] sets;
        }

        const data = buildPath(root, "data");
        const source = readTextFile(buildPath(data, "content_sets.txt"));
        const names = rowNames("content_sets", source);
        const at = name == "" ? 0 : names.countUntil(name);
        if (at < 0)
            throw new Exception("local/content.txt says " ~ name ~ ", but there are only these sets: " ~ names.join(", "));
        auto selected = loadTables!Sets(["content_sets": source]).sets[at];
        foreach (folder; selected.adds)
            if (!selected.folders.canFind(folder))
                throw new Exception("content_sets: adds names an unknown folder " ~ folder);
        return Content(data, selected);
    }

    const(string)[] mapNames() const { return set.maps; }

    /// The same with the tables of this map, or of the set's first one.
    Content at(string map = "") const
    {
        const name = map == "" && set.maps.length ? set.maps[0] : map;
        if (!set.maps.canFind(name))
            throw new Exception("there is no map " ~ name ~ " in this set of content, only " ~ set.maps.join(", "));
        return Content(data, ContentSetDef(set.id, buildPath("maps", name) ~ set.folders.dup, set.adds.dup, set.maps.dup, set.whole.dup, set.files));
    }

    /// Fills a struct of tables, as loadTables does.
    T load(T)() const
    {
        string[string] files;
        static foreach (i; 0 .. T.tupleof.length)
        {{
            enum table = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
            const source = textOf(table);
            if (source.length)
                files[table] = source;
        }}
        return loadTables!T(files);
    }

    /// The same for everybody who has the same text of the tables in Shared, and of those in OfMap for every map of this set. Two programs whose numbers
    /// differ do not play by the same rows.
    uint numberOf(OfMap, Shared...)() const
    {
        import engine.core.hash : stableHash;

        ulong number = stableHash("rows");
        static foreach (T; Shared)
            number = hashOf!T(number);
        foreach (map; set.maps)
            number = at(map).hashOf!OfMap(stableHash(map, number));
        return cast(uint) number;
    }

    private ulong hashOf(T)(ulong number) const
    {
        import engine.core.hash : stableHash;

        static foreach (i; 0 .. T.tupleof.length)
            number = stableHash(textOf(getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name), number);
        return number;
    }

    /// The names of a table's rows, in order.
    string[] namesIn(string table) const
    {
        return rowNames(table, textOf(table));
    }

    /// Whether it brings its own pictures, sounds and meshes.
    bool hasFiles() const
    {
        return set.files.length > 0;
    }

    FileSource files() const
    {
        return new MemorySource(filesIn(buildPath(data, set.files)));
    }

    private string textOf(string table) const
    {
        string result;
        bool found;
        foreach (i, folder; set.folders)
        {
            const path = buildPath(data, folder, table ~ ".txt");
            if (!fileExists(path))
                continue;
            const source = readTextFile(path);
            if (set.adds.canFind(folder))
                result = added(table, result, source);
            else if (!found || i + 1 == set.folders.length && set.whole.canFind(table))
                result = source;
            else
                result = patched(table, result, source);
            found = true;
        }
        return result;
    }
}

unittest // the second set changes the pictures of the first and keeps the words, and has sounds of its own
{
    import std.exception : assertThrown;

    const first = Content.named(".."), second = Content.named("..", "free");
    assert(!first.hasFiles && second.hasFiles && second.files.has("body.mesh"));
    assert(first.namesIn("widgets") == second.namesIn("widgets") && first.textOf("diminishing_groups") == second.textOf("diminishing_groups"));
    assert(second.textOf("spell_looks").canFind("title = Kidney Shot\npicture = kidneys.rgba\n"));
    assert(first.namesIn("outfits").length && !second.namesIn("outfits").length);
    assert(first.at.namesIn("map_markers")[0] == "blue" && second.at.namesIn("map_markers") == ["west", "east"]);
    assert(second.at("tomoshibi").namesIn("map_markers")[0] == "gate" && !second.namesIn("map_markers").length);
    assertThrown(first.at("court"));
    assertThrown(Content.named("..", "nobody's"));
}
