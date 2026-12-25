/// The number by which a client knows that it plays by the same rows as the server.
module engine.apps.server.test.samerows;

import engine.assets.content : Content;
import engine.game.mapdata : MapTables;
import engine.platform.securefiles : TemporaryDirectory;
import engine.server.sharedrows : SharedRows;
import std.array : replaceFirst;
import std.file : copy, dirEntries, mkdirRecurse, readText, rmdirRecurse, SpanMode, write;
import std.path : baseName, buildPath;

unittest // The same folder gives the same number. What only the server or only the picture reads does not change it, and neither does a map of another set. A
// spirit, a thing, a mission, a person, a wall and a number of a rule each give another, for a client that lacks one of them would stop when it is named
{
    auto folder = TemporaryDirectory.create;
    copyRows("../../data", buildPath(folder.path, "data"));
    uint number(string root) { return Content.named(root, "free").numberOf!(MapTables, SharedRows); }
    const own = number("../..");
    void change(string path, string from, string to)
    {
        const whole = buildPath(folder.path, "data", path), before = readText(whole), after = before.replaceFirst(from, to);
        assert(after != before, path);
        write(whole, after);
    }
    assert(own && number(folder.path) == own);
    change("server/areas.txt", "perSide = 1", "perSide = 2");
    change("look/spell_looks.txt", "title = ", "title = A ");
    rmdirRecurse(buildPath(folder.path, "data/maps/small_arena"));
    assert(number(folder.path) == own);
    uint last = own;
    foreach (path; ["tuning/tuning.txt", "classes/talents.txt", "items/items.txt", "items/forge_colours.txt", "missions/missions.txt", "free/people.txt",
        "maps/world_things.txt", "maps/inner_world/map_solids.txt"])
    {
        change(path, "= ", "=  1");             // one letter more in the first row
        const now = number(folder.path);
        assert(now != last && now != own, path);
        last = now;
    }
}

/// Without the pictures and sounds.
private void copyRows(string from, string to)
{
    mkdirRecurse(to);
    foreach (entry; dirEntries(from, SpanMode.shallow))
        if (entry.isFile)
            copy(entry.name, buildPath(to, entry.baseName));
        else if (entry.baseName != "files")
            copyRows(entry.name, buildPath(to, entry.baseName));
}
