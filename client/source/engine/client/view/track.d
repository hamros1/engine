/// Where other units are shown: a little in the past, between two states that really arrived.
module engine.client.view.track;

import engine.core.math : length, lerp, Vec3;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.unit : Medium;
import std.algorithm : clamp, max, min;
import std.math : floor, PI;

struct Pose
{
    Tick at;
    Vec3 position;
    float facing = 0;
    Medium medium;
    bool travelling;
    bool forced;
    bool airJumped;
}

/// Turns the client's steps into the server's time. Packets come early and late, so it goes by the least delayed ones.
struct ServerClock
{
    private enum window = 120;              /// steps
    private enum double hurry = 0.05;       /// how much faster or slower time may pass, so that nobody sees it
    private double ahead = 0;               /// server time minus the client's, as used
    private double asked = 0;               /// for this time of the client
    private long best = long.min, bestBefore = long.min;
    private ulong windowEnds;
    private bool started;

@safe pure nothrow @nogc:

    void heard(Tick server, ulong clientStep)
    {
        if (!server.number)
            return;                         // time stands still there until the first step, however long that takes
        const difference = server.number - cast(long) clientStep;
        if (clientStep >= windowEnds)
        {
            bestBefore = best;
            best = long.min;
            windowEnds = clientStep + window;
        }
        best = max(best, difference);
        if (!started)
            ahead = difference;
        started = true;
    }

    /// In every step and every picture between: the newest server time that can be known now, in ticks.
    double tick(double clientStep)
    {
        const wanted = max(best, bestBefore);
        if (!started)
            return 0;
        const share = clamp(clientStep - asked, 0, 1);
        asked = clientStep;
        ahead += clamp(wanted - ahead, -hurry * share, hurry * share);
        return clientStep + ahead;
    }
}

/// The same angle, between half a turn back and half a turn on.
private float shortWay(float angle) @safe pure nothrow @nogc
{
    return cast(float)(angle - 2 * PI * floor(angle / (2 * PI) + 0.5));
}

struct Track
{
    enum delay = ticksPerSecond / 10;           /// 100 ms: two states at 20 a second, so one may be lost
    private enum onwards = ticksPerSecond / 10; /// without news it goes on for this long
    private enum float leap = 70;               /// yards a second: faster than any fall, so it was moved, not moving

    private Pose[16] poses;                     /// in the order of time
    private size_t count;
    private bool stopped, finished;

@safe pure nothrow @nogc:

    /// Stop extending a run or swim, but keep interpolating and allow a fall to continue. It holds for as long as the track: whoever a friend raises
    /// later is shown between two known places as before, and only not guessed beyond the last one.
    void stop()
    {
        stopped = true;
    }

    /// The last pose can still arrive, but nobody moves beyond it.
    void finish()
    {
        finished = true;
    }

    void heard(const Pose pose)
    {
        size_t place = count;
        while (place > 0 && poses[place - 1].at > pose.at)
            place--;
        if (place > 0 && poses[place - 1].at == pose.at)
        {
            // A spawn and a snapshot can arrive for the same tick.
            poses[place - 1] = pose;
            return;
        }
        if (count == poses.length)
        {
            if (place == 0)
                return;
            foreach (i; 1 .. count)
                poses[i - 1] = poses[i];
            count--;
            place--;
        }
        foreach_reverse (i; place .. count)
            poses[i + 1] = poses[i];
        poses[place] = pose;
        count++;
    }

    /// The time is what ServerClock says.
    Pose shown(double serverTime) const
    in (count > 0)
    {
        if (finished)
            return poses[count - 1];
        const time = serverTime - delay;
        size_t after;
        while (after < count && poses[after].at.number <= time)
            after++;
        if (after == 0)
            return poses[0];
        if (after == count)
        {
            if (count == 1 || stopped && poses[count - 1].medium != Medium.air ||
                poses[count - 1].travelling || poses[count - 2].travelling)
                return poses[count - 1];
            const until = min(time, poses[count - 1].at.number + cast(double) onwards);
            return between(poses[count - 2], poses[count - 1], until);
        }
        return between(poses[after - 1], poses[after], time);
    }

    package struct Interval { Vec3 velocity; Medium medium; bool forced; }

    /// Split on every change of slope or medium on the same timeline as shown().
    package Interval interval(double from, double until, out double end) const
    in (count > 0 && from < until)
    {
        end = until;
        bool jump;
        foreach (i, ref pose; poses[0 .. count])
        {
            const at = pose.at.number + delay;
            if (at <= from)
                continue;
            end = min(end, at);
            if (i)
            {
                const earlier = poses[i - 1];
                const middle = at - (pose.at.number - earlier.at.number) * 0.5;
                if (pose.medium != earlier.medium && middle > from)
                    end = min(end, middle);
                jump = leaps(earlier, pose);
            }
            break;
        }
        const limit = poses[count - 1].at.number + delay + onwards;
        if (limit > from)
            end = min(end, limit);
        const sample = shown((from + end) / 2);
        const medium = sample.medium;
        if (jump)
            return Interval(Vec3.init, medium, sample.forced);
        const delta = shown(end).position - shown(from).position;
        return Interval(delta * cast(float)(ticksPerSecond / (end - from)), medium, sample.forced);
    }

    private static bool leaps(const Pose a, const Pose b)
    {
        return length(b.position - a.position) > leap * (b.at.number - a.at.number) / ticksPerSecond;
    }

    private static Pose between(const Pose a, const Pose b, double time)
    {
        const span = b.at.number - a.at.number;
        const share = cast(float)((time - a.at.number) / span);
        if (leaps(a, b))
            return share < 1 ? a : b;
        Pose pose = share < 0.5f ? a : b;
        // The start governs the entire interval to the next position, including
        // the final partial step into a wall. Do not switch at the midpoint.
        pose.forced = a.forced && share < 1;
        pose.position = lerp(a.position, b.position, share);
        pose.facing = a.facing + shortWay(b.facing - a.facing) * min(share, 1);
        return pose;
    }
}

@safe unittest // between two states, then a little further, then it stands
{
    Track track;
    track.heard(Pose(Tick(100), Vec3(0, 0, 0), 3));
    track.heard(Pose(Tick(106), Vec3(0.6, 0, 0), -3));
    track.heard(Pose(Tick(103), Vec3(0.3, 0.3, 0), 3));     // came late
    static bool near(float a, float b) => a - b < 1e-4f && b - a < 1e-4f;
    assert(track.shown(Track.delay + 50).position == Vec3(0, 0, 0));
    auto pose = track.shown(Track.delay + 101.5);
    assert(near(pose.position.x, 0.15) && near(pose.position.y, 0.15));
    pose = track.shown(Track.delay + 104.5);
    assert(near(pose.position.x, 0.45) && near(pose.facing, 3 + 0.1415927));       // the short way round
    assert(near(track.shown(Track.delay + 109).position.x, 0.9));
    assert(near(track.shown(Track.delay + 112).position.x, 1.2) && near(track.shown(Track.delay + 500).position.x, 1.2));
}

@safe unittest // who is moved somewhere else does not fly there
{
    Track track;
    track.heard(Pose(Tick(100), Vec3(0, 0, 0)));
    track.heard(Pose(Tick(103), Vec3(20, 0, 0)));
    assert(track.shown(Track.delay + 102.9).position.x == 0 && track.shown(Track.delay + 103).position.x == 20);
    assert(track.shown(Track.delay + 120).position.x == 20);
}

@safe unittest // more states than there is room for, in any order
{
    Track track;
    foreach (i; 0 .. 100)
        track.heard(Pose(Tick((i ^ 1) * 3), Vec3((i ^ 1) * 3, 0, 0)));
    foreach (tick; 270 .. 297)
        assert(track.shown(Track.delay + tick).position.x - tick < 1e-3 && tick - track.shown(Track.delay + tick).position.x < 1e-3);
}

@safe unittest // the clock follows the quickest packets and never leaps
{
    ServerClock clock;
    double before = 0;
    foreach (ulong step; 0 .. 2000)
    {
        const late = step % 5 == 0 ? 6 : 10 + step % 3;
        if (step % 3 == 0)
            clock.heard(Tick(1000 + step - late), step);
        const now = clock.tick(step);
        if (step > 0)
            assert(now - before > 0.94 && now - before < 1.06);
        before = now;
    }
    assert(before > 1000 + 1999 - 6.01 && before < 1000 + 1999 - 5.99);
}

@safe unittest // do not extend a fast segment through a wall, even if the boundary arrives late
{
    Track track;
    track.heard(Pose(Tick(100), Vec3(0, 0, 0)));
    track.heard(Pose(Tick(103), Vec3(2.1f, 0, 0), 0, Medium.ground, true));
    assert(track.shown(Track.delay + 105).position.x == 2.1f);
    track.heard(Pose(Tick(104), Vec3(2.5f, 0, 0)));
    assert(track.shown(Track.delay + 105).position.x == 2.5f);
    track.heard(Pose(Tick(101), Vec3(0.7f, 0, 0), 0, Medium.ground, true));
    assert(track.shown(Track.delay + 101).position.x == 0.7f);
    assert(track.shown(Track.delay + 105).position.x == 2.5f);
    track.heard(Pose(Tick(106), Vec3(2.75f, 0, 0)));
    assert(track.shown(Track.delay + 108).position.x == 3);
}
