module engine.client.view.channel;

import engine.assets.animation : Clip, Marker;
import engine.client.view.bodypose : BodyPose, mix, sample;
import engine.client.view.motions : Motion;
import std.algorithm : max, min;
import std.math : floor;

/// The same marker pair is checked for every variation at load time and used for playback.
uint holdAt(const ref Clip clip, out uint contact, string row = "")
{
    uint swing = uint.max;
    foreach (marker; clip.markers)
    {
        if (marker.name == "swing")
            swing = marker.at;
        if (marker.name == "hit")
        {
            contact = marker.at;
            break;
        }
    }
    if (contact <= swing)
        throw new Exception("spell_motions [" ~ row ~ "] needs a swing before its hit");
    return swing;
}

/// One clip running, fading in over whatever was shown before it.
package struct Channel
{
    const(Clip)* clip;
    Motion motion;
    bool loops;
    float time = 0;             /// milliseconds
    float rate = 1;
    private BodyPose before;    /// what was shown when the clip began. Standing still, so three changes in a row cannot leap
    private float faded = 1;
    private float heardTo = -1; /// the markers up to here were reported

    bool ended() const
    {
        return !loops && time >= clip.length;
    }

    void start(const(Clip)* next, Motion motion, bool loops, float time)
    {
        if (clip)
        {
            BodyPose now;
            evaluate(now);
            before.copy(now);
            faded = 0;
        }
        contact = 0;
        clip = next;
        this.motion = motion;
        this.loops = loops;
        this.time = time;
        rate = 1;
        heardTo = time - 1;
    }

    uint contact;
    private double remaining = 0, limit = 0;
    bool released;

    /// The marker names belong to the imported clip, the duration to the visual kit.
    void timeStrike(uint duration, uint holdMs)
    {
        assert(duration);
        time = holdAt(*clip, contact);
        heardTo = time - 1;
        rate = (contact - time) / duration;
        remaining = duration;
        limit = holdMs;
        released = false;
    }

    bool holdBeforeHit(float seconds, float elapsed)
    {
        const left = remaining;
        remaining = max(0, left - seconds * 1000);
        advance(min(seconds, cast(float)(left / 1000)));
        import std.math : nextDown;
        // Rounding six 60 Hz frames must neither report the marker early nor stop short.
        const beforeHit = nextDown(float(contact));
        if (remaining > 0)
        {
            time = min(time, beforeHit);
            return true;
        }
        time = beforeHit;
        if (released)
        {
            time = contact;
            rate = 1;
            contact = 0;
            return true;
        }
        limit -= left > 0 ? max(0, seconds * 1000 - left) : elapsed * 1000;
        return limit > 0;
    }

    /// The markers that were passed since it was last asked. For clips that play once.
    const(Marker)[] passed()
    {
        size_t from, to;
        foreach (marker; clip.markers)
        {
            from += marker.at <= heardTo;
            to += marker.at <= time;
        }
        heardTo = time;
        return clip.markers[from .. to];
    }

    /// Returns whether a loop began again.
    bool advance(float seconds)
    {
        advanceBlend(seconds);
        return advancePlayback(seconds * 1000 * rate);
    }

    void advanceBlend(float seconds)
    {
        faded = clip.blend ? min(1, faded + seconds * 1000 / clip.blend) : 1;
    }

    bool advancePlayback(float milliseconds)
    {
        return loopsCrossed(milliseconds) != 0;
    }

    uint loopsCrossed(float milliseconds)
    {
        time += milliseconds;
        if (time < clip.length)
            return 0;
        if (!loops)
        {
            time = clip.length;
            return 0;
        }
        const wraps = floor(time / clip.length);
        time -= clip.length * wraps;
        return cast(uint) wraps;
    }

    void evaluate(ref BodyPose pose) const
    {
        sample(*clip, time, pose);
        if (faded >= 1)
            return;
        const away = 1 - faded * faded * (3 - 2 * faded);
        foreach (i, ref joint; pose.joints)
            mix(joint, before.joints[i], away);
    }
}

/// Count contacts in (from, to], including each complete turn of the loop.
package uint stepsIn(const ref Clip clip, float from, float to, uint loops) pure nothrow @nogc @safe
{
    uint steps;
    foreach (ref marker; clip.markers)
        if (marker.name == "step")
            steps += loops + (marker.at <= to) - (marker.at <= from);
    return steps;
}

@safe unittest // the human's run: 600 ms would be its length, so 267 and 600 are steps
{
    Clip clip = {length: 667, markers: [Marker("hit", 100), Marker("step", 267), Marker("step", 600)]};
    assert(clip.stepsIn(0, 266, false) == 0 && clip.stepsIn(266, 267, false) == 1 && clip.stepsIn(267, 280, false) == 0);
    assert(clip.stepsIn(590, 10, true) == 1 && clip.stepsIn(610, 270, true) == 1 && clip.stepsIn(610, 10, true) == 0);
}

unittest // Reject a missing swing or a hit that precedes it, naming the offending row.
{
    import std.algorithm : canFind;
    import std.exception : collectException;
    uint hit;
    foreach (markers; [[Marker("hit", 433)], [Marker("hit", 333), Marker("swing", 433)],
                       [Marker("swing", 433), Marker("hit", 333)]])
    {
        Clip clip = {markers: markers};
        const problem = collectException(holdAt(clip, hit, "bad_row"));
        assert(problem && problem.msg.canFind("bad_row"));
    }
}
