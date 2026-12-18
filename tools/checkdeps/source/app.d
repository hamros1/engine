/// checkdeps [repository]: prints every broken rule and exits with 1 if there is one.
module app;

import checkdeps.check : check, SourceFile;
import checkdeps.names : checkNames, rowNames;
import checkdeps.rules : readRules;
import std.algorithm : endsWith, sort, startsWith;
import std.file : dirEntries, readText, SpanMode;
import std.path : baseName, buildPath;
import std.stdio : stderr, writeln;

int main(string[] args)
{
    const root = args.length > 1 ? args[1] : ".";
    try
    {
        const rules = readRules(readText(buildPath(root, "ARCHITECTURE.md")));
        SourceFile[] files, tables;
        collect(root, "", files, tables);
        files.sort!((a, b) => a.path < b.path);
        const problems = check(rules, files) ~ checkNames(rowNames(tables), files);
        foreach (problem; problems)
            writeln(problem);
        if (problems.length > 0)
            return 1;
        writeln("checkdeps: ", files.length, " files follow ARCHITECTURE.md");
        return 0;
    }
    catch (Exception e)
    {
        stderr.writeln("checkdeps: ", e.msg);
        return 2;
    }
}

/// D files and package files, and the tables of spells and classes. Hidden directories hold build output, and tools are not part of the engine.
private void collect(string directory, string prefix, ref SourceFile[] files, ref SourceFile[] tables)
{
    foreach (entry; dirEntries(directory, SpanMode.shallow))
    {
        const path = prefix ~ baseName(entry.name);
        if (entry.isDir)
        {
            if (!baseName(path).startsWith(".") && path != "tools" && path != "build")
                collect(entry.name, path ~ "/", files, tables);
        }
        else if (path.endsWith(".d") || path.endsWith(".di") || baseName(path) == "dub.json")
            files ~= SourceFile(path, readText(entry.name));
        else if (baseName(path) == "spells.txt" || baseName(path) == "classes.txt")
            tables ~= SourceFile(path, readText(entry.name));
    }
}
