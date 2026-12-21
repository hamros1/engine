/// What lies on the player's action bar: the rows at the start, and what the player moved since. One bar for each class.
module engine.client.bars;

import engine.game.defs : ClassId, SpellId;
import engine.game.rules : Rules;

alias Bar = SpellId[12];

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
    Bar of(ClassId class_, ubyte level, const Bar start, const Rules rules) const
    {
        const mine = class_ in own;
        Bar bar = mine ? *mine : start;
        foreach (ref spell; bar)
            if (spell && !fitsBar(rules, class_, level, spell))
                spell = SpellId.init;
        return bar;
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

        string lines;
        foreach (i, name; classes)
            if (const bar = ClassId(cast(uint) i + 1) in own)
            {
                lines ~= name ~ " =";
                foreach (place, spell; *bar)
                    lines ~= (place ? ", " : " ") ~ (spell ? spells[ids.countUntil(spell)] : "-");
                lines ~= "\n";
            }
        return lines;
    }

    /// Takes what save gave. A name that no longer exists leaves its place empty.
    void load(string source)
    {
        import std.algorithm : countUntil, findSplit, splitter;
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
                const spell = spells.countUntil(name.strip);
                if (spell >= 0 && place < bar.length)
                    bar[place] = ids[spell];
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
    bar[1] = SpellId(59);
    bar[11] = SpellId(53);
    bars.keep(ClassId(2), bar);
    assert(kept == "caster = -, beam, -, -, -, -, -, -, -, -, -, slash\n");
    auto other = new Bars(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]);
    other.load("nobody = slash\n" ~ kept);
    assert(other.save == kept);
    other.load("melee = gone, beam");
    assert(other.save == "melee = -, beam, -, -, -, -, -, -, -, -, -, -\n");
}
