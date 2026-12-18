/// Finds what matters in D source text: the module name, the imports and the platform versions.
module checkdeps.scan;

import std.algorithm : countUntil, map, startsWith;
import std.array : array, split;
import std.ascii : isAlphaNum, isWhite;
import std.string : indexOf, strip;

struct Found
{
    string text;
    size_t line;
}

/// The name after "module", or an empty text.
string moduleName(const(char)[] code) pure @safe
{
    const at = findWord(code, "module", 0);
    if (at == code.length)
        return "";
    const end = statementEnd(code, at);
    return code[at + "module".length .. end].strip.idup;
}

/// Every imported module: public, static, renamed, selective, local or listed with others.
Found[] imports(const(char)[] code) pure @safe
{
    Found[] found;
    enum word = "import";
    for (size_t at = findWord(code, word, 0); at < code.length; at = findWord(code, word, at + word.length))
    {
        const start = at + word.length;
        if (code[start .. $].strip.startsWith("("))
            continue; // a string import or an import type, which names no module
        auto list = code[start .. statementEnd(code, start)];
        const colon = list.indexOf(':');
        if (colon >= 0)
            list = list[0 .. colon]; // what follows are symbols
        foreach (part; list.split(','))
        {
            const equals = part.indexOf('=');
            found ~= Found(part[equals + 1 .. $].strip.idup, lineOf(code, at));
        }
    }
    return found;
}

/// Every version (Name) condition.
Found[] versions(const(char)[] code) pure @safe
{
    Found[] found;
    enum word = "version";
    for (size_t at = findWord(code, word, 0); at < code.length; at = findWord(code, word, at + word.length))
    {
        const rest = code[at + word.length .. $].strip;
        if (!rest.startsWith("("))
            continue;
        const end = rest.indexOf(')');
        if (end > 0)
            found ~= Found(rest[1 .. end].strip.idup, lineOf(code, at));
    }
    return found;
}

/// The source with comments, strings and character literals replaced by spaces. Lines keep their numbers.
/// Token strings, q{}, are code and stay. With keepText, strings stay too.
char[] codeOnly(const(char)[] source, bool keepText = false) pure @safe
{
    auto code = source.dup;
    size_t i = 0;

    size_t past(size_t from, const(char)[] closing)
    {
        const found = from > source.length ? -1 : source[from .. $].indexOf(closing);
        return found < 0 ? source.length : from + found + closing.length;
    }

    size_t pastEscaped(size_t from, char quote)
    {
        while (from < source.length && source[from] != quote)
            from += source[from] == '\\' ? 2 : 1;
        return from + 1;
    }

    size_t pastNested(size_t from)
    {
        for (size_t depth = 1; depth > 0 && from < source.length;)
        {
            const rest = source[from .. $];
            const opens = rest.startsWith("/+"), closes = rest.startsWith("+/");
            depth += opens;
            depth -= closes;
            from += opens || closes ? 2 : 1;
        }
        return from;
    }

    size_t pastDelimited(size_t from)
    {
        if (from >= source.length)
            return from;
        const pair = "([{<".indexOf(source[from]);
        if (pair >= 0)
            return past(from, ")]}>"[pair] ~ "\"");
        if (!isWordPart(source[from]))
            return past(from + 1, source[from] ~ "\"");
        const lineEnd = source[from .. $].indexOf('\n');
        return lineEnd < 0 ? source.length : past(from, "\n" ~ source[from .. from + lineEnd].strip ~ "\"");
    }

    while (i < source.length)
    {
        const rest = source[i .. $];
        const prefixed = i == 0 || !isWordPart(source[i - 1]);
        size_t end = i;
        if (rest.startsWith("//"))
            end = past(i, "\n");
        else if (rest.startsWith("/*"))
            end = past(i + 2, "*/");
        else if (rest.startsWith("/+"))
            end = pastNested(i + 2);
        else if (prefixed && rest.startsWith("q\""))
            end = pastDelimited(i + 2);
        else if (prefixed && rest.startsWith("r\""))
            end = past(i + 2, "\"");
        else if (rest[0] == '\x60')
            end = past(i + 1, "\x60");
        else if (rest[0] == '"' || rest[0] == '\'')
            end = pastEscaped(i + 1, rest[0]);
        else
        {
            i++;
            continue;
        }
        const comment = rest.startsWith("//") || rest.startsWith("/*") || rest.startsWith("/+");
        if (keepText && !comment)
        {
            i = end;
            continue;
        }
        for (; i < end && i < source.length; i++)
            if (code[i] != '\n')
                code[i] = ' ';
    }
    return code;
}

private bool isWordPart(char c) pure nothrow @nogc @safe
{
    return isAlphaNum(c) || c == '_' || c >= 0x80;
}

/// Where the whole word next occurs, or the length of the code.
private size_t findWord(const(char)[] code, string word, size_t from) pure @safe
{
    while (from < code.length)
    {
        const found = code[from .. $].indexOf(word);
        if (found < 0)
            break;
        const at = from + found, end = at + word.length;
        if ((at == 0 || !isWordPart(code[at - 1])) && (end == code.length || !isWordPart(code[end])))
            return at;
        from = end;
    }
    return code.length;
}

private size_t statementEnd(const(char)[] code, size_t from) pure @safe
{
    const semicolon = code[from .. $].indexOf(';');
    return semicolon < 0 ? code.length : from + semicolon;
}

private size_t lineOf(const(char)[] code, size_t at) pure @safe
{
    size_t line = 1;
    foreach (char c; code[0 .. at])
        line += c == '\n';
    return line;
}

@safe pure unittest
{
    static string[] names(string source)
    {
        return imports(codeOnly(source)).map!(found => found.text).array;
    }

    assert(names("import a.b;") == ["a.b"]);
    assert(names("public static import a, b.c ;import d;") == ["a", "b.c", "d"]);
    assert(names("import a, b : x, y = z;") == ["a", "b"]);
    assert(names("import short_ = a.long_;") == ["a.long_"]);
    assert(names("import\n  a.b\n  ;") == ["a.b"]);
    assert(names("void f() { import a : g; g(); }") == ["a"]);
    assert(names("enum s = import(\"file.txt\"); alias T = imported!\"x\".T;") == []);
    assert(names("int important; int reimport; // import a;\n") == []);
}

@safe pure unittest // text that only looks like an import
{
    foreach (source; [
        "/* import a; */", "/+ /+ import a; +/ import b; +/", "\"import a;\"", "\"\\\" import a;\"",
        "r\"\\\" ~ \"import a;\"", "\x60import a;\x60", "q\"(import a;)\"", "q\"END\nimport a;\nEND\"", "q\"/import a;/\"",
    ])
        assert(imports(codeOnly(source)) == [], source);
    assert(imports(codeOnly("char c = '\"'; import a; char d = '\"';")).length == 1);
    assert(imports(codeOnly("char c = '\\''; import a;")).length == 1);
    assert(imports(codeOnly("mixin(q{import a;});")).length == 1);
}

@safe pure unittest
{
    const code = codeOnly("/* one\ntwo */ module a.b;\n\nimport c;\nversion (linux) {}\nversion = x;");
    assert(moduleName(code) == "a.b");
    assert(imports(code) == [Found("c", 4)]);
    assert(versions(code) == [Found("linux", 5)]);
}

@safe pure unittest // unfinished text must not fail
{
    foreach (source; ["", "import", "import a", "\"", "'\\", "/*", "/+ /+", "q\"", "q\"(", "q\"A", "r\"", "version (", "module"])
    {
        const code = codeOnly(source);
        assert(code.length == source.length);
        imports(code);
        versions(code);
        moduleName(code);
    }
}
