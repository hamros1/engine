/// Reads tables written by people. Rows refer to each other by name; numbers are looked up here.
///
///     # a comment
///     [fireball]
///     id = 1
///     schools = fire, arcane
///     targets.shape = circle
module engine.core.tabletext;

import engine.core.flags : Flags;
import engine.core.math : Vector;
import engine.core.table : isTable, Key, MaxLength, Numbered, Optional, Ref, Table, tableError;
import std.algorithm : canFind, countUntil, startsWith;
import std.array : split;
import std.conv : ConvException, text, to;
import std.string : indexOf, lineSplitter, strip, stripRight;
import std.traits : EnumMembers, FieldNameTuple, getUDAs, hasUDA, isSomeString;

/// Says which table and line is wrong, and why.
final class TableTextException : Exception
{
    this(string table, size_t line, string message) pure @safe
    {
        super(text(table, ":", line, ": ", message));
    }
}

/// Fills a struct whose fields are arrays of records, such as SpellDef[] spells. Files maps a table's name
/// to its text. A table without a file is empty, and a file without a table is an error.
T loadTables(T)(const string[string] files) @safe
{
    Row[][string] rows;
    ulong[string][string] ids;
    T result;

    static foreach (i; 0 .. T.tupleof.length)
    {{
        alias Record = typeof(T.tupleof[i][0]);
        static assert(isTable!Record, tableError!Record);
        enum table = tableName!Record;
        if (auto source = table in files)
        {
            rows[table] = readRows(table, *source);
            ids[table] = readIds!Record(rows[table]);
        }
    }}
    foreach (name, source; files)
        if (name !in rows)
            throw new TableTextException(name, 1, "there is no such table");

    static foreach (i; 0 .. T.tupleof.length)
    {{
        alias Record = typeof(T.tupleof[i][0]);
        enum table = tableName!Record;
        foreach (row; rows.get(table, null))
            result.tupleof[i] ~= readRecord!Record(table, row, ids);
    }}
    return result;
}

/// The names of a table's rows, in order. Code that needs a certain row of a numbered table finds its number so: the first is 1.
string[] rowNames(string table, string source) pure @safe
{
    string[] names;
    foreach (row; readRows(table, source))
        names ~= row.name;
    return names;
}

/// Append complete rows. Read the new file separately so a stray field cannot extend the previous row.
string added(string table, string source, string addition) pure @safe
{
    const names = rowNames(table, source);
    foreach (row; readRows(table, addition))
        if (names.canFind(row.name))
            throw new TableTextException(table, row.line, "a second row called " ~ row.name);
    return source ~ "\n" ~ addition;
}

/// The table with some fields changed: patch has rows of the same names, with only what differs. A name that the table lacks is an error.
string patched(string table, string source, string patch) pure @safe
{
    auto rows = readRows(table, source);
    foreach (change; readRows(table, patch))
    {
        const at = rows.countUntil!(row => row.name == change.name);
        if (at < 0)
            throw new TableTextException(table, change.line, "there is no " ~ change.name ~ " to change");
        foreach (field; change.fields)
        {
            const known = rows[at].fields.countUntil!(one => one.name == field.name);
            if (known < 0)
                rows[at].fields ~= field;
            else
                rows[at].fields[known] = field;
        }
    }
    string result;
    foreach (row; rows)
    {
        result ~= "[" ~ row.name ~ "]\n";
        foreach (field; row.fields)
            result ~= field.name ~ " = " ~ field.value ~ "\n";
    }
    return result;
}

@safe unittest
{
    import std.exception : collectExceptionMsg;

    assert(rowNames("t", added("t", "[a]\nx = 1", "[b]\nx = 2")) == ["a", "b"]);
    assert(collectExceptionMsg(added("t", "[a]", "[b]\n[a]")) == "t:2: a second row called a");
    assert(collectExceptionMsg(added("t", "[a]", "x = 1")) == "t:1: a value before the first [name]");
    assert(patched("t", "[a]\nx = 1\ny = 2\n[b]\nx = 3\n", "[b]   # why\nz = 5\nx = 4\n") == "[a]\nx = 1\ny = 2\n[b]\nx = 4\nz = 5\n");
    assert(collectExceptionMsg(patched("t", "[a]\n", "\n[c]\nx = 1\n")) == "t:2: there is no c to change");
}

@safe unittest
{
    assert(rowNames("t", "[b]\n[a]   # second\n") == ["b", "a"]);
}

private enum tableName(Record) = getUDAs!(Record, Table)[0].name;

private struct Field
{
    string name;
    string value;
    size_t line;
}

private struct Row
{
    string name;
    size_t line;
    Field[] fields;
}

private Row[] readRows(string table, string source) pure @safe
{
    Row[] rows;
    bool[string] names;
    size_t number;
    foreach (whole; source.lineSplitter)
    {
        number++;
        const comment = whole.indexOf('#');
        const line = (comment < 0 ? whole : whole[0 .. comment]).strip;
        if (line == "")
            continue;
        if (line[0] == '[')
        {
            if (line[$ - 1] != ']' || line.length < 3)
                throw new TableTextException(table, number, "expected [name]");
            const name = line[1 .. $ - 1].strip;
            if (name in names)
                throw new TableTextException(table, number, "a second row called " ~ name);
            names[name] = true;
            rows ~= Row(name, number);
            continue;
        }
        const equals = line.indexOf('=');
        if (equals <= 0)
            throw new TableTextException(table, number, "expected name = value");
        if (rows.length == 0)
            throw new TableTextException(table, number, "a value before the first [name]");
        const field = Field(line[0 .. equals].stripRight, line[equals + 1 .. $].strip, number);
        foreach (earlier; rows[$ - 1].fields)
            if (earlier.name == field.name)
                throw new TableTextException(table, number, field.name ~ " is given twice");
        rows[$ - 1].fields ~= field;
    }
    return rows;
}

private ulong[string] readIds(Record)(const Row[] rows) @safe
{
    enum table = tableName!Record, key = fieldName!(Record, 0);
    ulong[string] ids;
    bool[ulong] taken;
    foreach (index, row; rows)
    {
        ulong id;
        foreach (field; row.fields)
            if (field.name == key)
                id = parseNumber!ulong(table, field);
        static if (hasUDA!(Record.tupleof[0], Numbered))
        {
            if (id != 0)
                throw new TableTextException(table, row.line, "rows of this table are numbered automatically");
            id = index + 1;
        }
        if (id == 0)
            throw new TableTextException(table, row.line, row.name ~ " needs a " ~ key ~ " above 0");
        if (id in taken)
            throw new TableTextException(table, row.line, text(key, " ", id, " is used twice"));
        taken[id] = true;
        ids[row.name] = id;
    }
    return ids;
}

private Record readRecord(Record)(string table, const Row row, const ulong[string][string] ids) @safe
{
    Record record;
    foreach (field; row.fields)
        if (field.name != fieldName!(Record, 0) && !assign(record, field.name, table, field, ids))
            throw new TableTextException(table, field.line, "there is no field " ~ field.name);
    record.tupleof[0] = toId!(typeof(record.tupleof[0]))(table, row.line, ids[table][row.name]);
    static foreach (i; 1 .. Record.tupleof.length)
        static if (!is(Target!(Record, i) == void) && !hasUDA!(Record.tupleof[i], Optional))
            if (record.tupleof[i] == typeof(record.tupleof[i]).init)
                throw new TableTextException(table, row.line, row.name ~ " needs a " ~ fieldName!(Record, i));
    return record;
}

/// D keywords end in "_" in the record, and are written without it.
private template fieldName(Record, size_t i)
{
    enum written = __traits(identifier, Record.tupleof[i]);
    enum fieldName = written[$ - 1] == '_' ? written[0 .. $ - 1] : written;
}

/// The record that a @Ref field names, or void.
private template Target(Record, size_t i)
{
    alias Target = void;
    static foreach (attribute; __traits(getAttributes, Record.tupleof[i]))
        static if (is(attribute == Ref!R, R))
            Target = R;
}

/// A struct that is written as one value: an Id, a set of flags or a vector.
private enum isSingleValue(T) = !is(T == struct) || is(T == Flags!E, E) || is(T == Vector!n, int n) || __traits(hasMember, T, "value");

private bool assign(Record)(ref Record record, string name, string table, const Field field,
    const ulong[string][string] ids) @safe
{
    static foreach (i; 0 .. Record.tupleof.length)
    {{
        alias F = typeof(Record.tupleof[i]);
        enum own = fieldName!(Record, i);
        static if (hasUDA!(Record.tupleof[i], Key))
        {
            // readIds has read it
        }
        else static if (!isSingleValue!F)
        {
            if (name.startsWith(own ~ "."))
                return assign(record.tupleof[i], name[own.length + 1 .. $], table, field, ids);
        }
        else if (name == own)
        {
            static if (is(F == E[], E) && !isSomeString!F)
            {
                foreach (part; field.value.split(','))
                    record.tupleof[i] ~= parse!(E, Target!(Record, i))(table, Field(name, part.strip, field.line), ids);
            }
            else
                record.tupleof[i] = parse!(F, Target!(Record, i))(table, field, ids);
            static if (hasUDA!(Record.tupleof[i], MaxLength))
                if (record.tupleof[i].length > getUDAs!(Record.tupleof[i], MaxLength)[0].value)
                    throw new TableTextException(table, field.line, name ~ " is too long");
            return true;
        }
    }}
    return false;
}

private F parse(F, Referred)(string table, const Field field, const ulong[string][string] ids) @safe
{
    static if (!is(Referred == void))
    {
        if (auto names = tableName!Referred in ids)
            if (auto id = field.value in *names)
                return toId!F(table, field.line, *id);
        throw new TableTextException(table, field.line, "there is no " ~ field.value ~ " in " ~ tableName!Referred);
    }
    else static if (is(F == Flags!E, E))
    {
        F set;
        foreach (part; field.value.split(','))
            set.add(parse!(E, void)(table, Field(field.name, part.strip, field.line), ids));
        return set;
    }
    else static if (is(F == enum))
    {
        static foreach (member; __traits(allMembers, F))
            if (field.value == member)
                return __traits(getMember, F, member);
        throw new TableTextException(table, field.line, "there is no " ~ F.stringof ~ " called " ~ field.value);
    }
    else static if (is(F == Vector!n, int n))
    {
        const parts = field.value.split(',');
        if (parts.length != n)
            throw new TableTextException(table, field.line, text(field.name, " needs ", n, " numbers"));
        F vector;
        foreach (i, ref component; vector.tupleof)
            component = parseNumber!float(table, Field(field.name, parts[i].strip, field.line));
        return vector;
    }
    else static if (is(F == string))
        return field.value;
    else
        return parseNumber!F(table, field);
}

/// Also reads true and false.
private F parseNumber(F)(string table, const Field field) @safe
{
    try
        return field.value.to!F;
    catch (ConvException)
        throw new TableTextException(table, field.line, "\"" ~ field.value ~ "\" is not a valid " ~ F.stringof);
}

private F toId(F)(string table, size_t line, ulong id) @safe
{
    static if (is(F == struct))
        return F(toId!(typeof(F.value))(table, line, id));
    else
    {
        if (id > F.max)
            throw new TableTextException(table, line, text(id, " is too large for this table"));
        return cast(F) id;
    }
}

version (unittest)
{
    import engine.core.ids : Id;

    private enum School { fire, frost }
    private alias SpellId = Id!"test spell";

    private struct Area
    {
        float radius = 1;
        bool behind;
    }

    @Table("spells") private struct Spell
    {
        @Key SpellId id;
        @MaxLength(8) string name;
        Flags!School schools;
        School main;
        int amount;
        Area area;
        Vector!3 place;
        @Optional @Ref!Spell SpellId next;
    }

    @Table("lists") private struct List
    {
        @Key @Numbered uint id;
        @Ref!Spell @MaxLength(2) SpellId[] spells;
        @MaxLength(4) float[] shares;
        ubyte class_;
    }

    private struct Tables
    {
        Spell[] spells;
        List[] lists;
    }

    private string failure(string spells, string lists = "") @safe
    {
        try
            loadTables!Tables(["spells": spells, "lists": lists]);
        catch (TableTextException e)
            return e.msg;
        return null;
    }
}

@safe unittest
{
    const tables = loadTables!Tables([
        "spells": "# spells\n[bolt]\nid = 7\nname = Bolt # shown\nschools = fire, frost\nmain = frost\n"
            ~ "amount = -3\narea.radius = 2.5\narea.behind = true\nplace = 1, -2, 0.5\nnext = wave\n\n[wave]\nid = 9\n",
        "lists": "[a]\nspells = wave, bolt\nshares = 1, 0.5\nclass = 3\n[b]\nspells = bolt\n",
    ]);
    assert(tables.spells == [
        Spell(SpellId(7), "Bolt", Flags!School(School.fire, School.frost), School.frost, -3, Area(2.5, true),
            Vector!3(1, -2, 0.5), SpellId(9)),
        Spell(SpellId(9)),
    ]);
    assert(tables.lists == [
        List(1, [SpellId(9), SpellId(7)], [1, 0.5], 3),
        List(2, [SpellId(7)]),
    ]);
}

@safe unittest // mistakes name their line
{
    assert(failure("[a]\nid = 1\ntypo = 2") == "spells:3: there is no field typo");
    assert(failure("[a]\nid = 1\nmain = fier") == "spells:3: there is no School called fier");
    assert(failure("[a]\nid = 1\nnext = b") == "spells:3: there is no b in spells");
    assert(failure("[a]\nid = 1\namount = 1.5") == "spells:3: \"1.5\" is not a valid int");
    assert(failure("[a]\nid = 1\nname = far too long") == "spells:3: name is too long");
    assert(failure("[a]\nid = 1\nid = 2") == "spells:3: id is given twice");
    assert(failure("[a]\nid = 1\narea.size = 2") == "spells:3: there is no field area.size");
    assert(failure("[a]\nid = 1\nplace = 1, 2") == "spells:3: place needs 3 numbers");
    assert(failure("[a]") == "spells:1: a needs a id above 0");
    assert(failure("[a]\nid = 1\n[a]\nid = 2") == "spells:3: a second row called a");
    assert(failure("[a]\nid = 1\n[b]\nid = 1") == "spells:3: id 1 is used twice");
    assert(failure("[a]\nid = 5000000000") == "spells:1: 5000000000 is too large for this table");
    assert(failure("id = 1") == "spells:1: a value before the first [name]");
    assert(failure("[a]\nnonsense") == "spells:2: expected name = value");
    assert(failure("[a]\nid = 1", "[x]") == "lists:1: x needs a spells");
    assert(failure("[a]\nid = 1", "[x]\nspells = a, a, a") == "lists:2: spells is too long");
    assert(failure("[a]\nid = 1", "[x]\nid = 4\nspells = a") == "lists:1: rows of this table are numbered automatically");
}
