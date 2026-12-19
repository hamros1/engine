/// Finds names of content, such as spells and classes, in the engine's code. Content belongs in data/.
module checkdeps.names;

import checkdeps.check : Problem, SourceFile;
import checkdeps.scan : codeOnly;
import std.algorithm : canFind, filter, map;
import std.array : array, join, split;
import std.ascii : isAlphaNum, isUpper, toLower;
import std.string : indexOf, lineSplitter, startsWith, strip;

/// Names that are also the general word for a rule, so the rules must be able to say them.
private immutable general = ["stealth"];

/// The [names] of the rows in text tables.
string[] rowNames(const SourceFile[] tables) pure @safe
{
    string[] names;
    foreach (table; tables)
        names ~= rowsOf(table);
    return names.filter!(name => !general.canFind(name)).array;
}

string[] rowsOf(const SourceFile table) pure @safe
{
    string[] names;
    foreach (line; table.content.lineSplitter)
        if (line.startsWith("[") && line.canFind(']'))
            names ~= line[1 .. line.indexOf(']')].strip;
    return names;
}

/// Tests may name content, and scripts in the module "content" are about it.
Problem[] checkNames(const string[] names, const SourceFile[] files) pure @safe
{
    Problem[] problems;
    const wanted = names.map!(name => name.split("_")).array;
    foreach (file; files)
    {
        const parts = file.path.split("/");
        if (parts.canFind("test") || parts[0] == "content" || !file.path.canFind(".d"))
            continue;
        size_t number;
        foreach (line; codeOnly(file.content, true).lineSplitter)
        {
            number++;
            foreach (words; wordsIn(line))
                foreach (name; wanted)
                    if (words.canFind(name))
                        problems ~= Problem(file.path, number, "names the content \"" ~ name.join("_") ~ "\" (C2)");
        }
    }
    return problems;
}

/// Each identifier as its lower-case words: frostNova and frost_nova both give frost, nova.
private string[][] wordsIn(const(char)[] line) pure @safe
{
    string[][] identifiers;
    string[] words;
    string word;
    void endWord()
    {
        if (word != "")
            words ~= word;
        word = "";
    }

    foreach (i, char c; line)
    {
        if (isAlphaNum(c))
        {
            if (isUpper(c) && i > 0 && !isUpper(line[i - 1]))
                endWord();
            word ~= toLower(c);
            continue;
        }
        endWord();
        if (c != '_' && words.length)
        {
            identifiers ~= words;
            words = null;
        }
    }
    endWord();
    return words.length ? identifiers ~ words : identifiers;
}

@safe pure unittest
{
    const names = rowNames([SourceFile("data/spells.txt", "# [no]\n[frost_nova]  # 1\nid = 1\n[mage]\n[stealth]\n")]);
    assert(names == ["frost_nova", "mage"]);
    static string[] found(string path, string code)
    {
        return checkNames(["frost_nova", "mage"], [SourceFile(path, code)]).map!(problem => problem.toString).array;
    }

    assert(found("game/a.d", "int damage;\nif (id == frostNovaId) {}") == ["game/a.d:2: names the content \"frost_nova\" (C2)"]);
    assert(found("game/a.d", "auto s = \"frost_nova\";").length == 1);
    assert(found("game/a.d", "class Mage {}").length == 1);
    assert(found("game/a.d", "int frost, nova; // a mage's frost nova\nint image, frosty;") == []);
    assert(found("game/test/a.d", "enum mage = 1;") == []);
}
