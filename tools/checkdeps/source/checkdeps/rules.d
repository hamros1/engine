/// Reads the dependency table in ARCHITECTURE.md. The document is the only place where the rules are written.
module checkdeps.rules;

import std.algorithm : canFind, map;
import std.array : array, split;
import std.conv : ConvException, to;
import std.regex : ctRegex, matchAll, matchFirst;
import std.string : lineSplitter, startsWith, strip;

struct Module
{
    string name;
    int layer;
    /// May import every module, except as onlyFor says.
    bool any;
    string[] imports;
    /// Imported module to the one part of it that may be used.
    string[string] onlyPart;
    /// Imported module to the programs that may use it.
    string[][string] onlyFor;
}

/// The module table. Throws when a row is not understood, so that a typing mistake cannot switch off a rule.
Module[string] readRules(string document)
{
    Module[string] modules;
    bool inSection;
    foreach (line; document.lineSplitter)
    {
        if (line.startsWith("#"))
        {
            if (inSection && modules.length > 0)
                break;
            inSection = line.strip == "## 2. Dependencies";
        }
        if (!inSection || !line.startsWith("|") || line.startsWith("| Layer") || line.startsWith("|---"))
            continue;
        auto row = readRow(line);
        if (row.name in modules)
            throw new Exception("two rows for " ~ row.name);
        modules[row.name] = row;
    }
    if (modules.length == 0)
        throw new Exception("found no dependency table under \"## 2. Dependencies\"");
    foreach (m; modules)
        foreach (name; m.imports ~ m.onlyFor.keys)
        {
            if (name !in modules)
                throw new Exception(m.name ~ " lists the unknown module " ~ name);
            if (modules[name].layer >= m.layer)
                throw new Exception(m.name ~ " lists " ~ name ~ ", which is not in a lower layer");
        }
    return modules;
}

private Module readRow(string line)
{
    const cells = line.split("|").map!strip.array;
    if (cells.length != 5)
        throw new Exception("expected three cells: " ~ line);

    Module result;
    try
        result.layer = cells[1].to!int;
    catch (ConvException)
        throw new Exception("not a layer number: " ~ line);
    const name = cells[2].matchFirst(ctRegex!"^\x60(\\w+)\x60$");
    if (name.empty)
        throw new Exception("not a module name: " ~ line);
    result.name = name[1];

    if (cells[3] == "(nothing)")
        return result;
    const any = cells[3].matchFirst(ctRegex!"^any module(?:; only (.+) may import \x60(\\w+)\x60)?$");
    if (!any.empty)
    {
        result.any = true;
        if (any[2].length > 0)
            result.onlyFor[any[2]] = any[1].matchAll(ctRegex!"\x60(\\w+)\x60").map!(found => found[1]).array;
        return result;
    }
    foreach (item; cells[3].split(","))
    {
        const found = item.strip.matchFirst(ctRegex!"^\x60(\\w+)\x60(?: \\(only \x60([\\w.]+)\x60\\))?$");
        if (found.empty)
            throw new Exception("cannot read \"" ~ item.strip ~ "\" in: " ~ line);
        result.imports ~= found[1];
        if (found[2].length > 0)
            result.onlyPart[found[1]] = found[2];
    }
    return result;
}

version (unittest)
{
    package string sampleDocument(string extraRow = "")
    {
        return "# Title\n\n## 2. Dependencies\n\n| Layer | Module | May import |\n|---:|---|---|\n"
            ~ "| 0 | \x60core\x60 | (nothing) |\n"
            ~ "| 1 | \x60platform\x60 | \x60core\x60 |\n"
            ~ "| 1 | \x60game\x60 | \x60core\x60 |\n"
            ~ "| 2 | \x60gpu\x60 | \x60core\x60, \x60platform\x60 |\n"
            ~ "| 2 | \x60content\x60 | \x60core\x60, \x60game\x60 (only \x60game.scripting\x60) |\n"
            ~ "| 3 | \x60formats\x60 | \x60core\x60 |\n"
            ~ "| 3 | \x60render\x60 | \x60core\x60, \x60gpu\x60 |\n"
            ~ extraRow
            ~ "| 5 | \x60apps\x60 | any module; only \x60cook\x60 and \x60studio\x60 may import \x60formats\x60 |\n"
            ~ "\n## 3. Later\n\n| 0 | not a rule | at all |\n";
    }
}

unittest
{
    auto rules = readRules(sampleDocument);
    assert(rules.length == 8);
    assert(rules["core"].imports == [] && !rules["core"].any);
    assert(rules["render"].layer == 3 && rules["render"].imports == ["core", "gpu"]);
    assert(rules["content"].imports == ["core", "game"]);
    assert(rules["content"].onlyPart == ["game": "game.scripting"]);
    assert(rules["apps"].any && rules["apps"].onlyFor == ["formats": ["cook", "studio"]]);
}

unittest // every mistake in the table is an error
{
    import std.exception : assertThrown;

    assertThrown(readRules("no table"));
    foreach (row; [
        "| 3 | \x60audio\x60 | \x60core\x60 and \x60gpu\x60 |\n",
        "| 3 | \x60audio\x60 | core |\n",
        "| 3 | \x60audio\x60 | \x60nowhere\x60 |\n",
        "| 2 | \x60audio\x60 | \x60gpu\x60 |\n",
        "| x | \x60audio\x60 | \x60core\x60 |\n",
        "| 3 | audio | \x60core\x60 |\n",
        "| 3 | \x60audio\x60 |\n",
        "| 3 | \x60render\x60 | \x60core\x60 |\n",
    ])
        assertThrown(readRules(sampleDocument(row)), row);
}
