/// How large the player wants the interface: in hundredths of the size that it has by itself, which is WoW's automatic one. All numbers but WoW's 1.00 are ours.
module engine.client.interfacesize;

import engine.ui.defs : TextStyleDef;
import engine.ui.scale : mostPixelsPerUnit, pixelsPerUnit;
import std.algorithm : min;
import std.conv : to;
import std.exception : enforce;
import std.math : round;

struct InterfaceSize
{
    enum int least = 75, most = 110, step = 5, itself = 100;
    private enum float readable = 9;            /// pixels: no letters of the interface become smaller

    void delegate(int percent) keep;            /// takes it when the player changes it
    private int wanted = itself;
    private float automatic = 1, largest = 1;   /// pixels of a unit in this window
    private float letters = 0;                  /// the height of the smallest ones, in units. Those over the heads do not change

    /// The pixels of a unit in a window of this height, where the bar at the bottom has room for so many.
    float unitIn(float room, float height, const TextStyleDef[] styles)
    {
        automatic = min(room, pixelsPerUnit(height));
        largest = min(room, mostPixelsPerUnit(height));
        letters = float.infinity;
        foreach (ref style; styles)
            if (!style.inWorld)
                letters = min(letters, style.height);
        return automatic * now / itself;
    }

    /// As the player wants it, or as near to that as this window allows. What they want is kept for a larger one.
    int now() const
    {
        int at = wanted;
        while (!fits(at))
            at += at < itself ? step : -step;
        return at;
    }

    /// Whether there is another step, -1 for smaller and 1 for larger.
    bool may(int way) const
    {
        const to = now + way * step;
        return to >= least && to <= most && fits(to);
    }

    void change(int way)
    {
        if (!may(way))
            return;
        wanted = now + way * step;
        if (keep)
            keep(wanted);
    }

    /// Throws if it is no number that one can choose here. Then it stays as it is.
    void load(string source)
    {
        if (!source.length)
            return;
        const number = source.to!int;
        enforce(number >= least && number <= most && number % step == 0, source ~ " is no size between 75 and 110 in steps of 5");
        wanted = number;
    }

    private bool fits(int percent) const
    {
        const unit = automatic * percent / itself;
        return percent == itself || (percent < itself ? round(letters * unit) >= readable : unit <= largest * 1.0001f);
    }
}

unittest // The smallest letters are 10 units. In a window of 1440 lines a unit has 1.6875 pixels by itself, and 1.875 at WoW's 1.00: 111 in 100 of that
{
    import std.exception : assertThrown;

    TextStyleDef small = {height: 10}, name = {height: 8, inWorld: true};
    const styles = [small, name];
    InterfaceSize size;
    int[2] reach(float room, float height)      // what one can choose
    {
        size.unitIn(room, height, styles);
        while (size.may(-1))
            size.change(-1);
        const first = size.now;
        while (size.may(1))
            size.change(1);
        return [first, size.now];
    }
    assert(reach(3, 1440) == [75, 110] && reach(3, 1080) == [75, 110]);         // 12.7 and 9.5 pixels
    assert(reach(3, 900) == [85, 110]);         // 8.96 pixels are letters of 9, and 80 would give 8.4
    assert(reach(3, 720) == [95, 100]);         // 0.9375 is WoW's 1.00 already. 95 gives 8.9 pixels, and 90 only 8.4
    assert(reach(1, 1440) == [85, 100]);        // a narrow window: the bar at the bottom fills it. 85 gives 8.5 pixels, which are letters of 9

    // What was wanted in a large window comes back there
    size.load("75");
    assert(size.unitIn(3, 1440, styles) == 1.265625f && size.now == 75);
    assert(size.unitIn(3, 720, styles) < 0.9f && size.now == 95 && size.unitIn(3, 1440, styles) == 1.265625f && size.now == 75);
    int[] kept;
    size.keep = (percent) { kept ~= percent; };
    size.change(-1);
    size.change(1);
    size.change(-1);
    assert(kept == [80, 75]);
    foreach (nonsense; ["huge", "74", "77", "115", "-90", "1e9", "99999999999", "90%"])
        assertThrown(size.load(nonsense), nonsense);
    size.load("");
    assert(size.now == 75);
}
