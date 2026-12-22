/// A text that a person changes with the keyboard. It draws nothing: it knows the text, and where the next letter goes.
module engine.ui.textfield;

import engine.core.input : Key;
import engine.core.math : Vec2;
import engine.scene.font : Font;
import engine.ui.wrap : wrapText;
import std.algorithm : max, min;
import std.string : indexOf, lastIndexOf;
import std.utf : count, encode, stride, strideBack;

struct TextField
{
    size_t most;                    /// letters
    bool manyLines;
    private string value;
    private size_t cursor;          /// bytes before it, always between two letters

@safe:

    string text() const
    {
        return value;
    }

    void set(string text)
    {
        value = text;
        cursor = text.length;
    }

    size_t length() const
    {
        return value.count;
    }

    /// One letter, or the control letter of Backspace, Delete or Enter.
    void type(dchar letter)
    {
        if (letter == '\b')
        {
            const from = cursor ? cursor - strideBack(value, cursor) : 0;
            value = value[0 .. from] ~ value[cursor .. $];
            cursor = from;
            return;
        }
        if (letter == 0x7F)
        {
            if (cursor < value.length)
                value = value[0 .. cursor] ~ value[cursor + stride(value, cursor) .. $];
            return;
        }
        if (letter == '\r')
            letter = '\n';
        if (letter == '\n' ? !manyLines : letter < ' ')
            return;
        if (length >= most)
            return;
        char[4] bytes;
        const size = encode(bytes, letter);
        value = value[0 .. cursor] ~ bytes[0 .. size].idup ~ value[cursor .. $];
        cursor += size;
    }

    /// Lines are those of the text, not those that its width makes.
    void move(Key key)
    {
        const first = value[0 .. cursor].lastIndexOf('\n') + 1;
        const after = value[cursor .. $].indexOf('\n');
        const last = after < 0 ? value.length : cursor + after;
        const column = value[first .. cursor].count;
        switch (key)
        {
        case Key.left:
            cursor -= cursor ? strideBack(value, cursor) : 0;
            break;
        case Key.right:
            cursor += cursor < value.length ? stride(value, cursor) : 0;
            break;
        case Key.home:
            cursor = first;
            break;
        case Key.end:
            cursor = last;
            break;
        case Key.up:
            if (first)
                cursor = into(value[0 .. first - 1].lastIndexOf('\n') + 1, column);
            break;
        case Key.down:
            if (last < value.length)
                cursor = into(last + 1, column);
            break;
        default:
            break;
        }
    }

    /// So many letters into the line that begins there, or its end.
    private size_t into(size_t line, size_t column) const
    {
        while (column-- && line < value.length && value[line] != '\n')
            line += stride(value, line);
        return line;
    }

    /// Of the cursor, in pixels from the upper left corner of the text as it is drawn.
    Vec2 place(const ref Font font, float width) const
    {
        return placeOf(cursor, font, width);
    }

    private Vec2 placeOf(size_t index, const ref Font font, float width) const
    {
        const first = value[0 .. index].lastIndexOf('\n') + 1;
        const above = first ? wrapText(font, value[0 .. first - 1], width).length : 0;
        // The word that it stands in goes to the next line as a whole.
        size_t end = index;
        while (end < value.length && value[end] != ' ' && value[end] != '\n')
            end++;
        const lines = wrapText(font, value[first .. end], width);
        if (!lines.length)
            return Vec2(0, max(above, first ? 1 : 0) * font.height);
        const rest = end - index;
        const line = lines[$ - 1];
        return Vec2(font.widthOf(line[0 .. line.length - min(rest, line.length)]), (max(above, first ? 1 : 0) + lines.length - 1) * font.height);
    }

    /// Puts the cursor where somebody clicked.
    void point(Vec2 at, const ref Font font, float width)
    {
        float best = float.infinity;
        size_t index, found;
        for (;; index += stride(value, index))
        {
            const place = placeOf(index, font, width);
            const x = at.x - place.x, y = at.y - (place.y + font.height / 2);
            const far = (y < 0 ? -y : y) * 1000 + (x < 0 ? -x : x);     // the line first
            if (far < best)
            {
                best = far;
                found = index;
            }
            if (index >= value.length)
                break;
        }
        cursor = found;
    }
}

version (unittest)
{
    /// Every letter is 9 wide and takes 10, a line is 20 high.
    private Font sample() @safe
    {
        import engine.core.math : Vec4;
        import engine.scene.font : Letter;

        Font font = {height: 20};
        foreach (dchar letter; "abcdefgh å/")
            font.letters[letter] = Letter(Vec4.init, 0, 0, 9, 9, 9);
        return font;
    }
}

@safe unittest // typing in the middle, a letter of two bytes, and the limit
{
    TextField field = {most: 5};
    foreach (dchar letter; "abå")
        field.type(letter);
    field.move(Key.left);
    field.type('c');
    assert(field.text == "abcå" && field.length == 4);
    field.move(Key.end);
    field.type('\b');
    assert(field.text == "abc");
    field.move(Key.home);
    field.type(0x7F);
    field.type('\b');
    field.type('\r');
    assert(field.text == "bc");
    foreach (_; 0 .. 5)
        field.type('d');
    assert(field.text == "dddbc");
}

@safe unittest // up and down keep the column as far as the other line goes
{
    TextField field = {most: 50, manyLines: true};
    foreach (dchar letter; "abcd\ra\rabc")
        field.type(letter);
    assert(field.text == "abcd\na\nabc");
    field.move(Key.up);
    field.type('g');
    assert(field.text == "abcd\nag\nabc");
    field.move(Key.up);
    field.type('h');
    assert(field.text == "abhcd\nag\nabc");
    field.move(Key.down);
    field.move(Key.down);
    field.type('e');
    assert(field.text == "abhcd\nag\nabe" ~ "c");
}

@safe unittest // The cursor stands where the letter will be drawn, also after a break that the width made.
{
    const font = sample;
    TextField field = {most: 50, manyLines: true};
    assert(field.place(font, 60) == Vec2(0, 0));
    field.set("abc abc");                   // 7 letters are 70 wide: two lines
    assert(field.place(font, 60) == Vec2(30, 20));
    foreach (_; 0 .. 2)
        field.move(Key.left);
    assert(field.place(font, 60) == Vec2(10, 20));
    field.set("ab\n");
    assert(field.place(font, 60) == Vec2(0, 20));
    field.set("\n\nab");
    assert(field.place(font, 60) == Vec2(20, 40));
    field.set("abc abc");
    field.point(Vec2(12, 30), font, 60);
    field.type('d');
    assert(field.text == "abc adbc");
    field.point(Vec2(500, 3), font, 60);
    field.type('e');
    assert(field.text == "abc eadbc" || field.text == "abce adbc");
}
