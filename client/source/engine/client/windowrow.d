/// Windows never lie over each other. As in WoW each has its side of the screen: the first one stands at the edge and the next beside it, and when there is
/// no room for all of them the one that has been open longest closes.
module engine.client.windowrow;

import std.algorithm : clamp, max, min;

package struct Stand
{
    enum Side : ubyte { left, right, middle }

    Side side;
    bool isOpen;
    float width = 0;                    /// in units, with what hangs beside it
    void delegate() close;
    void delegate(float x) move;        /// from the edge of its side, or from the middle of the screen to its own
    float until = float.infinity;       /// of one in the middle: where it had better end, from the left edge of the screen, for something that is no window
    float wish = 0;                     /// of one in the middle: how far to the right of it its own had better be
}

package struct WindowRow
{
    enum float edge = 16, gap = 18;     /// in units. Ours
    float[2] free = [0, 0];             /// where the middle is empty, from the left edge of the screen
    private uint[] since;               /// by window: when it opened, or 0
    private uint clock;

    /// Always the same windows in the same order. Of those in the middle only the last one stays. Says whether one has opened since the last time.
    bool arrange(Stand[] all, float screen)
    {
        since.length = all.length;
        const before = clock;
        foreach (i, ref one; all)
            since[i] = !one.isOpen ? 0 : since[i] ? since[i] : ++clock;
        void close(size_t i)
        {
            all[i].close();
            all[i].isOpen = false;
            since[i] = 0;
        }
        foreach (i, ref one; all)
            foreach (j, ref other; all)
                if (one.isOpen && other.isOpen && one.side == Stand.Side.middle && other.side == Stand.Side.middle && since[i] < since[j])
                    close(i);
        while (true)
        {
            float needed = 2 * edge - gap;
            size_t oldest = all.length, open;
            foreach (i, ref one; all)
                if (one.isOpen)
                {
                    needed += one.width + gap;
                    open++;
                    if (oldest == all.length || since[i] < since[oldest])
                        oldest = i;
                }
            if (needed <= screen || open < 2)
                break;
            close(oldest);
        }
        float[2] used = [edge, edge];
        foreach (side; [Stand.Side.left, Stand.Side.right])
            for (uint after;;)
            {
                size_t next = all.length;
                foreach (i, ref one; all)
                    if (one.isOpen && one.side == side && since[i] > after && (next == all.length || since[i] < since[next]))
                        next = i;
                if (next == all.length)
                    break;
                all[next].move(used[side]);
                used[side] += all[next].width + gap;
                after = since[next];
            }
        free = [used[0], screen - used[1]];
        foreach (ref one; all)
            if (one.isOpen && one.side == Stand.Side.middle)
            {
                const low = free[0] + one.width / 2, high = free[1] - one.width / 2;
                one.move((low > high ? (low + high) / 2 : clamp(screen / 2 + one.wish, low, max(low, min(high, one.until - one.width / 2)))) - screen / 2);
            }
        return clock != before;
    }
}

unittest // On a screen of 1000: 400 stands at 16, 300 beside it at 16 + 400 + 18, and 200 at the right edge. Between them 752 to 766 is free
{
    float[4] at = 0;
    bool[4] open = [true, false, false, false];
    WindowRow row;
    bool see()
    {
        Stand[] all;
        static foreach (i, one; [Stand(Stand.Side.left, false, 400), Stand(Stand.Side.left, false, 300), Stand(Stand.Side.right, false, 200), Stand(Stand.Side.middle, false, 100)])
            all ~= Stand(one.side, open[i], one.width, { open[i] = false; }, (float x) { at[i] = x; });
        return row.arrange(all, 1000);
    }
    assert(see && !see && at[0] == 16 && row.free == [434, 984]);
    open[1] = true;
    see();
    assert(at[0] == 16 && at[1] == 434);
    open[2] = true;
    see();
    assert(open[0 .. 3] == [true, true, true] && at[2] == 16 && row.free == [752, 766]);
    open[3] = true;                                     // no room for 100 more: the first one goes, and the others move up
    see();
    assert(open == [false, true, true, true] && at[1] == 16 && at[3] == 0);
    open[0] = true;                                     // again the oldest one goes
    see();
    assert(open == [true, false, true, true] && at[0] == 16 && at[2] == 16);
    assert(row.free == [434, 766] && at[3] == 0);       // 434 + 50 is less than the middle at 500, and 766 - 50 is more: it stays there
}

unittest // One of 400 on a screen of 1000 had better end at 650: its middle is at 450. Beside one of 300 at the left it begins at 334 all the same, with its middle at 534
{
    float middle;
    bool open;
    WindowRow row;
    foreach (at; [-50, 34])
    {
        Stand[] all = [Stand(Stand.Side.left, open, 300, {}, (float) {}), Stand(Stand.Side.middle, true, 400, {}, (float x) { middle = x; }, 650)];
        row.arrange(all, 1000);
        assert(middle == at);
        open = true;
    }
}

unittest // One of 200 whose middle had better be 300 to the left on a screen of 1000: at 200. Beside one of 300 at the left it begins at 334. What had better be 450 to the left begins at the edge
{
    float middle;
    WindowRow row;
    void see(bool open, float wish)
    {
        Stand[] all = [Stand(Stand.Side.left, open, 300, {}, (float) {}), Stand(Stand.Side.middle, true, 200, {}, (float x) { middle = x; }, wish: wish)];
        row.arrange(all, 1000);
    }
    see(false, -300);
    assert(middle == -300);
    see(false, -450);
    assert(middle == 16 + 100 - 500);
    see(true, -300);
    assert(middle == 334 + 100 - 500);
}
