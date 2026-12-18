/// WoW's data tables: rows of numbers and texts. The file has no column names; whoever reads it must know them.
module engine.formats.dbc;

import engine.core.bytes : ByteReader, WireException;

struct Dbc
{
    uint rows, columns;
    private const(ubyte)[] cells, texts;

    this(const(ubyte)[] file) pure @safe
    {
        auto reader = ByteReader(file);
        if (reader.take(4) != "WDBC")
            throw new WireException("not a DBC table");
        const rowCount = reader.get!uint, columnCount = reader.get!uint, rowSize = reader.get!uint, textSize = reader.get!uint;
        if (rowSize != ulong(columnCount) * 4 || ulong(rowCount) * rowSize > reader.remaining)
            throw new WireException("a table whose columns are not all four bytes, or that is cut short");
        rows = rowCount;
        columns = columnCount;
        cells = reader.take(size_t(rowCount) * rowSize);
        texts = reader.take(textSize);
        reader.finish();
    }

pure @safe:

    T get(T)(uint row, uint column) const
    if (is(T == uint) || is(T == int) || is(T == float))
    {
        if (row >= rows || column >= columns)
            throw new WireException("no such cell");
        return ByteReader(cells[(size_t(row) * columns + column) * 4 .. $]).get!T;
    }

    string text(uint row, uint column) const
    {
        import engine.formats.foreign : nameAt;

        return nameAt(texts, get!uint(row, column));
    }
}

@safe pure unittest
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    ByteWriter w;
    w.raw(['W', 'D', 'B', 'C']);
    foreach (value; [2u, 3u, 12u, 5u])
        w.put(value);
    w.put(7u); w.put(1.5f); w.put(1u);
    w.put(-8); w.put(0f); w.put(0u);
    w.raw([0, 'O', 'r', 'c', 0]);
    const whole = w.bytes.idup;

    const table = Dbc(whole);
    assert(table.rows == 2 && table.get!uint(0, 0) == 7 && table.get!float(0, 1) == 1.5f && table.text(0, 2) == "Orc");
    assert(table.get!int(1, 0) == -8 && table.text(1, 2) == "");
    assertThrown!WireException(table.get!uint(2, 0));
    assertThrown!WireException(table.text(0, 0));
    foreach (length; 0 .. whole.length)
        assertThrown!WireException(Dbc(whole[0 .. length]));
}
