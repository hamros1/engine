/// Reads the tables from a copy of the repository.
module engine.apps.rehearse.files;

import engine.core.table : Table;
import engine.core.tabletext : loadTables;
import engine.game.defs : Tables;
import engine.game.mapdata : MapTables;
import engine.server.area : AreaDef;
import std.file : exists, readText;
import std.path : buildPath;
import std.traits : getUDAs;

Tables baseline(string root)
{
    return load!Tables([buildPath(root, "data/baseline"), buildPath(root, "data/tuning")]);
}

MapTables smallArena(string root)
{
    return load!MapTables([buildPath(root, "data/maps/small_arena")]);
}

AreaDef[] areas(string root)
{
    struct ServerTables { AreaDef[] areas; }
    return load!ServerTables([buildPath(root, "data/server")]).areas;
}

private T load(T)(string[] folders)
{
    string[string] files;
    static foreach (i; 0 .. T.tupleof.length)
    {{
        enum name = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
        foreach (folder; folders)
            if (exists(buildPath(folder, name ~ ".txt")))
                files[name] = readText(buildPath(folder, name ~ ".txt"));
    }}
    return loadTables!T(files);
}
