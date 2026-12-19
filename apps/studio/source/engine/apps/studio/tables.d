/// The tables of the game and of its looks, read from a copy of the repository.
module engine.apps.studio.tables;

import engine.client.models : ClassLookDef, FailureTextDef, OutcomeTextDef, PowerLookDef, SpellLookDef;
import engine.client.sounds : ArmourSoundDef, EventSoundDef, FizzleSoundDef, SoundDef, SoundFileDef, SoundGroupDef, SpellSoundDef, WeaponSoundDef;
import engine.client.view.marks : MarkDef;
import engine.client.view.motions : MotionDef;
import engine.client.view.stage : SpellMotionDef, WeaponMotionDef;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.core.tabletext : loadTables, rowNames;
import engine.formats.armour : Slot;
import engine.game.defs;
import engine.game.mapdata : MapTables;
import engine.platform.files : readTextFile;
import engine.ui.defs : ColourDef, TextStyleDef, WidgetDef;
import std.path : buildPath;
import std.traits : getUDAs;

/// One thing that an outfit consists of, by its number in WoW.
@Table("outfits") struct OutfitDef
{
    @Key @Numbered uint id;
    @MaxLength(16) string outfit;
    @Ref!ClassDef ClassId class_;
    Slot slot;
    uint item;
}

@Table("bars") struct BarDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    ubyte place;                    /// from 1 to 12
    @Ref!SpellDef SpellId spell;
}

struct LookTables
{
    MotionDef[] motions;
    OutfitDef[] outfits;
    BarDef[] bars;
    WeaponMotionDef[] weaponMotions;
    SpellMotionDef[] spellMotions;
    ColourDef[] colours;
    TextStyleDef[] textStyles;
    WidgetDef[] widgets;
    SpellLookDef[] spellLooks;
    ClassLookDef[] classLooks;
    PowerLookDef[] powerLooks;
    FailureTextDef[] failureTexts;
    OutcomeTextDef[] outcomeTexts;
    MarkDef[] marks;
    SoundDef[] sounds;
    SoundFileDef[] soundFiles;
    SoundGroupDef[] soundGroups;
    SpellSoundDef[] spellSounds;
    WeaponSoundDef[] weaponSounds;
    ArmourSoundDef[] armourSounds;
    FizzleSoundDef[] fizzleSounds;
    EventSoundDef[] eventSounds;
    // only because the others name their rows
    ClassDef[] classes;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

SpellId[12] barOf(const LookTables looks, ClassId class_)
{
    SpellId[12] bar;
    foreach (ref row; looks.bars)
        if (row.class_ == class_)
            bar[row.place - 1] = row.spell;
    return bar;
}

Tables rulesIn(string root, bool trial = false)
{
    auto folders = ["data/baseline", "data/tuning"];
    if (trial)
        folders ~= "data/trial/rules";
    return load!Tables(root, folders);
}

LookTables looksIn(string root, bool trial = false)
{
    if (trial)
        return load!LookTables(root, ["data/baseline", "data/trial/rules", "data/trial/look"]);
    return load!LookTables(root);
}

/// Tickets and local content must agree before the server sees the ticket.
/// The two development sets can assign the same numeric id to different classes.
bool knownClass(string root, bool trial, string ticket)
{
    import std.algorithm : canFind, findSplit;

    const path = buildPath(root, trial ? "data/trial/rules" : "data/baseline", "classes.txt");
    return rowNames("classes", readTextFile(path)).canFind(ticket.findSplit("/")[2]);
}

/// The rows' names in spells.txt, to show them to the developer.
string[SpellId] spellNamesIn(string root, bool trial = false)
{
    import std.algorithm : startsWith;
    import std.conv : to;
    import std.string : indexOf, lineSplitter, strip;

    string[SpellId] names;
    string row;
    foreach (line; readTextFile(buildPath(root, trial ? "data/trial/rules" : "data/baseline", "spells.txt")).lineSplitter)
    {
        if (line.startsWith("["))
            row = line[1 .. line.indexOf(']')];
        else if (line.startsWith("id = "))
            names[SpellId(line[5 .. $].strip.to!uint)] = row;
    }
    return names;
}

/// The numbers of the rows in the selected UI, by their names.
Id[string] numbersIn(Id)(string root, string table, bool trial = false)
{
    Id[string] numbers;
    foreach (i, name; rowNames(table, readTextFile(buildPath(root, trial ? "data/trial/look" : "data/ui", table ~ ".txt"))))
        numbers[name] = Id(cast(uint) i + 1);
    return numbers;
}

MapTables arenaIn(string root, bool trial = false)
{
    return load!MapTables(root, [trial ? "data/trial/map" : "data/maps/small_arena"]);
}

package T load(T)(string root, string[] folders = ["data/baseline", "data/tuning", "data/look", "data/ui"])
{
    import std.file : exists;

    string[string] files;
    static foreach (i; 0 .. T.tupleof.length)
    {{
        enum name = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
        foreach_reverse (folder; folders)
        {
            const path = buildPath(root, folder, name ~ ".txt");
            if (exists(path))
            {
                files[name] = readTextFile(path);
                break;
            }
        }
    }}
    return loadTables!T(files);
}

unittest // every row of data/look fits the game: each ability on a bar is known to its class and moves it, unless it is meant to be quiet
{
    import engine.game.rules : Rules;
    import std.algorithm : canFind;
    import std.array : array;

    const looks = looksIn("../..");
    const rules = new Rules(rulesIn("../.."));
    const names = spellNamesIn("../..");
    string[] quiet;
    foreach (ref bar; looks.bars)
    {
        assert(bar.place >= 1 && bar.place <= 12);
        assert(rules.tables.classSpells.canFind!(row => row.class_ == bar.class_ && row.spell == bar.spell));
        if (!looks.spellMotions.canFind!(row => row.spell == bar.spell))
            quiet ~= names[bar.spell];
    }
    assert(looks.bars.length == 20 && quiet.length == 3);       // eleven and nine; the quiet ones only start an effect
    size_t active;
    foreach (ref row; rules.tables.classSpells)
        active += !rules.isPassive(row.spell);
    assert(active == looks.bars.length);
}
