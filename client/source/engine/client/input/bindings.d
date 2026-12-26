/// Which key does what: the defaults come from rows, and the player changes them. A key belongs to a place on the bar and not to the ability in it.
module engine.client.input.bindings;

import engine.core.ids : Id;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.table : MaxLength, Numbered, Ref, Table;
import row = engine.core.table;
import engine.uimodel.views : barPlaces;
import std.conv : text, to;

alias CommandId = Id!"command";

/// What a command does. Those up to jump last as long as the key is held.
enum Doing : ubyte
{
    forward, back, left, right, turnLeft, turnRight, jump,
    slot, directional, next, previous, attack, focus, enemyPlates, friendlyPlates, sound, spellbook, talents, member, chat, people, bags, character,
}

/// In the order of the screen that shows them.
@Table("commands") struct CommandDef
{
    @(row.Key) @Numbered CommandId id;
    Doing does;
    ubyte slot;                     /// from 1, for Doing.slot. 13 is the first of the second row. Member: 1 is the player, and then their side. Card: from the left
    @MaxLength(40) string title;
}

/// The keys at the start, at most two for a command.
@Table("bindings") struct BindingDef
{
    @(row.Key) @Numbered uint id;
    @Ref!CommandDef CommandId command;
    Key key;
    MouseButton button;             /// instead of a key
    bool alt, control, shift;
}

enum Modifier : ubyte { alt = 1, control = 2, shift = 4 }

/// A key or mouse button, with what is held beside it.
struct Chord
{
    Key key;
    MouseButton button;
    ubyte modifiers;

    bool opCast(T : bool)() const
    {
        return key || button;
    }
}

/// Escape always cancels and opens the menu, and the first two mouse buttons select and look around.
bool mayBind(Chord chord)
{
    if (chord.button)
        return chord.button != MouseButton.left && chord.button != MouseButton.right;
    return chord.key && chord.key != Key.escape && !modifierOf(chord.key);
}

/// 0 for a key that is none.
ubyte modifierOf(Key key)
{
    switch (key)
    {
    case Key.leftAlt, Key.rightAlt: return Modifier.alt;
    case Key.leftControl, Key.rightControl: return Modifier.control;
    case Key.leftShift, Key.rightShift: return Modifier.shift;
    default: return 0;
    }
}

/// The interface shows and changes the same object that the game asks.
final class Bindings
{
    enum places = 2;                /// keys for each command
    enum size_t nobody = size_t.max;

    const(CommandDef)[] commands;
    uint changes;                   /// goes up with each
    private const(string)[] names;  /// of the commands' rows
    private Chord[places][] chords, initial;

    this(const CommandDef[] commands, const string[] names, const BindingDef[] defaults)
    {
        this.commands = commands;
        this.names = names;
        foreach (ref command; commands)
            if ((command.does == Doing.slot || command.does == Doing.member) != (command.slot >= 1 && command.slot <= barPlaces))
                throw new Exception("commands: " ~ command.title ~ " needs a slot, or none");
        chords.length = commands.length;
        foreach (ref row; defaults)
        {
            const chord = chordOf(row);
            if (!mayBind(chord) || row.key && row.button)
                throw new Exception("bindings: " ~ row.command.index.nameIn(names) ~ " has a key that cannot be used");
            if (owner(chord) != nobody || !add(row.command.index, chord))
                throw new Exception("bindings: " ~ row.command.index.nameIn(names) ~ " has too many keys, or one that is taken");
        }
        initial = chords.dup;
    }

    void reset()
    {
        chords[] = initial[];
        changes++;
    }

    Chord at(size_t command, size_t place) const
    {
        return chords[command][place];
    }

    /// The command of what is pressed. As in WoW the whole combination comes first, then it is tried with fewer of the held keys beside it.
    /// Used says which of them belong to it. The others can still mean something.
    size_t find(Chord pressed, out ubyte used) const
    {
        foreach (ubyte some; [7, 6, 5, 3, 4, 2, 1, 0])      // CGUIBindings::GetReducedKeyBinding
        {
            if (some & ~pressed.modifiers)
                continue;
            const command = owner(Chord(pressed.key, pressed.button, some));
            if (command != nobody)
            {
                used = some;
                return command;
            }
        }
        return nobody;
    }

    /// Gives the command this key. Whoever had it loses it, and is returned.
    size_t bind(size_t command, size_t place, Chord chord)
    in (mayBind(chord))
    {
        auto loser = owner(chord);
        if (loser != nobody)
            foreach_reverse (i, one; chords[loser])
                if (one == chord && !(loser == command && i == place))
                    clear(loser, i);
        chords[command][place && !chords[command][0] ? 0 : place] = chord;
        changes++;
        return loser == command ? nobody : loser;
    }

    void unbind(size_t command, size_t place)
    {
        clear(command, place);
        changes++;
    }

    /// One line for each command whose keys are not those at the start, to be kept in a file.
    string save() const
    {
        string lines;
        foreach (i, ref both; chords)
        {
            if (both == initial[i])
                continue;
            lines ~= names[i] ~ " =";
            foreach (place, chord; both)
                if (chord)
                    lines ~= (place ? ", " : " ") ~ wordOf(chord);
            lines ~= "\n";
        }
        return lines;
    }

    /// Takes what save gave, and gives back what in it cannot be used. A command that is not in it has the keys of the start, unless they are taken.
    string[] load(string source)
    {
        import std.algorithm : canFind, countUntil, findSplit, splitter;
        import std.string : lineSplitter, strip;

        string[] wrong;
        chords[] = (Chord[places]).init;
        bool[] told = new bool[commands.length];
        foreach (line; source.lineSplitter)
        {
            const parts = line.findSplit("=");
            const command = names.countUntil(parts[0].strip);
            if (command < 0)
                continue;                   // an older or newer version had it
            told[command] = true;
            foreach (word; parts[2].splitter(","))
                if (word.strip.length)
                {
                    try
                    {
                        const chord = chordOf(word.strip);
                        if (owner(chord) != nobody || !add(command, chord))
                            wrong ~= text(names[command], ": too many keys, or one that is taken: ", word.strip);
                    }
                    catch (Exception problem)
                        wrong ~= text(names[command], ": ", problem.msg);
                }
        }
        foreach (command, ref both; initial)
            if (!told[command])
                foreach (chord; both)
                    if (chord && owner(chord) == nobody)
                        add(command, chord);
        changes++;
        return wrong;
    }

    /// What the player reads. Small is for the corner of a button.
    string label(Chord chord, bool small = false) const
    {
        if (!chord)
            return "";
        string line;
        if (chord.modifiers & Modifier.alt)
            line ~= small ? "a-" : "Alt-";
        if (chord.modifiers & Modifier.control)
            line ~= small ? "c-" : "Ctrl-";
        if (chord.modifiers & Modifier.shift)
            line ~= small ? "s-" : "Shift-";
        if (chord.button)
            return line ~ (small ? "M" : "Mouse ") ~ text(cast(int) chord.button);
        return line.length ? line ~ nameOf(chord.key) : nameOf(chord.key);
    }

    /// The first key of a place on the bar, counted from 0.
    string slotLabel(size_t slot) const
    {
        return labelOf(Doing.slot, slot);
    }

    /// The same for anything of which there are several, or without a number for what there is once.
    string labelOf(Doing what, size_t slot = size_t.max) const
    {
        foreach (i, ref command; commands)
            if (command.does == what && command.slot == slot + 1)
                return label(chords[i][0], true);
        return "";
    }

    private size_t owner(Chord chord) const
    {
        foreach (i, ref both; chords)
            foreach (one; both)
                if (one && one == chord)
                    return i;
        return nobody;
    }

    private bool add(size_t command, Chord chord)
    {
        foreach (ref one; chords[command])
            if (!one)
            {
                one = chord;
                return true;
            }
        return false;
    }

    /// The second key moves up.
    private void clear(size_t command, size_t place)
    {
        foreach (i; place + 1 .. places)
            chords[command][i - 1] = chords[command][i];
        chords[command][$ - 1] = Chord.init;
    }
}

private size_t index(CommandId id)
{
    return id.value - 1;
}

private string nameIn(size_t index, const string[] names)
{
    return names[index];
}

private Chord chordOf(const ref BindingDef row)
{
    return Chord(row.key, row.button, cast(ubyte)((row.alt ? Modifier.alt : 0) | (row.control ? Modifier.control : 0)
        | (row.shift ? Modifier.shift : 0)));
}

private string wordOf(Chord chord)
{
    string word;
    static foreach (name; __traits(allMembers, Modifier))
        if (chord.modifiers & __traits(getMember, Modifier, name))
            word ~= name ~ "+";
    return word ~ (chord.button ? "mouse " ~ text(chord.button) : text(chord.key)[0] == 'c' && text(chord.key).length > 5 ? "key " ~ text(cast(int) chord.key) : text(chord.key));
}

private Chord chordOf(string word)
{
    import std.algorithm : findSplit, startsWith;

    Chord chord;
    for (auto parts = word.findSplit("+"); parts[1].length; parts = word.findSplit("+"))
    {
        chord.modifiers |= parts[0].to!Modifier;
        word = parts[2];
    }
    if (word.startsWith("mouse "))
        chord.button = word["mouse ".length .. $].to!MouseButton;
    else if (word.startsWith("key "))       // one that has no name here
        chord.key = cast(Key) word["key ".length .. $].to!ushort;
    else
        chord.key = word.to!Key;
    if (!mayBind(chord))
        throw new Exception(word ~ " cannot be used");
    return chord;
}

/// As on an American keyboard.
private string nameOf(Key key)
{
    import std.algorithm : startsWith;
    import std.uni : asUpperCase, isUpper;

    switch (key)
    {
    case Key.minus: return "-";
    case Key.equals: return "=";
    case Key.leftBracket: return "[";
    case Key.rightBracket: return "]";
    case Key.semicolon: return ";";
    case Key.apostrophe: return "'";
    case Key.grave: return "`";
    case Key.backslash: return "\\";
    case Key.comma: return ",";
    case Key.period: return ".";
    case Key.slash: return "/";
    case Key.delete_: return "Delete";
    default: break;
    }
    const name = text(key);
    if (name.startsWith("digit"))
        return name["digit".length .. $];
    if (name.startsWith("cast("))
        return "Key " ~ text(cast(int) key);        // one without a name here
    string line = name[0 .. 1].asUpperCase.text;    // pageUp: Page Up
    foreach (letter; name[1 .. $])
        line ~= letter.isUpper ? text(" ", letter) : text(letter);
    return line;
}

version (unittest)
{
    private Bindings sample()
    {
        const commands = [CommandDef(CommandId(1), Doing.slot, 1, "One"), CommandDef(CommandId(2), Doing.directional, 0, "Dash"),
            CommandDef(CommandId(3), Doing.focus, 0, "Focus")];
        return new Bindings(commands, ["one", "dash", "focus"], [BindingDef(1, CommandId(1), Key.digit1), BindingDef(2, CommandId(2), Key.f),
            BindingDef(3, CommandId(3), Key.f, MouseButton.none, false, false, true), BindingDef(4, CommandId(1), Key.none, MouseButton.back)]);
    }
}

unittest // The whole combination comes before a part of it. What is not part of it stays free for something else.
{
    auto keys = sample;
    ubyte used;
    assert(keys.find(Chord(Key.f), used) == 1 && used == 0);
    assert(keys.find(Chord(Key.f, MouseButton.none, Modifier.shift), used) == 2 && used == Modifier.shift);
    assert(keys.find(Chord(Key.f, MouseButton.none, Modifier.shift | Modifier.control), used) == 2 && used == Modifier.shift);
    assert(keys.find(Chord(Key.digit1, MouseButton.none, Modifier.control), used) == 0 && used == 0);
    assert(keys.find(Chord(Key.none, MouseButton.back), used) == 0);
    assert(keys.find(Chord(Key.g), used) == Bindings.nobody);
}

unittest // A key has one owner. The one that loses it is named, and its other key moves up.
{
    auto keys = sample;
    assert(keys.bind(1, 1, Chord(Key.digit1)) == 0);
    assert(keys.at(1, 0).key == Key.f && keys.at(1, 1).key == Key.digit1);
    assert(keys.at(0, 0).button == MouseButton.back && !keys.at(0, 1));
    // The same key again for the same command, at the other place: nobody loses and it is there once.
    assert(keys.bind(1, 0, Chord(Key.digit1)) == Bindings.nobody);
    assert(keys.at(1, 0).key == Key.digit1 && !keys.at(1, 1));
    keys.unbind(1, 0);
    assert(!keys.at(1, 0));
    // A second key without a first becomes the first.
    keys.bind(1, 1, Chord(Key.g));
    assert(keys.at(1, 0).key == Key.g);
    keys.reset();
    assert(keys.at(0, 0).key == Key.digit1 && keys.at(1, 0).key == Key.f && !keys.at(1, 1));
}

unittest // What is saved comes back, also an empty place. A command that is not in it keeps its key unless that is taken.
{
    auto keys = sample;
    keys.bind(0, 1, Chord(Key.minus, MouseButton.none, Modifier.alt | Modifier.shift));
    keys.unbind(1, 0);
    const saved = keys.save;
    assert(saved == "one = digit1, alt+shift+minus\ndash =\n");
    auto other = sample;
    other.load(saved);
    assert(other.save == saved);
    other.load("focus = f\nsomething = g\n");
    assert(other.save == "dash =\nfocus = f\n");
    foreach (wrong; ["one = nothing", "one = escape", "one = leftShift", "one = mouse left", "one = g\ndash = g", "one = a, b, c"])
        assert(other.load(wrong).length == 1, wrong);
    // One mistake costs only itself.
    assert(other.load("one = nothing, a\ndash = b\n").length == 1 && other.at(0, 0) == Chord(Key.a) && other.at(1, 0) == Chord(Key.b));
    // A key without a name here, as the one beside the left Shift in Europe.
    other.bind(0, 0, Chord(cast(Key) 86));
    const odd = other.save;
    assert(!other.load(odd).length && other.at(0, 0) == Chord(cast(Key) 86) && other.save == odd);
}

unittest
{
    auto keys = sample;
    assert(keys.label(Chord(Key.pageUp, MouseButton.none, 7)) == "Alt-Ctrl-Shift-Page Up" && keys.label(Chord(Key.digit0)) == "0");
    assert(keys.label(Chord(Key.none, MouseButton.back, Modifier.shift), true) == "s-M4" && keys.label(Chord.init) == "");
    assert(keys.slotLabel(0) == "1" && keys.slotLabel(5) == "");
}
