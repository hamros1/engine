/// What lies on the player's action bars: the rows at the start, and what the player moved since. One bar for each class.
module engine.client.bars;

import engine.client.macros : Macros;
import engine.game.defs : ClassId, SpellId;
import engine.game.rules : Rules;
import engine.uimodel.views : barPlaces, barRow, firstBar;

/// What lies in one place: an ability or a macro.
struct Placed
{
    SpellId spell;
    size_t macro_;                          /// its number, from 1

    bool opCast(T : bool)() const
    {
        return spell || macro_;
    }
}

alias Bar = Placed[barPlaces];

Bar barWith(const SpellId[barPlaces] spells)
{
    Bar bar;
    foreach (i, spell; spells)
        bar[i].spell = spell;
    return bar;
}

/// A passive ability and one that asks for a direction have no place on it.
bool fitsBar(const Rules rules, ClassId class_, ubyte level, SpellId spell)
{
    import engine.game.forms : buttonsOf;
    import std.algorithm : canFind;

    return buttonsOf(rules, class_, level).canFind(spell) && rules.directionalSpell(class_, level) != spell;
}

final class Bars
{
    void delegate(string) store;            /// takes the bars whenever one changes
    private const(string)[] classes;        /// names of the rows, in order
    private const(string)[] spells;
    private const(SpellId)[] ids;           /// of those spells
    private Bar[ClassId] own;
    private size_t[ClassId] told;           /// the places of the rows that an older file had. The rest are as at the start

    /// Without names they last as long as the program.
    this(const string[] classes = null, const string[] spells = null, const SpellId[] ids = null)
    {
        this.classes = classes;
        this.spells = spells;
        this.ids = ids;
        store = (text) {};
    }

    /// What the class may no longer have there is left out.
    Bar of(ClassId class_, ubyte level, const SpellId[barPlaces] start, const Rules rules, const Macros macros) const
    {
        const mine = class_ in own;
        Bar bar = barWith(start);
        if (mine)
        {
            const known = told.get(class_, bar.length);
            bar[0 .. known] = (*mine)[0 .. known];
            if (known < firstBar)               // the second bar begins empty, so a file without it lacks nothing
                addNew(bar, start[0 .. known]);
        }
        foreach (ref place; bar)
            if (place.macro_ ? !macros.at(class_, place.macro_).name.length : place.spell && !fitsBar(rules, class_, level, place.spell))
                place = Placed.init;
        return bar;
    }

    /// The file is older than what these places begin with now. What it does not have goes to its own place, or to the first that is free
    /// in either row of the first bar. The file cannot say what the player took away on purpose, so that comes back too, until the bar is changed and kept again.
    private static void addNew(ref Bar bar, const SpellId[] start)
    {
        import std.algorithm : any, countUntil;

        foreach (i, spell; start)
            if (spell && !bar[].any!(place => place.spell == spell))
            {
                const ptrdiff_t free = bar[i] ? bar[0 .. firstBar].countUntil!(place => !place) : cast(ptrdiff_t) i;
                if (free >= 0)
                    bar[free].spell = spell;
            }
    }

    /// A macro is gone. One for everybody may lie on the bar of every class.
    void forget(ClassId class_, size_t macro_)
    {
        bool changed;
        foreach (whose, ref bar; own)
            if (macro_ <= Macros.shared_ || whose == class_)
                foreach (ref place; bar)
                    if (place.macro_ == macro_)
                    {
                        place = Placed.init;
                        changed = true;
                    }
        if (changed && classes.length)
            store(save);
    }

    void keep(ClassId class_, const Bar bar)
    {
        own[class_] = bar;
        told.remove(class_);
        if (classes.length)
            store(save);
    }

    /// One line for each class that the player changed, with the places in order.
    string save() const
    {
        import std.algorithm : countUntil;
        import std.conv : text;

        string lines;
        foreach (i, name; classes)
            if (const bar = ClassId(cast(uint) i + 1) in own)
            {
                lines ~= name ~ " =";
                foreach (number, place; (*bar)[0 .. told.get(ClassId(cast(uint) i + 1), bar.length)])
                    lines ~= (number ? ", " : " ") ~ (place.macro_ ? text("macro ", place.macro_) : place ? spells[ids.countUntil(place.spell)] : "-");
                lines ~= "\n";
            }
        return lines;
    }

    /// Takes what save gave. A name that no longer exists leaves its place empty.
    void load(string source)
    {
        import std.algorithm : countUntil, findSplit, splitter, startsWith;
        import std.conv : ConvException, to;
        import std.string : lineSplitter, strip;

        own = null;
        told = null;
        foreach (line; source.lineSplitter)
        {
            const parts = line.findSplit("=");
            const class_ = classes.countUntil(parts[0].strip);
            if (class_ < 0)
                continue;
            Bar bar;
            size_t place;
            foreach (name; parts[2].splitter(","))
            {
                if (place == bar.length)
                    break;
                const word = name.strip;
                const spell = spells.countUntil(word);
                if (spell >= 0)
                    bar[place].spell = ids[spell];
                else if (word.startsWith("macro "))
                    try
                        bar[place].macro_ = word["macro ".length .. $].to!size_t;
                    catch (ConvException)
                    {
                    }
                place++;
            }
            own[ClassId(cast(uint) class_ + 1)] = bar;
            told[ClassId(cast(uint) class_ + 1)] = (place + barRow - 1) / barRow * barRow;
        }
    }
}

unittest // Only a changed class is written. What is unknown leaves a gap, and nothing moves up.
{
    import std.array : replicate;

    auto bars = new Bars(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]);
    string kept;
    bars.store = (text) { kept = text; };
    Bar bar;
    bar[1].spell = SpellId(59);
    bar[11].spell = SpellId(53);
    bars.keep(ClassId(2), bar);
    assert(kept == "caster = -, beam, -, -, -, -, -, -, -, -, -, slash" ~ ", -".replicate(36) ~ "\n");
    auto other = new Bars(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]);
    other.load("nobody = slash\n" ~ kept);
    assert(other.save == kept);
    other.load("melee = gone, beam");
    assert(other.save == "melee = -, beam" ~ ", -".replicate(10) ~ "\n");
    // A macro that is gone leaves its place, on every bar when it was for everybody.
    other.load("melee = macro 3, macro 37, macro x\ncaster = macro 3, macro 37");
    other.forget(ClassId(2), 37);
    other.forget(ClassId(2), 3);
    assert(other.save == "melee = -, macro 37" ~ ", -".replicate(10) ~ "\ncaster = -" ~ ", -".replicate(11) ~ "\n");
}
