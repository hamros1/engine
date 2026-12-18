/// Logging without globals: whoever needs a Log is given one, and the app decides where lines go.
module engine.core.log;

enum Severity { detail, info, warning, error }

struct LogLine
{
    Severity severity;
    string source;
    string message;
}

/// Adds the time and writes the line. Must accept calls from any thread that holds the Log.
alias LogSink = void delegate(const LogLine line) @safe;

/// A default Log is silent.
struct Log
{
    private LogSink sink;
    private string source;
    private Severity minimum;

    this(LogSink sink, string source, Severity minimum = Severity.info) pure nothrow @nogc @safe
    {
        this.sink = sink;
        this.source = source;
        this.minimum = minimum;
    }

    /// The same destination under another name.
    Log named(string source) const pure nothrow @nogc @safe
    {
        return Log(sink, source, minimum);
    }

    /// log.info!"loaded %s rows"(count): the format is checked when compiling, and nothing is built for a
    /// line that is not wanted.
    alias detail = write!(Severity.detail);
    alias info = write!(Severity.info); /// ditto
    alias warning = write!(Severity.warning); /// ditto
    alias error = write!(Severity.error); /// ditto

    private template write(Severity severity)
    {
        void write(string message, Args...)(Args args) const
        {
            import std.format : format;

            if (sink is null || severity < minimum)
                return;
            sink(LogLine(severity, source, format!message(args)));
        }
    }
}

@safe unittest
{
    LogLine[] lines;
    const log = Log((const LogLine line) { lines ~= line; }, "assets");
    log.detail!"hidden"();
    log.info!"loaded %s of %s"(3, 4);
    log.named("net").error!"closed"();
    assert(lines == [
        LogLine(Severity.info, "assets", "loaded 3 of 4"),
        LogLine(Severity.error, "net", "closed"),
    ]);
    static assert(!__traits(compiles, log.info!"%s and %s"(1)));
    Log.init.error!"nobody hears this"();
}
