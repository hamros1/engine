/// The base of a pose, under any strike, cast or flinch.
module engine.client.view.locomotion;

import engine.assets.animation : Clip;
import engine.client.camera : shortWay;
import engine.client.view.channel : Channel, stepsIn;
import engine.client.view.motions : Motion, MotionSet, onFoot;
import engine.client.view.showing : Showing;
import engine.core.random : Random;
import engine.game.unit : Medium;
import std.algorithm : clamp, max;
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

    uint advance(const Showing unit, float speed, float seconds, float elapsed, ref Random random)
    {
        turnHips(unit, speed, elapsed);
        const motion = chooseBase(unit, speed);
        if (motion != base.motion)
            change(motion, random);
        else if (unit.takesOff && motion == Motion.jumpUp)
            base.start(base.clip, motion, base.loops, 0);
        const pace = set.entries[motion].groundSpeed;
        base.rate = pace > 0 && speed > 0.1f ? speed / pace : 1;
        const from = base.time;
        const again = base.advance(seconds);
        const steps = pace > 0 || motion == Motion.landRunning || motion == Motion.landStanding ? stepsIn(*base.clip, from, base.time, again) : 0;
        if (again && motion == Motion.idle)
            begin(base, Motion.idle, 0, random);
        inAir = unit.medium == Medium.air;
        return steps;
    }

    private Motion chooseBase(const Showing unit, float speed)
    {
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
        if (turnedFor > 0)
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
