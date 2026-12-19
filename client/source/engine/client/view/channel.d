module engine.client.view.channel;

import engine.assets.animation : Clip, Marker;
import engine.client.view.bodypose : BodyPose, mix, sample;
import engine.client.view.motions : Motion;
import std.algorithm : min;
import std.math : floor;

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
        clip = next;
        this.motion = motion;
        this.loops = loops;
        this.time = time;
        rate = 1;
        heardTo = time - 1;
    }

    /// The marker names belong to the imported clip, the duration to the visual kit.
    void timeStrike(uint duration, out uint contact)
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
        if (!duration || contact <= swing)
            throw new Exception("a timed strike needs a swing before its hit");
        time = swing;
        heardTo = time - 1;
        rate = float(contact - swing) / duration;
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
        faded = clip.blend ? min(1, faded + seconds * 1000 / clip.blend) : 1;
        time += seconds * 1000 * rate;
        if (time < clip.length)
            return false;
        if (!loops)
        {
            time = clip.length;
            return false;
        }
        time -= clip.length * floor(time / clip.length);
        return true;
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

/// How many feet come down between two moments of a clip, the second included. Again: it began anew between them.
package uint stepsIn(const ref Clip clip, float from, float to, bool again) pure nothrow @nogc @safe
{
    uint steps;
    foreach (ref marker; clip.markers)
        if (marker.name == "step")
            steps += again ? marker.at > from || marker.at <= to : marker.at > from && marker.at <= to;
    return steps;
}

@safe unittest // the human's run: 600 ms would be its length, so 267 and 600 are steps
{
    Clip clip = {length: 667, markers: [Marker("hit", 100), Marker("step", 267), Marker("step", 600)]};
    assert(clip.stepsIn(0, 266, false) == 0 && clip.stepsIn(266, 267, false) == 1 && clip.stepsIn(267, 280, false) == 0);
    assert(clip.stepsIn(590, 10, true) == 1 && clip.stepsIn(610, 270, true) == 1 && clip.stepsIn(610, 10, true) == 0);
}
