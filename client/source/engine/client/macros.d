/// Macros: what a line means, and the player's own. The rules for conditions are WoW's (EvaluateMacroOptions, MacroConditions::Evaluate). A macro does
/// at once what the player could do with several keys, and never waits.
module engine.client.macros;

import engine.game.defs : ClassId, SpellId;
import std.algorithm : canFind, countUntil, endsWith, findSplit, splitter, startsWith;
import std.array : appender, join;
import std.string : lineSplitter, strip, toLower;

enum Does : ubyte { cast_, stopcasting, target, focus, startattack }

/// Somebody that a macro can name.
enum Who : ubyte { target, focus, player }

/// Why a text is refused. The window has a line for each.
enum Trouble : ubyte { none, name, command, condition, bracket, unit, ability, ownKey, missing, extra }

struct Problem
{
    Trouble what;
    size_t line;            /// from 1
    string word;
}

struct Seen
{
    bool exists, help, harm, dead;
}

/// What the conditions ask about.
struct Moment
{
    bool shift, ctrl, alt;
    Seen[Who.max + 1] seen;
}

private enum Asks : ubyte { shift, ctrl, alt, exists, help, harm, dead }

private struct Condition
{
    Asks[] asks;            /// one of them is enough
    bool not;
}

/// What stands between one pair of brackets.
private struct Group
{
    Condition[] all;
    Who who;
    bool named;             /// it says whom
}

private struct Option
{
    Group[] groups;         /// one of them is enough, and none always holds
    string what;            /// the title of an ability
    Who who;                /// named after the conditions
    bool named;
}

struct Line
{
    Does does;
    private Option[] options;

    /// The first option that holds. False when none does, and then the line does nothing.
    bool choose(const ref Moment moment, out Who who, out string what) const
    {
        foreach (ref option; options)
        {
            who = option.who;
            what = option.what;
            if (!option.groups.length)
                return true;
            foreach (ref group; option.groups)
                if (holds(group, moment))
                {
                    if (group.named)
                        who = group.who;
                    return true;
                }
        }
        return false;
    }

    private static bool holds(const ref Group group, const ref Moment moment)
    {
        const seen = &moment.seen[group.who];
        foreach (ref condition; group.all)
        {
            bool any;
            foreach (ask; condition.asks)
                final switch (ask)
                {
                case Asks.shift: any |= moment.shift; break;
                case Asks.ctrl: any |= moment.ctrl; break;
                case Asks.alt: any |= moment.alt; break;
                case Asks.exists: any |= seen.exists; break;
                case Asks.help: any |= seen.help; break;
                case Asks.harm: any |= seen.harm; break;
                case Asks.dead: any |= seen.dead; break;
                }
            if (any == condition.not)
                return false;
        }
        return true;
    }
}

/// Reads the lines. Check says what is wrong with the title of an ability.
Line[] read(string text, scope Trouble delegate(string title) check, out Problem problem)
{
    Line[] lines;
    size_t number;
    foreach (raw; text.splitter('\n'))
    {
        number++;
        const source = raw.strip;
        if (!source.length || source[0] == '-' || source[0] == '#')      // as in WoW
            continue;
        const parts = source.findSplit(" ");
        Line line;
        switch (parts[0].toLower)
        {
        case "/cast": line.does = Does.cast_; break;
        case "/stopcasting": line.does = Does.stopcasting; break;
        case "/target": line.does = Does.target; break;
        case "/focus": line.does = Does.focus; break;
        case "/startattack": line.does = Does.startattack; break;
        default:
            problem = Problem(Trouble.command, number, parts[0]);
            return null;
        }
        foreach (piece; (parts[2].length ? parts[2] : " ").splitter(';'))
        {
            Option option;
            problem = readOption(piece.strip, line.does, option, check);
            if (problem.what)
            {
                problem.line = number;
                return null;
            }
            line.options ~= option;
        }
        lines ~= line;
    }
    return lines;
}

private Problem readOption(string source, Does does, ref Option option, scope Trouble delegate(string) check)
{
    while (source.startsWith("["))
    {
        const parts = source[1 .. $].findSplit("]");
        if (!parts[1].length)
            return Problem(Trouble.bracket, 0, source);
        Group group;
        if (const problem = readGroup(parts[0], group))
            return *problem;
        option.groups ~= group;
        source = parts[2].strip;
    }
    if (source.canFind('[') || source.canFind(']'))
        return Problem(Trouble.bracket, 0, source);
    if (does == Does.cast_)
    {
        if (!source.length)
            return Problem(Trouble.missing);
        option.what = source;
        return Problem(check(source), 0, source);
    }
    if (!source.length)
        return Problem.init;
    if (does == Does.stopcasting)
        return Problem(Trouble.extra, 0, source);
    option.named = true;
    return readWho(source, option.who) ? Problem.init : Problem(Trouble.unit, 0, source);
}

private Problem* readGroup(string source, ref Group group)
{
    foreach (part; source.splitter(','))
    {
        auto word = part.strip.toLower;
        if (!word.length)
            continue;
        if (word[0] == '@')
        {
            if (!readWho(word[1 .. $].strip, group.who))
                return new Problem(Trouble.unit, 0, word);
            group.named = true;
            continue;
        }
        Condition condition;
        const whole = word;
        if (word.length > 2 && word.startsWith("no"))
        {
            condition.not = true;
            word = word[2 .. $];
        }
        const parts = word.findSplit(":");
        subject: switch (parts[0].strip)
        {
        case "mod", "modifier":
            foreach (key; (parts[1].length ? parts[2] : "shift/ctrl/alt").splitter('/'))
                switch (key.strip)
                {
                case "shift": condition.asks ~= Asks.shift; break;
                case "ctrl": condition.asks ~= Asks.ctrl; break;
                case "alt": condition.asks ~= Asks.alt; break;
                default: return new Problem(Trouble.condition, 0, whole);
                }
            break;
        static foreach (name; ["exists", "help", "harm", "dead"])
        {
        case name:
            if (parts[1].length)
                return new Problem(Trouble.condition, 0, whole);
            condition.asks ~= __traits(getMember, Asks, name);
            break subject;
        }
        default:
            return new Problem(Trouble.condition, 0, whole);
        }
        group.all ~= condition;
    }
    return null;
}

private bool readWho(string word, out Who who)
{
    switch (word.toLower)
    {
    case "target": who = Who.target; return true;
    case "focus": who = Who.focus; return true;
    case "player": who = Who.player; return true;
    default: return false;
    }
}

struct Macro
{
    string name;            /// none: there is no macro
    SpellId icon;           /// of this ability, or else of the one that it would use now
    string text;
}

/// WoW's numbers: 36 for everybody, then 18 of one character. Here a character is a class.
final class Macros
{
    enum ubyte shared_ = 36, own = 18, all = shared_ + own;
    enum size_t mostLetters = 255, mostOfName = 16;

    void delegate(string) store;            /// takes them whenever one changes
    private const(string)[] classes, spells;    /// names of the rows, in order
    private const(SpellId)[] ids;           /// of those spells
    private Macro[shared_] everybody;
    private Macro[own][ClassId] each;

    /// Without names they last as long as the program.
    this(const string[] classes = null, const string[] spells = null, const SpellId[] ids = null)
    {
        this.classes = classes;
        this.spells = spells;
        this.ids = ids;
        store = (text) {};
    }

    /// Numbers are from 1. One without a name is not there.
    Macro at(ClassId class_, size_t number) const
    {
        if (number >= 1 && number <= shared_)
            return everybody[number - 1];
        if (number > shared_ && number <= all)
            if (const mine = class_ in each)
                return (*mine)[number - shared_ - 1];
        return Macro.init;
    }

    void set(ClassId class_, size_t number, Macro macro_)
    in (number >= 1 && number <= all)
    {
        put(class_, number, macro_);
        if (classes.length)
            store(save);
    }

    private void put(ClassId class_, size_t number, Macro macro_)
    {
        if (number <= shared_)
        {
            everybody[number - 1] = macro_;
            return;
        }
        if (class_ !in each)
            each[class_] = (Macro[own]).init;
        each[class_][number - shared_ - 1] = macro_;
    }

    string save() const
    {
        import std.conv : to;

        auto lines = appender!string;
        void write(string where, size_t place, const ref Macro one)
        {
            if (!one.name.length)
                return;
            lines ~= "[" ~ where ~ " " ~ (place + 1).to!string ~ "]\nname = " ~ one.name ~ "\n";
            if (one.icon)
                lines ~= "icon = " ~ spells[ids.countUntil(one.icon)] ~ "\n";
            foreach (line; one.text.splitter('\n'))
                lines ~= "text = " ~ line ~ "\n";
        }
        foreach (i, ref one; everybody)
            write("shared", i, one);
        foreach (number, name; classes)
            if (const mine = ClassId(cast(uint) number + 1) in each)
                foreach (i, ref one; *mine)
                    write(name, i, one);
        return lines[];
    }

    /// Takes what save gave. What belongs to a class or an ability that no longer exists is left out.
    void load(string source)
    {
        import std.conv : ConvException, to;
        import std.range : walkLength;
        import std.utf : byDchar;

        everybody[] = Macro.init;
        each = null;
        ClassId class_;
        size_t number;
        Macro one;
        bool begun;
        void finish()
        {
            if (number && one.name.length && one.name.byDchar.walkLength <= mostOfName && one.text.byDchar.walkLength <= mostLetters)
                put(class_, number, one);
            one = Macro.init;
            begun = false;
        }
        foreach (raw; source.lineSplitter)
        {
            const line = raw.strip;
            if (line.startsWith("[") && line.endsWith("]"))
            {
                finish();
                number = 0;
                const parts = line[1 .. $ - 1].findSplit(" ");
                const found = classes.countUntil(parts[0]);
                size_t place;
                try
                    place = parts[2].to!size_t;
                catch (ConvException)
                    continue;
                if (parts[0] == "shared" && place >= 1 && place <= shared_)
                    number = place;
                else if (found >= 0 && place >= 1 && place <= own)
                {
                    class_ = ClassId(cast(uint) found + 1);
                    number = shared_ + place;
                }
                continue;
            }
            const parts = line.findSplit("=");
            const value = parts[2].strip;
            switch (parts[0].strip)
            {
            case "name":
                one.name = value;
                break;
            case "icon":
                const spell = spells.countUntil(value);
                one.icon = spell < 0 ? SpellId.init : ids[spell];
                break;
            case "text":
                one.text ~= (begun ? "\n" : "") ~ value;
                begun = true;
                break;
            default:
                break;
            }
        }
        finish();
    }
}

version (unittest)
{
    private Trouble knows(string title)
    {
        return title == "Dash" ? Trouble.ownKey : ["Shard", "Beam", "Harden"].canFind(title) ? Trouble.none : Trouble.ability;
    }

    private Line only(string text)
    {
        Problem problem;
        auto lines = read(text, (title) => knows(title), problem);
        assert(!problem.what && lines.length == 1, problem.word);
        return lines[0];
    }

    private string outcome(string text, Moment moment)
    {
        Who who;
        string what;
        return only(text).choose(moment, who, what) ? what ~ [" at target", " at focus", " at player"][who] : "nothing";
    }
}

unittest // The first option that holds, and in it the first brackets that hold. Without brackets it always holds.
{
    Moment none, shift = {shift: true}, alt = {alt: true}, enemy, dead;
    enemy.seen[Who.focus] = Seen(true, false, true, false);
    dead.seen[Who.focus] = Seen(true, false, true, true);
    assert(outcome("/cast Shard", none) == "Shard at target");
    enum line = "/cast [mod:shift] Harden; [@focus, harm, nodead][@player,mod:ctrl/alt] Beam ; Shard";
    assert(outcome(line, none) == "Shard at target");
    assert(outcome(line, shift) == "Harden at target");
    assert(outcome(line, enemy) == "Beam at focus");
    assert(outcome(line, dead) == "Shard at target");
    assert(outcome(line, alt) == "Beam at player");
    assert(outcome("/cast [mod] Beam", none) == "nothing" && outcome("/cast [mod] Beam", alt) == "Beam at target");
    assert(outcome("/cast [nomod] Beam", none) == "Beam at target" && outcome("/cast [nomod] Beam", shift) == "nothing");
    assert(outcome("/cast [] Beam", none) == "Beam at target");
    // Conditions ask about whom the brackets name, and otherwise about the target.
    assert(outcome("/cast [harm] Beam", enemy) == "nothing");
    assert(outcome("/focus player", none) == " at player" && outcome("/TARGET [@focus]", none) == " at focus");
}

unittest // Each mistake, with its line. Remarks and empty lines are none.
{
    Problem of(string text)
    {
        Problem problem;
        read(text, (title) => knows(title), problem);
        return problem;
    }
    assert(!of("#showtooltip\n-- mine\n\n/stopcasting\n/cast Beam\n/startattack").what);
    assert(of("/cast Beam\n/dance") == Problem(Trouble.command, 2, "/dance"));
    assert(of("Beam") == Problem(Trouble.command, 1, "Beam"));
    assert(of("/cast [combat] Beam") == Problem(Trouble.condition, 1, "combat"));
    assert(of("/cast [mod:x] Beam") == Problem(Trouble.condition, 1, "mod:x"));
    assert(of("/cast [@party1] Beam") == Problem(Trouble.unit, 1, "@party1"));
    assert(of("/cast [mod Beam").what == Trouble.bracket && of("/cast Beam [mod]").what == Trouble.bracket);
    assert(of("/cast Baem") == Problem(Trouble.ability, 1, "Baem"));
    assert(of("/cast Dash").what == Trouble.ownKey && of("/cast [mod]").what == Trouble.missing && of("/cast").what == Trouble.missing);
    assert(of("/stopcasting now").what == Trouble.extra && of("/target Somebody").what == Trouble.unit);
}

unittest // What is kept is the same after loading. Whatever is unknown or too long is left out.
{
    auto make() { return new Macros(["melee", "caster"], ["slash", "beam"], [SpellId(53), SpellId(59)]); }
    auto macros = make();
    string kept;
    macros.store = (text) { kept = text; };
    macros.set(ClassId(2), 1, Macro("Both = one", SpellId.init, "/cast Beam\n\n/startattack"));
    macros.set(ClassId(2), 37, Macro("Mine", SpellId(59), "/cast Beam"));
    assert(kept == "[shared 1]\nname = Both = one\ntext = /cast Beam\ntext = \ntext = /startattack\n[caster 1]\nname = Mine\nicon = beam\ntext = /cast Beam\n");
    auto other = make();
    other.load("[nobody 1]\nname = a\n[shared 37]\nname = b\n[shared x]\nname = c\n" ~ kept);
    assert(other.save == kept);
    assert(other.at(ClassId(2), 37).name == "Mine" && !other.at(ClassId(1), 37).name.length && other.at(ClassId(1), 1).name.length);
    macros.set(ClassId(2), 37, Macro.init);
    assert(!macros.save.canFind("caster"));
    other.load("[shared 1]\nname = 12345678901234567\n");
    assert(!other.save.length);
}
