/// One visible body's fresh movement, in the order it will be displayed.
module engine.client.view.travel;

import engine.client.view.track : Track;
import engine.core.math : Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.unit : Body, Medium;
import std.algorithm : max, min;

package struct TravelSegment
{
    Vec3 velocity;
    float seconds;
    bool grounded;
    float moving;       /// time represented by unfrozen travel
    float blending;     /// unfrozen time in this picture
}

struct Travel
{
    private TravelSegment[] buffer;
    private size_t count;
    private double consumedThrough;
    private double lastStep = 0;
    private float partial = 0, paused = 0;
    package bool active, forced;
    package Vec3 direction;

    /// A complete prediction, or the newly displayed part of one.
    void grounded(const ref Body before, const ref Body after, float seconds = 1.0f / ticksPerSecond)
    {
        const ground = before.medium == Medium.ground && after.medium == Medium.ground;
        record((after.position - before.position) * ticksPerSecond, seconds, ground, before.travel.forced);
    }

    /// The observer has positions, not the intervening collision path. Never join an
    /// endpoint from the old Track to one on the corrected Track.
    void estimated(const ref Track track, double now, double step)
    {
        active = true;
        if (step == lastStep)
            return;
        if (lastStep && step > lastStep && step < lastStep + 1.001 && now > consumedThrough)    // the rest of a step can come to a little more
        {
            const steps = step - lastStep;
            double from = consumedThrough;
            while (from < now)
            {
                double end;
                const part = track.interval(from, now, end);
                const seconds = cast(float)((end - from) / (now - consumedThrough) * steps / ticksPerSecond);
                record(part.velocity * cast(float)((now - consumedThrough) / steps), seconds, part.medium == Medium.ground, part.forced);
                from = end;
            }
        }
        else
        {
            forced = false;
            direction = Vec3.init;
        }
        lastStep = step;
        consumedThrough = now;
    }

    private void record(Vec3 velocity, float seconds, bool ground, bool displaced)
    {
        active = true;
        if (seconds <= 0)
            return;
        velocity.z = 0;
        forced = displaced;
        direction = ground && !forced ? velocity : Vec3.init;
        if (count == buffer.length)
            buffer ~= TravelSegment.init;
        buffer[count++] = TravelSegment(direction, seconds, ground);
    }

    /// An online tick can begin several pictures before it is sampled. Only charge
    /// blending for this picture. Discard the paused part of each tick exactly once.
    package const(TravelSegment)[] consume(float elapsed, float seconds)
    {
        auto parts = buffer[0 .. count];
        count = 0;
        float start = -partial;
        const frozen = elapsed - seconds;
        foreach (ref part; parts)
        {
            const end = start + part.seconds;
            const prior = min(paused, part.seconds);
            paused -= prior;
            const skip = max(0, min(end, frozen) - max(start, 0));
            part.moving = max(0, part.seconds - prior - skip);
            part.blending = max(0, min(elapsed, end) - max(start, frozen));
            start = end;
        }
        // Never bank a stall. Online drops old inputs beyond its catch-up limit.
        partial = max(0, elapsed - start);
        paused += max(0, frozen - max(0, start));
        if (partial >= 1.0f / ticksPerSecond)
            partial = paused = 0;
        return parts;
    }
}

version (unittest)
{
    import engine.client.view.track : Pose;
    import engine.core.time : Tick;
    import std.math : abs;
}

unittest // A late stop corrects the already extrapolated position. There is no return trip.
{
    Travel travel;
    Track track;
    track.heard(Pose(Tick(0), Vec3.init));
    track.heard(Pose(Tick(3), Vec3(0.3, 0, 0)));
    travel.estimated(track, Track.delay + 3, 1);
    travel.estimated(track, Track.delay + 4, 2);
    const tick = 1.0f / ticksPerSecond;
    auto parts = travel.consume(tick, tick);
    assert(parts.length == 1 && abs(parts[0].velocity.x - 6) < 1e-4);
    track.heard(Pose(Tick(6), Vec3(0.3, 0, 0)));
    travel.estimated(track, Track.delay + 5, 3);
    assert(travel.consume(tick, tick)[0].velocity == Vec3.init);
    track.heard(Pose(Tick(9), Vec3(0.6, 0, 0)));
    travel.estimated(track, Track.delay + 12, 10); // stall
    assert(!travel.consume(0.25, 0.25).length);
    travel.estimated(track, Track.delay + 13.05, 11);
    assert(abs(travel.consume(tick, tick)[0].velocity.x - 6.3) < 1e-4);
    travel.estimated(track, Track.delay + 14.5, 12);
    travel.consume(tick, tick);
    travel.estimated(track, Track.delay + 15.5, 13);
    parts = travel.consume(tick, tick);
    assert(parts.length == 2 && abs(parts[0].velocity.x * parts[0].moving - 0.05) < 1e-5);
    assert(parts[1].velocity == Vec3.init);
}

unittest // The medium changes halfway. A discontinuity adds no distance.
{
    Travel travel;
    Track track;
    track.heard(Pose(Tick(0), Vec3.init));
    track.heard(Pose(Tick(3), Vec3(0.3, 0, 0), 0, Medium.air));
    travel.estimated(track, Track.delay + 1, 1);
    travel.estimated(track, Track.delay + 2, 2);
    auto parts = travel.consume(1.0f / 60, 1.0f / 60);
    assert(parts.length == 2 && parts[0].grounded && !parts[1].grounded);
    assert(abs(parts[0].velocity.x * parts[0].moving - 0.05) < 1e-5);
    track.heard(Pose(Tick(6), Vec3(30, 0, 0)));
    travel.estimated(track, Track.delay + 5, 5);
    travel.estimated(track, Track.delay + 6, 6);
    assert(travel.consume(1.0f / 60, 1.0f / 60)[0].velocity == Vec3.init);
}
