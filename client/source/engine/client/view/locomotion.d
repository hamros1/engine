/// The base of a pose, under any strike, cast or flinch.
module engine.client.view.locomotion;

import engine.assets.animation : Clip;
import engine.client.camera : shortWay;
import engine.client.view.channel : Channel, stepsIn;
import engine.client.view.motions : isStance, Motion, MotionSet, onFoot;
import engine.client.view.showing : Showing;
import engine.client.view.travel : Travel, TravelSegment;
import engine.core.math : length;
import engine.core.random : Random;
import engine.game.unit : Medium;
import std.algorithm : any, clamp, max;
import std.math : abs, atan2, cos, exp, PI, sin;

package enum float quarter = PI / 2;

package struct Locomotion
{
    private const(MotionSet)* set;
    Channel base;
    private bool inAir, turnsLeft;
    float turnedFor = 0;    /// seconds for which the feet still show that they turn
    float hips = 0;
    private float spin = 0;
    private float straighten = 0;   /// seconds left to swing back from going sideways

    this(const(MotionSet)* set, float facing, ref Random random)
    {
        this.set = set;
        hips = facing;
        begin(base, Motion.idle, 0, random);
    }

    uint advance(Showing unit, float speed, float seconds, float elapsed, ref Random random, ref Travel travel)
    {
        const parts = travel.consume(elapsed, seconds);
        const grounded = travel.active && unit.medium == Medium.ground && unit.alive && !unit.stunned;
        if (grounded && !inAir && base.motion != Motion.landStanding && base.motion != Motion.landRunning)
        {
            unit.velocity = travel.direction;
            speed = length(unit.velocity);
        }
        turnHips(unit, speed, elapsed);
        const motion = chooseBase(unit, speed);
        const landing = motion == Motion.landStanding || motion == Motion.landRunning;
        const leaving = !inAir && unit.medium == Medium.air && unit.alive && !unit.stunned;
        inAir = unit.medium == Medium.air;
        // A sample boundary within a picture must not split an idle clip's clock.
        const striding = grounded && (onFoot(speed, false) != Motion.idle ||
            parts.any!(part => onFoot(length(part.velocity), false) != Motion.idle));
        uint steps;
        if (!landing && (striding || leaving))
        {
            steps = advanceStride(unit, parts, seconds, random);
            if (striding)
                return steps + stride(seconds, 0, random);
        }

        if (motion != base.motion)
            change(motion, random);
        else if (unit.takesOff && motion == Motion.jumpUp)
            base.start(base.clip, motion, base.loops, 0);
        return steps + timed(speed, seconds, random);
    }

    private uint timed(float speed, float seconds, ref Random random)
    {
        const motion = base.motion;
        const pace = set.entries[motion].groundSpeed;
        base.rate = pace > 0 && speed > 0.1f ? speed / pace : 1;
        const from = base.time;
        const again = base.advance(seconds);
        const steps = pace > 0 || motion == Motion.landRunning || motion == Motion.landStanding ? stepsIn(*base.clip, from, base.time, again) : 0;
        if (again && motion == Motion.idle)
            begin(base, Motion.idle, 0, random);
        return steps;
    }

    /// The latest interval owns the direction. Each earlier one still moves the
    /// appropriate foot and can cross a marker before a reversal in the same picture.
    private uint advanceStride(Showing unit, const(TravelSegment)[] parts, ref float seconds, ref Random random)
    {
        // The last sample may be airborne. Only spend the grounded share here.
        unit.medium = Medium.ground;
        uint steps;
        foreach (ref part; parts)
        {
            if (!part.grounded)
                continue;
            unit.velocity = part.velocity;
            const speed = length(unit.velocity);
            const motion = chooseBase(unit, speed);
            if (motion != base.motion)
                change(motion, random);
            if (motion == Motion.landStanding || motion == Motion.landRunning)
                steps += timed(speed, part.blending, random);
            else
                steps += stride(part.blending, speed * part.moving, random);
            seconds = max(0, seconds - part.blending);
        }
        if (!inAir && (!parts.length || !parts[$ - 1].grounded))
        {
            const motion = chooseBase(unit, length(unit.velocity));
            if (motion != base.motion)
                change(motion, random);
        }
        return steps;
    }

    private uint stride(float seconds, float yards, ref Random random)
    {
        base.advanceBlend(seconds);
        const pace = set.entries[base.motion].groundSpeed;
        const from = base.time;
        const byDistance = base.loops && pace > 0;
        const wraps = base.loopsCrossed(byDistance ? yards * 1000 / pace : seconds * 1000);
        const steps = byDistance ? stepsIn(*base.clip, from, base.time, wraps) : 0;
        if (wraps && base.motion == Motion.idle)
            begin(base, Motion.idle, 0, random);
        return steps;
    }

    private Motion chooseBase(const Showing unit, float speed)
    {
        if (unit.kneels)
            return Motion.kneel;
        if (!unit.alive)
            return Motion.dead;
        if (unit.stunned)
            return Motion.stunned;
        if (unit.medium == Medium.air)
            return unit.airborne(inAir, base.motion, base.ended);
        const backwards = speed > 0.1f && unit.velocity.x * cos(unit.facing) + unit.velocity.y * sin(unit.facing) < -0.35f * speed;
        const going = onFoot(speed, backwards);
        if (unit.lands(inAir, base.motion))
            return going == Motion.idle ? Motion.landStanding : going == Motion.run ? Motion.landRunning : going;
        if (base.motion == Motion.landStanding && going == Motion.idle && !base.ended
            || base.motion == Motion.landRunning && going == Motion.run && !base.ended)
            return base.motion;
        if (going != Motion.idle)
            return going;
        if (turnedFor > 0 && !isStance(unit.atEase))
            return turnsLeft ? Motion.turnLeft : Motion.turnRight;
        return unit.atEase;
    }

    /// The same foot stays down between two ways of going.
    private void change(Motion motion, ref Random random)
    {
        const goes = set.entries[motion].groundSpeed > 0 && set.entries[base.motion].groundSpeed > 0 && base.loops;
        begin(base, motion, goes ? base.time / base.clip.length : 0, random);
    }

    private void begin(ref Channel channel, Motion motion, float phase, ref Random random)
    {
        const entry = &set.entries[motion];
        size_t which;
        if (motion == Motion.idle && channel.clip && channel.motion == Motion.idle)
            which = pick(entry.variations, random);
        const clip = &entry.variations[which];
        if (channel.clip is clip && channel.motion == motion)
            return;
        channel.start(clip, motion, entry.loops, phase * clip.length);
    }

    private size_t pick(const(Clip)[] variations, ref Random random)
    {
        uint all;
        foreach (ref clip; variations)
            all += clip.weight;
        if (all == 0)
            return 0;
        uint drawn = random.below(all);
        foreach (i, ref clip; variations)
        {
            if (drawn < clip.weight)
                return i;
            drawn -= clip.weight;
        }
        assert(0);
    }

    /// WoW's. Going sideways the hips point the way and the legs run forwards, or backwards when the way leads back. Standing, the
    /// facing leads by up to a quarter turn while the player turns, and the feet catch up afterwards.
    private void turnHips(const Showing unit, float speed, float seconds)
    {
        turnedFor = max(0, turnedFor - seconds);
        if (!unit.alive || unit.medium == Medium.water)
        {
            hips = unit.facing;
            spin = straighten = 0;
            return;
        }
        const way = shortWay(atan2(unit.velocity.y, unit.velocity.x) - unit.facing);
        const sideways = speed > 0.1f && abs(sin(way)) > 0.1f;
        if (sideways)
        {
            straighten = 0.4f;
            swing(unit.facing, shortWay(cos(way) < -0.35f ? way + cast(float) PI : way), seconds);
        }
        else if (speed > 0.1f || unit.medium == Medium.air)
        {
            straighten -= seconds;
            if (straighten > 0)
                swing(unit.facing, 0, seconds);
            else
            {
                hips = unit.facing;
                spin = 0;
            }
        }

        const off = shortWay(unit.facing - hips);
        float turned = off - clamp(off, -quarter, quarter);
        if (!sideways && !unit.steered)
        {
            enum float catchUp = 35;    // radians a second. WoW's depends on the frame rate; at 60 it takes three frames
            turned = clamp(off, -max(catchUp * seconds, abs(turned)), max(catchUp * seconds, abs(turned)));
        }
        hips = shortWay(hips + turned);
        // the mouse reports less often than the screen is drawn, so a turn lasts a little longer than its last step
        if (abs(turned) > 1e-5f)
        {
            turnedFor = 0.1f;
            turnsLeft = turned > 0;
        }
        if (unit.turning)
        {
            turnedFor = max(turnedFor, 1e-3f);
            turnsLeft = unit.turning > 0;
        }
    }

    /// A spring without overshoot, towards that angle from the facing.
    private void swing(float facing, float aside, float seconds)
    {
        enum float quickness = 20;      // a second
        const off = clamp(shortWay(hips - facing), -quarter, quarter) - aside;
        const change = seconds * (spin + quickness * off), fade = exp(-quickness * seconds);
        hips = shortWay(facing + aside + (off + change) * fade);
        spin = (spin - quickness * change) * fade;
    }
}

version (unittest)
{
    import engine.assets.animation : Marker;
    import engine.client.view.animator : Animator;
    import engine.client.view.animatortest : frame, running, sampleBones, sampleSet;
    import engine.core.math : Vec3;
    import engine.game.unit : Body;
}

unittest // Thirty physical steps, irrespective of how many pictures show them.
{
    Body a, b;
    b.position = Vec3(7 * frame, 0, 0.1);    // the grade adds no horizontal yards
    foreach (rate; [30, 60, 144])
    {
        auto body = Animator(sampleBones, sampleSet, 0, 1);
        body.travel.grounded(a, a, 0); // begin tracking before the first tick
        body.act(Motion.strikeOneHand);
        uint taken;
        foreach (i; 1 .. rate / 2 + 1)
        {
            while (taken < i * 60 / rate)
            {
                body.travel.grounded(a, b);
                taken++;
            }
            body.advance(running(7), 1.0f / rate);
            if (taken)
                assert(abs(body.intoBase - taken * 1000.0 / 60) < 0.001);
        }
        assert(abs(body.intoAction - 500) < 0.001);
        body.advance(running(-7), 1.0f / rate);   // no sample
        assert(body.baseMotion == Motion.run && abs(body.intoBase - 500) < 0.001);
        body.travel.grounded(b, b);               // pushing against a wall
        body.advance(running(7), frame);
        assert(body.baseMotion == Motion.idle && !body.steps);
        auto ready = running(7);
        ready.atEase = Motion.readyOneHand;
        body.advance(ready, frame);
        assert(body.baseMotion == Motion.readyOneHand && !body.steps);
    }
}

unittest // Offline fractions, then a reversal across a single picture and an owner correction.
{
    auto set = sampleSet;
    set.entries[Motion.back].groundSpeed = 7;
    auto body = Animator(sampleBones, set, 0, 1);
    Body a, b;
    b.position.x = 7 * frame;
    body.travel.grounded(a, b, frame / 4);
    body.advance(running(7), frame / 4);
    assert(abs(body.intoBase - 1000.0 / 240) < 0.001);
    body.travel.grounded(a, b, frame * 0.75f);
    body.travel.grounded(b, a);
    body.advance(running(-7), frame * 1.75f);
    assert(body.baseMotion == Motion.back && abs(body.intoBase - 1000.0 / 30) < 0.001);
    a.position.x = 8; // new origin after replay
    b.position.x = 8 + 7 * frame;
    body.travel.grounded(a, b);
    body.advance(running(7), frame);
    assert(abs(body.intoBase - 50) < 0.001);
}

unittest // Freeze across a picture without a sample, then across part of a second tick.
{
    auto body = Animator(sampleBones, sampleSet, 0, 1);
    Body a, b;
    b.position.x = 7 * frame;
    body.travel.grounded(a, b);
    body.advance(running(7), frame);
    body.act(Motion.strikeOneHand);
    body.freeze(25);
    body.advance(running(7), 0.005);
    body.travel.grounded(a, b);
    body.travel.grounded(a, b);
    body.advance(running(7), 2 * frame - 0.005f);
    assert(abs(body.intoBase - 25) < 0.001 && abs(body.intoAction - 1000.0 / 120) < 0.001);
    body.travel.grounded(a, b);
    body.advance(running(7), frame);
    assert(abs(body.intoBase - 1000.0 / 24) < 0.001 && abs(body.intoAction - 25) < 0.001);
}

unittest // No pace means elapsed time. At a slow clip speed, count every contact across wraps.
{
    auto set = sampleSet;
    auto body = Animator(sampleBones, set, 0, 1);
    Body a, b;
    b.position.x = 7 * frame;
    body.travel.grounded(b, a);
    body.advance(running(-7), frame);
    body.advance(running(-7), frame);
    assert(body.baseMotion == Motion.back && abs(body.intoBase - 1000.0 / 30) < 0.001);
    Clip clip;
    clip.length = 5;
    clip.markers = [Marker("step", 1), Marker("step", 4)];
    set.entries[Motion.run].variations = [clip];
    body.travel.grounded(a, b);
    body.advance(running(7), frame);
    assert(body.steps == 7); // 1, 4, 6, 9, 11, 14 and 16 ms
}

unittest // An idle observer crossing a Track boundary uses exactly the same clock as an idle owner.
{
    auto owner = Animator(sampleBones, sampleSet, 0, 1);
    auto observer = Animator(sampleBones, sampleSet, 0, 1);
    Body body, interpolated;
    interpolated.position.x = float.epsilon; // stationary interpolated endpoints can differ in the last bit
    foreach (_; 0 .. 60)
    {
        owner.travel.grounded(body, body);
        observer.travel.grounded(body, interpolated, frame / 3);
        observer.travel.grounded(interpolated, body, frame * 2 / 3);
        owner.advance(running(0), frame);
        observer.advance(running(0), frame);
        assert(owner.intoBase == observer.intoBase);
    }
}

unittest // Eight milliseconds of the last grounded tick are frozen. Air and action have independent clocks.
{
    auto set = sampleSet;
    import engine.assets.animation : BoneMotion;
    Clip clip = {length: 1000, bones: new BoneMotion[sampleBones.length]};
    clip.markers = [Marker("step", 8), Marker("step", 9)];
    set.entries[Motion.run].variations = [clip];
    Body a, b, c;
    b.position.x = 7 * frame;
    c.medium = Medium.air;
    auto body = Animator(sampleBones, set, 0, 1);
    body.act(Motion.strikeOneHand);
    body.freeze(8);
    body.travel.grounded(a, b);
    body.travel.grounded(b, c);
    Showing up = {medium: Medium.air, takesOff: true};
    body.advance(up, 2 * frame);
    assert(body.steps == 1); // 16.667 - 8 = 8.667 ms. The second marker was never reached.
    assert(body.baseMotion == Motion.jumpUp && abs(body.intoBase - 1000.0 / 60) < 0.001);
    assert(abs(body.intoAction - (2000.0 / 60 - 8)) < 0.001);
    up.takesOff = false;
    body.advance(up, frame);
    assert(body.steps == 0 && abs(body.intoBase - 2000.0 / 60) < 0.001);
}
