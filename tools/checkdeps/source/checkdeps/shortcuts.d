/// Finds the shortcuts that broke earlier attempts: folders named in the code, a new option for every mode, content that nobody asked for,
/// and files that only grow. tools/approved.txt lists what the user has agreed to.
module checkdeps.shortcuts;

import checkdeps.check : Problem, SourceFile;
import checkdeps.names : rowsOf;
import checkdeps.scan : codeOnly;
import std.algorithm : canFind, count, endsWith, sort, startsWith;
import std.array : split;
import std.ascii : isAlpha, isLower;
import std.conv : ConvException, text, to;
import std.path : baseName, dirName;
import std.string : indexOf, lineSplitter, strip;

/// The only file that may name the folders of data.
private enum loader = "assets/source/engine/assets/content.d";
/// Lines of a file. A longer one needs a place under "long files", and may not grow.
private enum longest = 500;
/// So far it may lie under its number there before the number has to come down.
private enum slack = 50;

/// The approved words under each [heading].
string[][string] readApproved(string source) pure @safe
{
    string[][string] lists;
    string heading;
    foreach (whole; source.lineSplitter)
    {
        const comment = whole.indexOf('#');
        const line = (comment < 0 ? whole : whole[0 .. comment]).strip;
        if (line == "")
            continue;
        if (line[0] == '[')
            lists[heading = line[1 .. $ - 1]] = null;
        else
            lists[heading] ~= line;
    }
    return lists;
}

Problem[] checkShortcuts(const string[][string] approved, const SourceFile[] files, const SourceFile[] tables) pure @safe
{
    Problem[] problems;
    foreach (file; files)
    {
        if (!file.path.endsWith(".d"))
            continue;
        problems ~= checkLength(approved.get("long files", null), file);
        if (file.path.split("/").canFind("test"))
            continue;
        size_t number;
        const code = codeOnly(file.content), withText = codeOnly(file.content, true);
        size_t from;
        foreach (line; withText.lineSplitter)
        {
            number++;
            const bare = code[from .. from + line.length];
            from += line.length + 1;
            if (file.path != loader && namesData(line, bare))
                problems ~= Problem(file.path, number, "names a folder of data. Load it through Content (assets/content.d)");
            foreach (option; optionsIn(line, bare))
                if (!approved.get("options", null).canFind(option))
                    problems ~= Problem(file.path, number, "the option " ~ option ~ " is not in tools/approved.txt. Only the user adds options");
        }
    }
    foreach (table; tables)
    {
        const isMap = table.path.baseName == "map_solids.txt";
        const kind = isMap ? "maps" : table.path.baseName[0 .. $ - ".txt".length];
        const names = isMap ? [table.path.dirName.baseName] : rowsOf(table);
        foreach (name; names)
            if (!approved.get(kind, null).canFind(name))
                problems ~= Problem(table.path, 1, text(name, " is not among the ", kind, " in tools/approved.txt. Only the user adds content"));
    }
    return problems;
}

private Problem[] checkLength(const string[] known, const SourceFile file) pure @safe
{
    const lines = file.content.count('\n');
    size_t most = longest;
    foreach (entry; known)
    {
        const parts = entry.split;
        if (parts.length == 2 && parts[0] == file.path)
            most = parts[1].to!size_t;
    }
    if (lines > most)
        return [Problem(file.path, lines, text("has ", lines, " lines and may have ", most, ". Move a part that stands on its own to another file"))];
    if (most != longest && lines + slack < most)
        return [Problem(file.path, lines, text("has only ", lines, " lines now. Lower its number in tools/approved.txt"))];
    return null;
}

/// Within a text: data/..., .../data/... or the word alone, as for buildPath.
private bool namesData(const(char)[] line, const(char)[] bare) pure @safe
{
    for (ptrdiff_t at = line.indexOf("data"); at >= 0;)
    {
        const end = at + 4;
        const inText = bare[at] == ' ';
        const before = at > 0 ? line[at - 1] : ' ', after = end < line.length ? line[end] : ' ';
        const starts = before == '"' || before == '`' || before == '/';
        if (inText && starts && (after == '/' || line.canFind("buildPath") && (after == '"' || after == '`')))
            return true;
        const next = line[end .. $].indexOf("data");
        at = next < 0 ? -1 : end + next;
    }
    return false;
}

/// Every --word within a text.
private string[] optionsIn(const(char)[] line, const(char)[] bare) pure @safe
{
    string[] options;
    for (size_t at = 0; at + 2 < line.length; at++)
    {
        if (line[at .. at + 2] != "--" || bare[at] != ' ' || !isLower(line[at + 2]) || at > 0 && (line[at - 1] == '-' || isAlpha(line[at - 1])))
            continue;
        size_t end = at + 2;
        while (end < line.length && (isLower(line[end]) || line[end] == '-'))
            end++;
        options ~= line[at .. end].idup;
        at = end;
    }
    return options;
}

@safe pure unittest
{
    import std.algorithm : map;
    import std.array : array, replicate;

    const approved = readApproved("# why\n[options]\n--all  # everything\n[spells]\nkick\n[maps]\ncourt\n[long files]\ngame/long.d 600\n");
    assert(approved["options"] == ["--all"] && approved["long files"] == ["game/long.d 600"]);
    string[] found(string path, string content, bool isTable = false)
    {
        const one = [SourceFile(path, content)];
        return checkShortcuts(approved, isTable ? null : one, isTable ? one : null).map!(problem => problem.message.split(".")[0]).array;
    }

    assert(found("game/a.d", "// data/look and --new\nint data = --all; auto s = \"metadata/x --all\";") == []);
    assert(found("game/a.d", "auto s = mode ? \"data/trial\" : x;").length == 1);
    assert(found("game/a.d", "auto s = buildPath(root, \"data\", x) ~ \"../data/look\";").length == 1);
    assert(found(loader, "auto s = \"data\";") == []);
    assert(found("game/a.d", "const trial = a[1] == \"--trial\";\nusage = \"x [--all] [--fast-mode]\";")
        == ["the option --trial is not in tools/approved", "the option --fast-mode is not in tools/approved"]);
    assert(found("game/test/a.d", "auto s = \"data/look --new\";") == []);
    assert(found("data/x/spells.txt", "[kick]\n[kiln]\n", true) == ["kiln is not among the spells in tools/approved"]);
    assert(found("data/maps/court/map_solids.txt", "[a]\n", true) == [] && found("data/maps/moon/map_solids.txt", "[a]\n", true).length == 1);
    assert(found("game/a.d", "\n".replicate(500)) == [] && found("game/a.d", "\n".replicate(501)).length == 1);
    assert(found("game/long.d", "\n".replicate(600)) == [] && found("game/long.d", "\n".replicate(601)).length == 1);
    assert(found("game/long.d", "\n".replicate(549)).length == 1);      // it has shrunk, and may not grow back
}
