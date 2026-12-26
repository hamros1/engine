/// What the game writes down of an evening on the network. Of the player it knows nothing: it is given a line, and how long a picture took.
module engine.apps.studio.evenings;

import engine.net : LinkStatistics;
import engine.platform.evening : Evening, PictureTimes;

/// Milliseconds, and counted since the game was started. A hop there and back is the delay.
struct GameLine
{
    float delayMs;
    float sentAgain;
    ulong lostLines;
    float usualPictureMs, longestPictureMs;
}

final class GameEvening
{
    private Evening!GameLine file;
    private PictureTimes pictures;
    private ulong earlier, latest, lost;    /// packets sent again on the lines before this one, and on this one
    private bool wasLoading;

    this(string root)
    {
        file = new Evening!GameLine(root, "evening", "Your game: delay, packets sent again and lost lines since the start, usual and longest time of a picture.");
    }

    /// In every picture in the world, with the seconds since the last one. Loading: a place is being read, and nobody plays.
    void picture(const LinkStatistics line, bool loading, double seconds)
    {
        if (!loading && !wasLoading)
            pictures.add(seconds);
        wasLoading = loading;
        latest = line.resent;
        if (!file.isDue(seconds))
            return;
        GameLine now = {lostLines: lost};
        if (line.roundTripMs > 0)       // a system that knows nothing of the line says 0
        {
            now.delayMs = line.roundTripMs;
            now.sentAgain = earlier + latest;
        }
        pictures.take(now.usualPictureMs, now.longestPictureMs);
        file.write(now);
    }

    /// They leave the world. Broke: nobody said goodbye.
    void left(bool broke)
    {
        earlier += latest;
        latest = 0;
        lost += broke;
        wasLoading = true;          // the first picture after coming back has waited for more than itself
    }

    void close()
    {
        file.close();
    }
}

unittest // Eleven pictures of a second each, the second of them after loading: a line after the tenth second. Then the line breaks, and the next one counts on
{
    import engine.platform.files : localSetting;
    import engine.platform.securefiles : TemporaryDirectory;
    import std.algorithm : canFind, startsWith;
    import std.string : splitLines;

    auto folder = TemporaryDirectory.create();
    auto evening = new GameEvening(folder.path);
    LinkStatistics line = {roundTripMs: 60.4f, resent: 3};
    foreach (i; 0 .. 10)
        evening.picture(line, i == 0, i == 1 ? 1.5 : i == 2 ? 0.5 : 1);
    evening.left(true);
    line = LinkStatistics.init;
    line.resent = 2;
    foreach (i; 0 .. 20)
    {
        line.roundTripMs = i < 10 ? 0 : 62;
        evening.picture(line, false, 1);
    }
    evening.close();
    const lines = localSetting(folder.path, "evening").splitLines;
    assert(lines.length == 4 && lines[0].startsWith("# Your game"));
    // the one of 1.5 s comes right after loading and does not count: the longest is 1 s
    assert(lines[1][8 .. $] == "  delayMs 60.4  sentAgain 3  lostLines 0  usualPictureMs 1000  longestPictureMs 1000", lines[1]);
    assert(lines[2][8 .. $] == "  delayMs -  sentAgain -  lostLines 1  usualPictureMs 1000  longestPictureMs 1000", lines[2]);
    assert(lines[3][8 .. $] == "  delayMs 62  sentAgain 5  lostLines 1  usualPictureMs 1000  longestPictureMs 1000", lines[3]);
}
