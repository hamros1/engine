/// The number by which a client knows that it plays by the same rows as the server.
module engine.apps.server.test.samerows;

import engine.assets.content : Content;
import engine.game.defs : Tables;
import engine.platform.securefiles : TemporaryDirectory;
import std.array : replaceFirst;
import std.file : copy, dirEntries, mkdirRecurse, readText, SpanMode, write;
import std.path : baseName, buildPath;

unittest // The same folder gives the same number. One changed number of a rule gives another, and a row that only the server or only the picture reads does not
{
    auto folder = TemporaryDirectory.create;
    copyRows("../../data", buildPath(folder.path, "data"));
    const own = Content.named("../..", "free").numberOf!Tables;
    uint number() { return Content.named(folder.path, "free").numberOf!Tables; }
    void change(string path, string from, string to)
    {
        const whole = buildPath(folder.path, "data", path), before = readText(whole), after = before.replaceFirst(from, to);
        assert(after != before, path);
        write(whole, after);
    }
    assert(own && number == own);
    change("server/areas.txt", "perSide = 1", "perSide = 2");
    change("look/spell_looks.txt", "title = ", "title = A ");
    assert(number == own);
    change("tuning/tuning.txt", "queueMs = 400", "queueMs = 401");
    assert(number != own);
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
