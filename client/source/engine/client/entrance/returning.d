/// After a lost line: when to try again, and when to leave it to the player. It knows no line and no screen.
module engine.client.entrance.returning;

/// Only for whoever was in the world. An answer that is not a lost line ends it.
struct Returning
{
    /// Seconds after the loss. No try begins before the last one has failed. These and the end are ours.
    private static immutable double[] tries = [0, 1, 2, 4, 8, 15];
    private enum double longest = 30;
    private enum double holds = 30;     /// seconds that a line must have held. Whoever loses it sooner after coming back goes on with the tries that are left

    private double since = 0;           /// the loss, without the time when they were back
    private size_t tried;
    private bool isTrying, isOn_;

    bool isOn() const
    {
        return isOn_;
    }

    /// The line is gone, or could not be had: the first time in the world, and then after each try. Held: for so many seconds there was one.
    void lost(double held = 0)
    {
        if (!isOn && held >= holds)
            this = Returning.init;
        isOn_ = true;
        isTrying = false;
    }

    /// They are back. What came before is not forgotten yet.
    void arrived()
    {
        isOn_ = isTrying = false;
    }

    void stop()
    {
        this = Returning.init;
    }

    /// In every picture, with the seconds since the last one. True: try now.
    bool isDue(double seconds)
    {
        if (!isOn)
            return false;
        since += seconds;
        if (isTrying || tried == tries.length || since >= longest || since < tries[tried])
            return false;
        tried++;
        return isTrying = true;
    }

    bool isTooLate() const
    {
        return isOn && (since >= longest || !isTrying && tried == tries.length);
    }
}

unittest // At 0, 1, 2, 4, 8 and 15 s when each fails at once, and then no more
{
    Returning back;
    assert(!back.isOn && !back.isDue(1) && !back.isTooLate);
    back.lost();
    double[] at;
    foreach (i; 0 .. 200)                       // steps of an eighth, which add up exactly
        if (back.isDue(i ? 0.125 : 0))
        {
            at ~= i * 0.125;
            back.lost();
            assert(back.isTooLate == (at.length == 6));
        }
    assert(at == [0, 1, 2, 4, 8, 15]);
}

unittest // A try that takes 8 s is waited for, and the next begins at once. The one that still runs after 30 s was the last
{
    Returning back;
    back.lost();
    assert(back.isDue(0) && !back.isDue(8));
    back.lost();
    assert(back.isDue(0) && !back.isDue(21.5) && !back.isTooLate && !back.isDue(0.5) && back.isTooLate);
    back.stop();
    assert(!back.isOn && !back.isTooLate);
    back.lost();
    assert(back.isDue(0));                      // another loss counts from its own beginning
}

unittest // A line that breaks each time they are back: the same six tries and no more. One that has held for 30 s is a new beginning, and 29.9 are not enough
{
    Returning back;
    double[] at;
    back.lost(100);
    foreach (i; 0 .. 200)
        if (back.isDue(i ? 0.125 : 0))
        {
            at ~= i * 0.125;
            back.arrived();
            assert(!back.isOn && !back.isTooLate && !back.isDue(5));
            back.lost(29.9);
        }
    assert(at == [0, 1, 2, 4, 8, 15] && back.isTooLate);
    back.arrived();
    back.lost(30);
    assert(back.isDue(0) && !back.isTooLate);
}
