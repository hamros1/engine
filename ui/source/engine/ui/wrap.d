/// Breaks a text into lines.
module engine.ui.wrap;

import engine.scene.font : Font;

/// Keep words intact. Use the same glyph advances for measuring and painting.
const(char)[][] wrapText(const ref Font font, const(char)[] value, float width) @safe
{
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
}
