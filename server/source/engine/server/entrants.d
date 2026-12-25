/// Who may come in: which classes people play, and what a character may be called.
module engine.server.entrants;

import engine.core.table : Key, MaxLength, Table;
import engine.game.defs : ClassId;
import engine.game.itemdefs : ItemDef, ItemLookDef, QualityDef;
import engine.game.looks : LookDef;
import engine.protocol : CharacterResult, faultOf, NameFault, tidyName;

@Table("reserved_names") struct ReservedNamesDef
{
    @Key uint id;
    @MaxLength(255) string[] names;     /// as they are written: the first letter large
}

struct EntrantTables
{
    ReservedNamesDef[] reservedNames;
    ItemLookDef[] itemLooks;
    // only because the others name their rows
    ItemDef[] items;
    QualityDef[] qualities;
    LookDef[] looks;
}

struct Entrants
{
    private const ClassId[] classes;    /// not those of creatures
    private const string[] reserved, pretenders;    /// pretenders: the same as they sound, see folded
    private const string[] things;                  /// titles of what the game itself gives, likewise

    this(const ClassId[] classes, const ReservedNamesDef[] rows, const ItemLookDef[] things = null)
    {
        import std.algorithm : joiner, map;
        import std.array : array;

        this.classes = classes.dup;
        reserved = rows.map!(row => row.names).joiner.array.dup;
        pretenders = reserved.map!folded.array;
        this.things = things.map!((ref const row) => folded(row.title)).array;
    }

    bool mayPlay(ClassId class_) const
    {
        import std.algorithm : canFind;

        return classes.canFind(class_);
    }

    /// Whether the name of a thing pretends to be staff, somebody who lives here, or a thing of the game's own: also with a space in it, with other letters
    /// that look the same, or for several of them. Every other word is allowed, rude ones too (the user, 25 December 2026).
    bool pretends(string name) const
    {
        import std.algorithm : canFind, splitter;
        import std.array : array;

        static bool isOne(const string[] of, string what) { return of.canFind(what) || what.length > 1 && what[$ - 1] == 's' && of.canFind(what[0 .. $ - 1]); }
        const words = name.splitter(' ').array;
        foreach (first; 0 .. words.length)
        {
            string run;
            foreach (word; words[first .. $])
            {
                run ~= word;
                if (isOne(pretenders, folded(run)))
                    return true;
            }
        }
        return isOne(things, folded(name));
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

/// As one reads it in passing: small letters without spaces and accents, and one letter for those that look alike.
private string folded(string name) @safe
{
    import std.array : replace;
    import std.uni : toLower;

    static immutable string[2][] alike = [["à", "a"], ["á", "a"], ["â", "a"], ["ã", "a"], ["ä", "a"], ["å", "a"], ["æ", "ae"], ["ç", "c"], ["è", "e"], ["é", "e"], ["ê", "e"], ["ë", "e"],
        ["ì", "i"], ["í", "i"], ["î", "i"], ["ï", "i"], ["ð", "d"], ["ñ", "n"], ["ò", "o"], ["ó", "o"], ["ô", "o"], ["õ", "o"], ["ö", "o"], ["ø", "o"], ["ù", "u"], ["ú", "u"], ["û", "u"],
        ["ü", "u"], ["ý", "y"], ["ÿ", "y"], ["ß", "ss"], [" ", ""], ["l", "i"], ["rn", "m"], ["vv", "w"]];
    string all = name.toLower;
    foreach (ref pair; alike)
        all = all.replace(pair[0], pair[1]);
    return all;
}

unittest // The four that a review got through, and others in the same way. A word that only holds one of them is another word
{
    const all = Entrants(null, [ReservedNamesDef(1, ["Admin", "Gamemaster", "Computer", "Sayo"])], [ItemLookDef(1, ItemDef.init.id, "Shrine Collar"), ItemLookDef(2, ItemDef.init.id, "Mantle")]);
    foreach (bad; ["Game Master", "Ad min", "Admins", "Shrine Collar", "The Admin", "Àdmin", "Adrnin", "shrine collars", "Shrine Coiiar", "Mantle", "Coat of Sayo", "Gamem Aster"])
        assert(all.pretends(bad), bad);
    foreach (good; ["Badminton", "Sayonara", "Mantle of Rain", "Rain", "Collar", "Night Shrine Collar", "Damn Rag"])
        assert(!all.pretends(good), good);
}
