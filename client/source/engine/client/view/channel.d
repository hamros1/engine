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
