/// Compares source files and dub.json files with the rules. Reads no files itself.
module checkdeps.check;

import checkdeps.rules : Module;
import checkdeps.scan : codeOnly, imports, moduleName, versions;
import std.algorithm : canFind, endsWith, filter, map, sort, startsWith;
import std.array : array, join, split;
import std.conv : text;
import std.json : JSONException, JSONType, JSONValue, parseJSON;

/// The path is relative to the repository and uses '/'.
struct SourceFile
{
    string path;
    string content;
}

struct Problem
{
    string path;
    size_t line;
    string message;

    string toString() const pure @safe
    {
        return text(path, ":", line, ": ", message);
    }
}

/// Every D module is engine.<module>..., because the D runtime already owns the names core.*.
enum root = "engine.";

/// Rule P1: the operating system is reached only through the module "platform".
private immutable osModules = [
    "core.sys", "core.thread", "std.concurrency", "std.file", "std.mmfile", "std.net", "std.parallelism",
    "std.process", "std.socket", "std.stdio",
];
private immutable osVersions = [
    "Windows", "Win32", "Win64", "linux", "Posix", "OSX", "FreeBSD", "Android",
];
/// Rule G5: a simulation that reads a clock or global random state cannot be repeated.
private immutable clockAndChance = ["core.time", "std.datetime", "std.random"];

Problem[] check(const Module[string] rules, const SourceFile[] files)
{
    Problem[] problems;
    bool[string] used, described, exists;
    foreach (file; files)
        if (file.path.endsWith("/dub.json"))
            exists[file.path[0 .. $ - "/dub.json".length]] = true;
    foreach (file; files)
    {
        const parts = file.path.split("/");
        if (parts.length < 2 || parts[0] !in rules)
        {
            problems ~= Problem(file.path, 1, "is not inside a module listed in ARCHITECTURE.md");
            continue;
        }
        // Each program under apps is a package of its own.
        const rule = rules[parts[0]];
        const program = rule.any && parts.length > 2 ? parts[1] : "";
        const home = program == "" ? rule.name : rule.name ~ "/" ~ program;
        if (file.path == home ~ "/dub.json")
        {
            described[home] = true;
            problems ~= checkPackage(rules, rule, program, file, exists);
        }
        else if (file.path.endsWith(".d") || file.path.endsWith(".di"))
        {
            used[home] = true;
            problems ~= checkSource(rules, rule, program, file);
        }
    }
    foreach (home; used.keys.sort)
        if (home !in described)
            problems ~= Problem(home ~ "/dub.json", 1, "is missing");
    return problems;
}

private Problem[] checkSource(const Module[string] rules, const Module rule, string program, const SourceFile file)
{
    Problem[] problems;
    void report(size_t line, string message)
    {
        problems ~= Problem(file.path, line, message);
    }

    const code = codeOnly(file.content);
    const own = root ~ rule.name;
    if (!isWithin(moduleName(code), own))
        report(1, "must be named " ~ own ~ " or " ~ own ~ ".something");

    const mayUseOs = rule.name == "platform" || rule.any;
    foreach (found; imports(code))
    {
        const name = found.text;
        if (name.startsWith(root))
        {
            const message = refusal(rules, rule, program, name[root.length .. $]);
            if (message != "")
                report(found.line, message);
        }
        else if (!["core", "std", "etc", "object"].canFind(name.split(".")[0]))
            report(found.line, name ~ " is neither ours nor D's");
        else if (!mayUseOs && osModules.canFind!(os => isWithin(name, os)))
            report(found.line, name ~ " calls the operating system; only platform may (P1)");
        else if (rule.name == "game" && clockAndChance.canFind!(banned => isWithin(name, banned)))
            report(found.line, name ~ " makes the simulation unrepeatable (G5)");
    }
    if (rule.name != "platform")
        foreach (found; versions(code))
            if (osVersions.canFind(found.text))
                report(found.line, "version (" ~ found.text ~ ") outside platform (P1)");
    return problems;
}

/// Why the module may not import that one, or an empty text. The name comes without "engine.".
private string refusal(const Module[string] rules, const Module rule, string program, string imported)
{
    const target = imported.split(".")[0];
    if (target !in rules)
        return imported ~ " is not a module in ARCHITECTURE.md";
    if (target == rule.name)
        return "";
    if (rule.any)
    {
        if (auto programs = target in rule.onlyFor)
            if (!(*programs).canFind(program))
                return "only " ~ (*programs).join(" and ") ~ " may import " ~ target;
        return "";
    }
    if (!rule.imports.canFind(target))
        return rule.name ~ " may not import " ~ target;
    if (auto part = target in rule.onlyPart)
        if (!isWithin(imported, *part))
            return rule.name ~ " may import only " ~ *part ~ " from " ~ target;
    return "";
}

/// A package must depend on exactly the modules in its row, as far as they exist yet. Programs choose theirs freely.
private Problem[] checkPackage(const Module[string] rules, const Module rule, string program, const SourceFile file,
    const bool[string] exists)
{
    Problem[] problems;
    void report(string message)
    {
        problems ~= Problem(file.path, 1, message);
    }

    JSONValue json;
    try
        json = parseJSON(file.content);
    catch (JSONException e)
    {
        report("is not valid JSON: " ~ e.msg);
        return problems;
    }

    const up = program == "" ? "../" : "../../";
    bool[string] listed;
    foreach (dependency; dependencies(json))
    {
        const name = dependency.name.startsWith("engine-") ? dependency.name["engine-".length .. $] : "";
        if (name !in rules)
        {
            report("depends on " ~ dependency.name ~ ", which is not a module of ours");
            continue;
        }
        listed[name] = true;
        if (dependency.path != up ~ name)
            report(dependency.name ~ " must have the path " ~ up ~ name);
        const part = name in rule.onlyPart;
        const message = refusal(rules, rule, program, part ? *part : name);
        if (message != "")
            report(message);
    }
    if (!rule.any)
        foreach (name; rule.imports)
            if (name in exists && name !in listed)
                report("must depend on engine-" ~ name);
    return problems;
}

private struct Dependency
{
    string name;
    string path;
}

/// All dependencies, also those inside configurations and sub-packages.
private Dependency[] dependencies(const JSONValue json)
{
    Dependency[] result;
    if (json.type == JSONType.array)
        foreach (element; json.array)
            result ~= dependencies(element);
    if (json.type != JSONType.object)
        return result;
    foreach (key, value; json.object)
    {
        if (key != "dependencies" || value.type != JSONType.object)
        {
            result ~= dependencies(value);
            continue;
        }
        foreach (name, details; value.object)
        {
            const path = details.type == JSONType.object ? "path" in details.object : null;
            result ~= Dependency(name, path && path.type == JSONType.string ? path.str : "");
        }
    }
    return result;
}

/// Is it the module itself, or inside that package?
private bool isWithin(string name, string package_) pure @safe
{
    return name == package_ || name.startsWith(package_ ~ ".");
}

version (unittest)
{
    import checkdeps.rules : readRules, sampleDocument;

    private string[] messages(const SourceFile[] files...)
    {
        return check(readRules(sampleDocument), files).map!(problem => problem.toString).array;
    }

    /// Problems in one source file. Its missing dub.json is not of interest.
    private string[] inSource(string path, string content)
    {
        return messages(SourceFile(path, content)).filter!(message => !message.endsWith("is missing")).array;
    }
}

unittest // what is allowed
{
    assert(inSource("core/a.d", "module engine.core.a; import engine.core.b, std.array, core.bitop;") == []);
    assert(inSource("render/a.d", "module engine.render.a; import engine.gpu.texture;") == []);
    assert(inSource("platform/a.d", "module engine.platform.a; version (linux) import core.sys.linux.epoll;") == []);
    assert(inSource("content/a.d", "module engine.content.a; import engine.game.scripting.hooks;") == []);
    assert(inSource("apps/cook/a.d", "module engine.apps.cook.a; import engine.formats.png, std.stdio;") == []);
}

unittest // what is not
{
    assert(inSource("render/a.d", "module engine.render.a;\nimport engine.platform.window;")
        == ["render/a.d:2: render may not import platform"]);
    assert(inSource("core/a.d", "module engine.core.a; import engine.game.unit;").length == 1);
    assert(inSource("content/a.d", "module engine.content.a; import engine.game.unit;")
        == ["content/a.d:1: content may import only game.scripting from game"]);
    assert(inSource("content/a.d", "module engine.content.a; import engine.game.scriptingExtra;").length == 1);
    assert(inSource("apps/server/a.d", "module engine.apps.server.a; import engine.formats.png;")
        == ["apps/server/a.d:1: only cook and studio may import formats"]);
    assert(inSource("core/a.d", "module engine.core.a; import engine.typo;").length == 1);
    assert(inSource("core/a.d", "module engine.core.a; import bindbc.sdl;").length == 1);
    assert(inSource("core/a.d", "module engine.core.a; import std.stdio;").length == 1);
    assert(inSource("core/a.d", "module engine.core.a; version (Windows) {}").length == 1);
    assert(inSource("game/a.d", "module engine.game.a; import std.random;").length == 1);
    assert(inSource("core/a.d", "import std.array;").length == 1);
    assert(inSource("core/a.d", "module engine.corelike.a;").length == 1);
    assert(inSource("stray/a.d", "module engine.stray.a;").length == 1);
    assert(inSource("a.d", "module a;").length == 1);
}

unittest // packages
{
    static string[] inPackage(string path, string json)
    {
        return messages(SourceFile(path, json));
    }

    enum core = "\"engine-core\": {\"path\": \"../core\"}", gpu = "\"engine-gpu\": {\"path\": \"../gpu\"}";
    assert(inPackage("core/dub.json", "{}") == []);
    assert(inPackage("render/dub.json", "{\"dependencies\": {" ~ core ~ ", " ~ gpu ~ "}}") == []);
    enum onlyCore = "{\"dependencies\": {" ~ core ~ "}}";
    assert(inPackage("render/dub.json", onlyCore) == []);       // there is no gpu yet
    assert(messages(SourceFile("render/dub.json", onlyCore), SourceFile("gpu/dub.json", onlyCore))
        == ["render/dub.json:1: must depend on engine-gpu"]);
    assert(inPackage("core/dub.json", "{\"configurations\": [{\"dependencies\": {" ~ gpu ~ "}}]}")
        == ["core/dub.json:1: core may not import gpu"]);
    assert(inPackage("core/dub.json", "{\"dependencies\": {\"vibe-d\": \"~>0.9\"}}").length == 1);
    assert(inPackage("platform/dub.json", "{\"dependencies\": {\"engine-core\": \"*\"}}").length == 1);
    assert(inPackage("content/dub.json",
        "{\"dependencies\": {" ~ core ~ ", \"engine-game\": {\"path\": \"../game\"}}}") == []);
    assert(inPackage("apps/cook/dub.json", "{\"dependencies\": {\"engine-formats\": {\"path\": \"../../formats\"}}}") == []);
    assert(inPackage("apps/game/dub.json", "{\"dependencies\": {\"engine-formats\": {\"path\": \"../../formats\"}}}").length == 1);
    assert(inPackage("core/dub.json", "{").length == 1);
    assert(messages(SourceFile("core/a.d", "module engine.core.a;")) == ["core/dub.json:1: is missing"]);
}
