/// What lies on the player's action bar: the rows at the start, and what the player moved since. One bar for each class.
module engine.client.bars;

import engine.client.macros : Macros;
import engine.game.defs : ClassId, SpellId;
import engine.game.rules : Rules;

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

alias Bar = Placed[12];

Bar barWith(const SpellId[12] spells)
{
    Bar bar;
    foreach (i, spell; spells)
        bar[i].spell = spell;
    return bar;
}

/// A passive ability and one that asks for a direction have no place on it.
bool fitsBar(const Rules rules, ClassId class_, ubyte level, SpellId spell)
{
    import std.algorithm : canFind;

    return rules.tables.classSpells.canFind!(row => row.class_ == class_ && row.spell == spell && row.level <= level)
        && !rules.isPassive(spell) && rules.directionalSpell(class_, level) != spell;
}

final class Bars
{
    void delegate(string) store;            /// takes the bars whenever one changes
    private const(string)[] classes;        /// names of the rows, in order
    private const(string)[] spells;
    private const(SpellId)[] ids;           /// of those spells
    private Bar[ClassId] own;

    /// Without names they last as long as the program.
    this(const string[] classes = null, const string[] spells = null, const SpellId[] ids = null)
    {
        this.classes = classes;
        this.spells = spells;
        this.ids = ids;
        store = (text) {};
    }

    /// What the class may no longer have there is left out.
    Bar of(ClassId class_, ubyte level, const SpellId[12] start, const Rules rules, const Macros macros) const
    {
        const mine = class_ in own;
        Bar bar = mine ? *mine : barWith(start);
        foreach (ref place; bar)
            if (place.macro_ ? !macros.at(class_, place.macro_).name.length : place.spell && !fitsBar(rules, class_, level, place.spell))
                place = Placed.init;
        return bar;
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
                foreach (number, place; *bar)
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
        }
    }
}

unittest // Only a changed class is written. What is unknown leaves a gap, and nothing moves up.
{
    auto bars = new Bars(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]);
    string kept;
    bars.store = (text) { kept = text; };
    Bar bar;
    bar[1].spell = SpellId(59);
    bar[11].spell = SpellId(53);
    bars.keep(ClassId(2), bar);
    assert(kept == "caster = -, beam, -, -, -, -, -, -, -, -, -, slash\n");
    auto other = new Bars(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]);
    other.load("nobody = slash\n" ~ kept);
    assert(other.save == kept);
    other.load("melee = gone, beam");
    assert(other.save == "melee = -, beam, -, -, -, -, -, -, -, -, -, -\n");
    // A macro that is gone leaves its place, on every bar when it was for everybody.
    other.load("melee = macro 3, macro 37, macro x\ncaster = macro 3, macro 37");
    other.forget(ClassId(2), 37);
    other.forget(ClassId(2), 3);
    assert(other.save == "melee = -, macro 37, -, -, -, -, -, -, -, -, -, -\ncaster = -, -, -, -, -, -, -, -, -, -, -, -\n");
}
