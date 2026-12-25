/// Who may come in: which classes people play, and what a character may be called.
module engine.server.entrants;

import engine.core.table : Key, MaxLength, Table;
import engine.game.defs : ClassId;
import engine.protocol : CharacterResult, faultOf, NameFault, tidyName;

@Table("reserved_names") struct ReservedNamesDef
{
    @Key uint id;
    @MaxLength(255) string[] names;     /// as they are written: the first letter large
}

struct EntrantTables
{
    ReservedNamesDef[] reservedNames;
}

struct Entrants
{
    private const ClassId[] classes;    /// not those of creatures
    private const string[] reserved;

    this(const ClassId[] classes, const ReservedNamesDef[] rows)
    {
        import std.algorithm : joiner, map;
        import std.array : array;

        this.classes = classes.dup;
        reserved = rows.map!(row => row.names).joiner.array.dup;
    }

    bool mayPlay(ClassId class_) const
    {
        import std.algorithm : canFind;

        return classes.canFind(class_);
    }

    /// Whether one of these words is one that nobody may be called.
    bool hasReserved(string words) const
    {
        import std.algorithm : any, canFind, splitter;

        return words.splitter(' ').any!(word => reserved.canFind(tidyName(word)));
    }

    /// Of a tidy name. Created: nothing speaks against it but somebody who has it already.
    CharacterResult faultOf(string name, ClassId class_) const
    {
        import std.algorithm : canFind;

        if (.faultOf(name) != NameFault.none)
            return CharacterResult.badName;
        if (reserved.canFind(name))
            return CharacterResult.reservedName;
        return mayPlay(class_) ? CharacterResult.created : CharacterResult.badClass;
    }
}
