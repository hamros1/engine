/// Breaks a text into lines.
module engine.ui.wrap;

import engine.scene.font : Font;

/// Keep words intact. Use the same glyph advances for measuring and painting. A line break always begins a new line.
const(char)[][] wrapText(const ref Font font, const(char)[] value, float width) @safe
{
    import std.string : indexOf;

    const end = value.indexOf('\n');
    if (end >= 0)
        return (end ? wrapText(font, value[0 .. end], width) : [value[0 .. 0]])
            ~ (end + 1 < value.length ? wrapText(font, value[end + 1 .. $], width) : [value[$ .. $]]);
    const(char)[][] lines;
    size_t start, last;
    foreach (i; 0 .. value.length + 1)
    {
        if (i != value.length && value[i] != ' ')
            continue;
        if (last > start && font.widthOf(value[start .. i]) > width)
        {
            lines ~= value[start .. last];
            start = last + 1;
        }
        last = i;
    }
    if (start < value.length)
        lines ~= value[start .. $];
    return lines;
}

/// The same for what players write: a word that is wider than a line is broken between two letters.
const(char)[][] wrapLetters(const ref Font font, const(char)[] value, float width) @safe
{
    import std.algorithm : max;
    import std.utf : stride;

    const(char)[][] lines;
    foreach (line; wrapText(font, value, width))
    {
        while (font.widthOf(line) > width)
        {
            const part = cutText(font, line, width);
            const end = max(part.length, stride(line));     // one letter at least
            lines ~= line[0 .. end];
            line = line[end .. $];
        }
        if (line.length)
            lines ~= line;
    }
    return lines;
}

/// As much of it as fits, for a name on something small.
const(char)[] cutText(const ref Font font, const(char)[] value, float width) @safe
{
    import std.utf : strideBack;

    while (value.length && font.widthOf(value) > width)
        value = value[0 .. $ - strideBack(value)];
    return value;
}

@safe unittest // Fit on the word boundary, including the space, using the current font.
{
    import engine.core.math : Vec4;
    import engine.scene.font : Letter;

    Font font;
    font.letters['a'] = Letter(Vec4.init, 0, 0, 5, 8, 5);
    font.letters[' '] = Letter(Vec4.init, 0, 0, 0, 0, 2);
    assert(wrapText(font, "aa a a", 21) == ["aa a", "a"]);
    assert(wrapText(font, "aa a a", 20) == ["aa", "a a"]);
    assert(wrapText(font, "aaa aa", 5) == ["aaa", "aa"]);
    assert(!wrapText(font, "", 10).length);
    assert(wrapText(font, "aa a\n\na", 10) == ["aa", "a", "", "a"] && wrapText(font, "a\n", 10) == ["a", ""]);
    assert(wrapLetters(font, "aaaaa a", 12) == ["aa", "aa", "a", "a"] && wrapLetters(font, "aa", 1) == ["a", "a"] && wrapLetters(font, "a a", 15) == ["a a"]);
    assert(cutText(font, "aaa", 12) == "aa" && cutText(font, "aaa", 1) == "");
}
