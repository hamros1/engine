/// How an evening on the network went, in numbers: a line every ten seconds into a file in local, on this computer only. Nobody sends it but its owner.
module engine.platform.evening;

import engine.platform.clock : Clock;
import std.stdio : File;

/// Ours. Seconds between two lines, and how many there are at most: twelve hours of them, less than half a megabyte.
private enum double every = 10;
private enum most = 4320;

/// Line is a struct of numbers, and its names are the words in the file. No other type gets in, so no name, chat, address or typed word can.
/// A number that is not known, nan, is written as "-".
final class Evening(Line)
{
    static foreach (i, T; typeof(Line.tupleof))
        static assert(isPlainNumber!T, "only numbers are written down: " ~ __traits(identifier, Line.tupleof[i]));

    private File file;
    private double left = every;
    private uint written;

    /// What was there is written over. About is the first line, for whoever reads the file. If it cannot be written, the game goes on without.
    this(string root, string name, string about)
    {
        import std.file : mkdirRecurse;
        import std.path : buildPath, dirName;
        import std.stdio : stderr;

        const path = buildPath(root, "local", name ~ ".txt");
        try
        {
            mkdirRecurse(path.dirName);
            file = File(path, "w");
            file.writeln("# ", about, " Times are UTC. Nobody sees this file unless you send it.");
            file.flush();
        }
        catch (Exception problem)
        {
            stderr.writeln("cannot write local/", name, ".txt: ", problem.msg);
            file = File.init;
        }
    }

    /// In every picture or step while one is online, with the seconds since the last one. True: the ten seconds are over, so write now.
    bool isDue(double seconds)
    {
        left -= seconds;
        if (left > 0)
            return false;
        left = every;
        return true;
    }

    void write(const Line line)
    {
        import std.datetime.systime : Clock;
        import std.datetime.timezone : UTC;

        if (!file.isOpen || written >= most)
            return;
        try
        {
            file.writeln(textOf(line, Clock.currTime(UTC()).toISOExtString[11 .. 19]));
            file.flush();
            written++;
        }
        catch (Exception)
            file = File.init;           // the disk is full, for example. The game goes on
    }

    void close()
    {
        if (file.isOpen)
            file.close();
    }
}

private template isPlainNumber(T)
{
    import std.traits : isNumeric, Unqual;

    enum isPlainNumber = isNumeric!T && is(Unqual!T == T) && !is(T == enum);
}

private string textOf(Line)(const Line line, string at)
{
    import std.format : format;
    import std.math : isNaN;
    import std.string : chomp;

    string all = at;
    foreach (i, value; line.tupleof)
    {
        static if (__traits(isFloating, value))
            const said = value.isNaN ? "-" : format!"%.1f"(value).chomp(".0");
        else
            const said = format!"%s"(value);
        all ~= "  " ~ __traits(identifier, Line.tupleof[i]) ~ " " ~ said;
    }
    return all;
}

/// The times of the pictures of ten seconds: the usual one, with as many below it as above, and the longest.
struct PictureTimes
{
    private float[] all;

    void add(double seconds)
    {
        all ~= cast(float)(seconds * 1000);
    }

    /// In milliseconds, and it begins anew. Nan when there was none.
    void take(out float usual, out float longest)
    {
        import std.algorithm : sort;

        all.sort();
        if (all.length)
        {
            usual = all[$ / 2];
            longest = all[$ - 1];
        }
        all.length = 0;
        all.assumeSafeAppend();
    }
}

unittest // Of 10, 20, 30, 40 and 500 ms the usual is 30. After that nothing is known until there is another
{
    PictureTimes times;
    foreach (ms; [500, 10, 40, 20, 30])
        times.add(ms / 1000.0);
    float usual, longest;
    times.take(usual, longest);
    assert(usual == 30 && longest == 500);
    times.take(usual, longest);
    assert(usual != usual && longest != longest);
}

version (unittest)
    private struct Sample
    {
        float delay;
        ulong resent;
    }

unittest // Every line is a time and numbers behind words that stand in the code. What was there is gone, and it does not grow for ever
{
    import engine.platform.files : localSetting;
    import engine.platform.securefiles : TemporaryDirectory;
    import std.algorithm : all;
    import std.regex : ctRegex, matchFirst;
    import std.string : splitLines;

    static struct WithName
    {
        float delay;
        string name;
    }
    static struct WithLetter
    {
        char letter;
    }
    static assert(is(Evening!Sample) && !__traits(compiles, new Evening!WithName("", "", "")) && !__traits(compiles, new Evening!WithLetter("", "", "")));

    assert(textOf(Sample(61.25f, 3), "20:15:10") == "20:15:10  delay 61.2  resent 3" && textOf(Sample(float.nan, 0), "20:15:10") == "20:15:10  delay -  resent 0" && textOf(Sample(60, 0), "") == "  delay 60  resent 0");

    auto directory = TemporaryDirectory.create();
    auto first = new Evening!Sample(directory.path, "evening", "First.");
    first.write(Sample(1, 2));
    first.close();
    auto evening = new Evening!Sample(directory.path, "evening", "Second.");
    assert(!evening.isDue(9.75) && evening.isDue(0.25) && !evening.isDue(0.25));
    foreach (i; 0 .. most + 100)
        evening.write(Sample(1000, i));
    evening.close();
    const lines = localSetting(directory.path, "evening").splitLines;
    assert(lines.length == 1 + most && lines[0].length && lines[0][0 .. 9] == "# Second.");
    assert(lines[1 .. $].all!(line => !line.matchFirst(ctRegex!"^\\d\\d:\\d\\d:\\d\\d(  [a-zA-Z]+ (-|[0-9]+(\\.[0-9])?))+$").empty));
}
