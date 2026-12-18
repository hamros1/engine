/// How a data table is declared. The record type is the schema; the reader is generated elsewhere.
module engine.core.table;

import engine.core.flags : Flags;
import engine.core.hash : stableHash;
import std.conv : text;
import std.traits : EnumMembers, getUDAs, hasUDA, isDynamicArray, isStaticArray, isFloatingPoint,
    isIntegral, isSomeString, OriginalType;

/// On the record: the name of the table.
struct Table
{
    string name;
}

/// On the first field: the row's id.
struct Key
{
}

/// Beside Key: rows are numbered in file order. Only for tables that no other table and no saved data names.
struct Numbered
{
}

/// The longest string or array allowed. Required on both.
struct MaxLength
{
    uint value;
}

/// On an id: the row must exist in that table.
struct Ref(Record)
{
}

/// With Ref: zero is allowed and means none.
struct Optional
{
}

enum isTable(T) = tableError!T is null;

/// Why a record cannot be a table, or null.
string tableError(T)()
{
    static if (!is(T == struct) || !hasUDA!(T, Table))
        return T.stringof ~ " has no @Table";
    else static if (T.tupleof.length == 0 || !hasUDA!(T.tupleof[0], Key))
        return T.stringof ~ " must begin with its @Key";
    else
    {
        static foreach (i; 0 .. T.tupleof.length)
        {
            static if (i > 0 && hasUDA!(T.tupleof[i], Key))
                return fieldName!(T, i) ~ " is a second @Key";
            static if (isDynamicArray!(typeof(T.tupleof[i])) && !hasUDA!(T.tupleof[i], MaxLength))
                return fieldName!(T, i) ~ " needs a @MaxLength";
            static if (hasUDA!(T.tupleof[i], Optional) && refName!(T, i) is null)
                return fieldName!(T, i) ~ " is @Optional without a @Ref";
        }
        return null;
    }
}

/// Changes with any change to the record's fields, their types, order or limits. Stored in a cooked table, so
/// that old data is refused instead of misread.
enum ulong layoutHash(T) = stableHash(layoutText!T);

private string fieldName(T, size_t i)()
{
    return T.stringof ~ "." ~ __traits(identifier, T.tupleof[i]);
}

private string refName(T, size_t i)()
{
    static foreach (attribute; __traits(getAttributes, T.tupleof[i]))
        static if (is(attribute == Ref!Record, Record))
            return __traits(identifier, Record);
    return null;
}

private string layoutText(T)()
{
    string result;
    static if (hasUDA!(T, Table))
        result ~= "table " ~ getUDAs!(T, Table)[0].name;
    result ~= "{";
    static foreach (i; 0 .. T.tupleof.length)
    {
        result ~= typeText!(typeof(T.tupleof[i])) ~ " " ~ __traits(identifier, T.tupleof[i]);
        static if (hasUDA!(T.tupleof[i], Key))
            result ~= " key";
        static if (hasUDA!(T.tupleof[i], MaxLength))
            result ~= text(" max ", getUDAs!(T.tupleof[i], MaxLength)[0].value);
        static if (hasUDA!(T.tupleof[i], Optional))
            result ~= " optional";
        static if (refName!(T, i) !is null)
            result ~= " ref " ~ refName!(T, i);
        result ~= ";";
    }
    return result ~ "}";
}

private string typeText(T)()
{
    static if (is(T == enum))
    {
        string result = "enum:" ~ typeText!(OriginalType!T) ~ "(";
        static foreach (name; __traits(allMembers, T))
            result ~= text(name, "=", cast(OriginalType!T) __traits(getMember, T, name), ",");
        return result ~ ")";
    }
    else static if (is(T == Flags!E, E))
        return "flags:" ~ typeText!E;
    else static if (isSomeString!T || is(T == bool) || isIntegral!T || isFloatingPoint!T)
        return T.stringof;
    else static if (isStaticArray!T)
        return text(typeText!(typeof(T.init[0])), "[", T.length, "]");
    else static if (is(T == E[], E))
        return typeText!E ~ "[]";
    else static if (is(T == struct))
        return layoutText!T;
    else
        static assert(false, T.stringof ~ " cannot be stored in a table");
}

version (unittest)
{
    private enum School { fire, frost }
    private enum MoreSchools { fire, frost, arcane }

    @Table("spells") private struct Spell
    {
        @Key uint id;
        @MaxLength(64) string name;
        School school;
        float[3] offset;
        @Optional @Ref!Spell uint trigger;
    }
}

unittest
{
    static assert(isTable!Spell);

    @Table("a") static struct NoKey { uint id; }
    @Table("a") static struct LateKey { uint id; @Key uint other; }
    @Table("a") static struct TwoKeys { @Key uint id; @Key uint other; }
    @Table("a") static struct Unlimited { @Key uint id; string name; }
    @Table("a") static struct LooseOptional { @Key uint id; @Optional uint other; }
    static struct NoTable { @Key uint id; }
    static assert(tableError!NoKey == "NoKey must begin with its @Key");
    static assert(!isTable!LateKey && !isTable!TwoKeys && !isTable!NoTable);
    static assert(tableError!Unlimited == "Unlimited.name needs a @MaxLength");
    static assert(tableError!LooseOptional == "LooseOptional.other is @Optional without a @Ref");
}

unittest // any change to the record changes the hash
{
    @Table("t") static struct Base { @Key uint id; @MaxLength(8) string name; School school; }
    @Table("u") static struct Renamed { @Key uint id; @MaxLength(8) string name; School school; }
    @Table("t") static struct Limit { @Key uint id; @MaxLength(9) string name; School school; }
    @Table("t") static struct Type { @Key ulong id; @MaxLength(8) string name; School school; }
    @Table("t") static struct Order { @Key uint id; School school; @MaxLength(8) string name; }
    @Table("t") static struct Member { @Key uint id; @MaxLength(8) string name; MoreSchools school; }
    @Table("t") static struct Same { @Key uint id; @MaxLength(8) string name; School school; }

    @Table("t") static struct Set { @Key uint id; Flags!School schools; }
    @Table("t") static struct WiderSet { @Key uint id; Flags!MoreSchools schools; }
    static assert(layoutHash!Set != layoutHash!WiderSet);

    static foreach (Other; imported!"std.meta".AliasSeq!(Renamed, Limit, Type, Order, Member))
        static assert(layoutHash!Base != layoutHash!Other, Other.stringof);
    static assert(layoutHash!Base == layoutHash!Same);
}

unittest // nested structs count too, and pointers are refused
{
    static struct Inner { float radius; }
    static struct WiderInner { double radius; }
    @Table("t") static struct A { @Key uint id; Inner inner; }
    @Table("t") static struct B { @Key uint id; WiderInner inner; }
    @Table("t") static struct Pointer { @Key uint id; int* where; }
    static assert(layoutHash!A != layoutHash!B);
    static assert(!__traits(compiles, layoutHash!Pointer));
}
