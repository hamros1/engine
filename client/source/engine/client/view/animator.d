/// Moves the body of one unit: which clips it plays, how they follow each other, and where its hips point.
module engine.client.view.animator;

import engine.assets.animation : Bone, BoneRole, Clip, Marker;
import engine.client.camera : shortWay;
import engine.client.view.bodypose : below, BodyPose, mix, sample, take, toMatrices;
import engine.client.view.channel : Channel, holdAt, stepsIn;
import engine.client.view.motions : isMelee, isReady, Motion, MotionSet, onFoot;
import engine.core.math : Mat4, Vec3;
import engine.core.random : Random;
import engine.game.unit : Medium;
import std.algorithm : clamp, max, min;
import std.math : abs, atan2, cos, exp, floor, PI, sin, sqrt;

/// What the animation needs to know of a unit. Nothing here is decided by it.
struct Showing
{
    Vec3 velocity;
    float facing = 0;
    Medium medium;
    bool alive = true;
    bool stunned;
    Motion atEase = Motion.idle;        /// or a ready stance while it attacks
    bool steered;                       /// the player turns it right now, so its feet wait
    int turning;                        /// by the keys: 1 to the left, -1 to the right
}

/// By bone: a finger of a hand that holds something.
bool[] closedFingers(const Bone[] bones, bool right, bool left)
{
    auto closed = new bool[bones.length];
    if (right)
        closed[] |= below(bones, BoneRole.rightFinger)[];
    if (left)
        closed[] |= below(bones, BoneRole.leftFinger)[];
    return closed;
}

private enum float quarter = PI / 2, eighth = PI / 4;

struct Animator
{
    private const(Bone)[] bones;
    private const(MotionSet)* set;
    private bool[] upper;           /// by bone: belongs to the spine
    private bool[] closed;          /// by bone: a finger around something
    private BodyPose grip;
    private Random random;
    private Channel base;           /// the whole body
    private Channel action;         /// a strike or a cast over it
    private float actionShare = 0;  /// how much of the action is shown
    private float legShare = 0;     /// how much of it the legs show: all while standing, nothing on the move
    private bool acting, inAir, turnsLeft;
    private float turnedFor = 0;    /// seconds for which the feet still show that they turn
    private float hips_ = 0, spin = 0;
    private float straighten = 0;   /// seconds left to swing back from going sideways
    private BodyPose pose, over;
    private uint serial, current, queued;
    private uint request, nextRequest;      /// only for predicted strikes
    private bool hasNext;
    private Motion next;            /// waits for the strike that still runs
    private const(Clip)* wound;     /// fades over all that is shown
    private float woundTime = 0;
    private bool woundAll;          /// on the whole body
    const(Marker)[] reached;        /// moments of the strike that passed in the last advance
    uint steps;                     /// feet that came down in it, while going

    this(const(Bone)[] bones, const(MotionSet)* set, float facing, ulong seed)
    {
        this.bones = bones;
        this.set = set;
        upper = below(bones, BoneRole.spine);
        random = Random(seed);
        hips_ = facing;
        begin(base, Motion.idle, 0);
    }

    /// Which hands hold something.
    void hold(bool right, bool left)
    {
        closed = closedFingers(bones, right, left);
        sample(set.entries[Motion.grip].variations[0], 0, grip);
    }

    /// Where to turn the body, in radians. The spine makes up for the difference to the facing.
    float hips() const { return hips_; }

    private float pause = 0;
    private bool held;

    bool timed() const { return held || action.contact != 0; }

    /// Keep blending into one frame. Only the displayed cast determines how long it lasts.
    void aimAtMarker(Motion motion, uint number = 0)
    {
        begin(motion, number);
        held = true;
        uint hit;
        action.time = holdAt(*action.clip, hit);
        action.rate = 0;
    }

    /// Resume the chosen variation in place. A launch without a wind-up still takes over immediately.
    void actTimed(Motion motion, uint swingMs, uint holdMs, uint number = 0)
    {
        if (!held || !shows(motion))
            begin(motion, number);
        held = false;
        action.timeStrike(swingMs, holdMs);
    }

    void releaseHit() { action.released = true; }

    /// Only playback pauses. The unit may still move, turn, be stunned or die.
    void freeze(uint ms) { pause = ms; }

    /// Shows this once, or for as long as it loops until stopAction. The legs go on running if the unit does.
    /// A strike does not cut off another: the first runs at twice its speed and the newest waits.
    uint act(Motion motion, uint number = 0)
    {
        if (timed)
            return 0;
        if (acting && isMelee(action.motion) && isMelee(motion) && !action.ended)
        {
            action.rate = 2;
            next = motion;
            nextRequest = number;
            hasNext = true;
            queued = ++serial;
            return queued;
        }
        begin(motion, number);
        return current;
    }

    /// Independent of network requests. A queued strike keeps its number when it begins.
    uint[2] strikes() const
    {
        return [acting ? current : 0, hasNext ? queued : 0];
    }

    /// Milliseconds into the strike or cast over the legs, or -1.
    float intoAction() const { return acting ? action.time : -1; }

    /// Milliseconds into what the whole body does.
    float intoBase() const { return base.time; }

    /// Is that what it does now?
    bool shows(Motion motion) const { return acting && action.motion == motion; }

    /// The rest of the strike at half speed, because it met nothing.
    void swingThrough()
    {
        if (acting && !timed && isMelee(action.motion))
            action.rate = 0.5f;
    }

    /// A hit taken. It only tinges what is shown, from three quarters down to nothing, and interrupts nothing.
    void flinch(Motion motion, const Showing unit)
    {
        if (!unit.alive)
            return;
        const entry = &set.entries[motion];
        wound = &entry.variations[random.below(cast(uint) entry.variations.length)];
        woundTime = 0;
        const stands = unit.velocity.x == 0 && unit.velocity.y == 0 && unit.medium == Medium.ground;
        woundAll = motion == Motion.flinch && stands || !acting && (base.motion == Motion.idle || isReady(base.motion));
    }

    /// A refusal must not cancel an intervening action or let a queued strike play later.
    void refused(uint number)
    {
        if (hasNext && nextRequest == number)
        {
            hasNext = false;
            action.rate = 1;
        }
        if (acting && request == number)
        {
            if (hasNext)
                begin(next, nextRequest, queued);
            else
                stopAction();
        }
    }

    private void begin(Motion motion, uint number, uint strike = 0)
    {
        current = strike ? strike : ++serial;
        request = number;
        hasNext = false;
        const entry = &set.entries[motion];
        const which = random.below(cast(uint) entry.variations.length);
        if (actionShare <= 0)
            action = Channel.init;
        action.start(&entry.variations[which], motion, entry.loops, 0);
        acting = true;
    }

    void stopAction()
    {
        if (timed)
            action.rate = 0; // Fade from the cancelled pose without advancing across the marker.
        action.contact = 0;
        held = acting = hasNext = false;
    }

    void advance(const Showing unit, float seconds)
    {
        reached = null;
        const elapsed = seconds;
        if (!unit.alive || unit.stunned)
        {
            stopAction();
            pause = 0;
        }
        if (pause > 0)
        {
            const skipped = min(pause, seconds * 1000);
            pause -= skipped;
            seconds = max(0, seconds - skipped / 1000);
        }
        woundTime += seconds * 1000;
        if (wound && woundTime >= wound.length)
            wound = null;
        const vertical = Vec3(unit.velocity.x, unit.velocity.y, 0);
        const speed = sqrt(vertical.x * vertical.x + vertical.y * vertical.y);
        turnHips(unit, speed, elapsed);
        const motion = chooseBase(unit, speed);
        if (motion != base.motion)
            change(motion);
        const pace = set.entries[motion].groundSpeed;
        base.rate = pace > 0 && speed > 0.1f ? speed / pace : 1;
        const from = base.time;
        const again = base.advance(seconds);
        steps = pace > 0 || motion == Motion.landRunning || motion == Motion.landStanding ? stepsIn(*base.clip, from, base.time, again) : 0;
        if (again && motion == Motion.idle)
            begin(base, Motion.idle, 0);
        inAir = unit.medium == Medium.air;

        if (action.clip)
        {
            if (action.contact)
            {
                if (!action.holdBeforeHit(seconds, elapsed))
                    stopAction();
            }
            else
                action.advance(seconds);
            if (acting && !held && !action.loops)
                reached = action.passed;
            if (action.ended && hasNext)
                begin(next, nextRequest, queued);
            else if (action.ended)
                acting = false;
            const step = seconds * 1000 / max(1, action.clip.blend);
            actionShare = clamp(actionShare + (acting ? step : -step), 0, 1);
            const still = speed < 0.1f && unit.medium == Medium.ground && turnedFor <= 0;
            legShare = actionShare <= step ? still : clamp(legShare + (still ? step : -step), 0, 1);
        }
    }

    /// The matrix of each bone, for a body turned by hips.
    void show(const Showing unit, ref Mat4[] matrices)
    {
        base.evaluate(pose);
        if (actionShare > 0)
        {
            action.evaluate(over);
            foreach (i, ref joint; pose.joints)
                mix(joint, over.joints[i], upper[i] ? actionShare : actionShare * legShare);
        }
        if (wound)
        {
            sample(*wound, woundTime, over);
            const left = 1 - woundTime / wound.length;
            foreach (i, ref joint; pose.joints)
                if (woundAll || upper[i])
                    mix(joint, over.joints[i], 0.75f * left * left * (3 - 2 * left));
        }
        if (closed.length)
            take(pose, grip, closed);
        const off = unit.alive ? shortWay(unit.facing - hips_) : 0;
        const spine = clamp(off / 2, -eighth, eighth);      // half for the back, the rest for the head
        toMatrices(bones, pose, spine, clamp(off - spine, -eighth, eighth), matrices);
    }

    private Motion chooseBase(const Showing unit, float speed)
    {
        if (!unit.alive)
            return Motion.dead;
        if (unit.stunned)
            return Motion.stunned;
        if (unit.medium == Medium.air)
        {
            if (!inAir)
                return unit.velocity.z > 0 ? Motion.jumpUp : Motion.fall;
            return base.motion == Motion.jumpUp && base.ended ? Motion.jumpOn : base.motion;
        }
        const backwards = speed > 0.1f && unit.velocity.x * cos(unit.facing) + unit.velocity.y * sin(unit.facing) < -0.35f * speed;
        const going = onFoot(speed, backwards);
        if (inAir && (base.motion == Motion.jumpUp || base.motion == Motion.jumpOn || base.motion == Motion.fall))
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
    private void change(Motion motion)
    {
        const goes = set.entries[motion].groundSpeed > 0 && set.entries[base.motion].groundSpeed > 0 && base.loops;
        begin(base, motion, goes ? base.time / base.clip.length : 0);
    }

    private void begin(ref Channel channel, Motion motion, float phase)
    {
        const entry = &set.entries[motion];
        size_t which;
        if (motion == Motion.idle && channel.clip && channel.motion == Motion.idle)
            which = pick(entry.variations);
        const clip = &entry.variations[which];
        if (channel.clip is clip && channel.motion == motion)
            return;
        channel.start(clip, motion, entry.loops, phase * clip.length);
    }

    private size_t pick(const(Clip)[] variations)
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
            hips_ = unit.facing;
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
                hips_ = unit.facing;
                spin = 0;
            }
        }

        const off = shortWay(unit.facing - hips_);
        float turned = off - clamp(off, -quarter, quarter);
        if (!sideways && !unit.steered)
        {
            enum float catchUp = 35;    // radians a second. WoW's depends on the frame rate; at 60 it takes three frames
            turned = clamp(off, -max(catchUp * seconds, abs(turned)), max(catchUp * seconds, abs(turned)));
        }
        hips_ = shortWay(hips_ + turned);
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
        const off = clamp(shortWay(hips_ - facing), -quarter, quarter) - aside;
        const change = seconds * (spin + quickness * off), fade = exp(-quickness * seconds);
        hips_ = shortWay(facing + aside + (off + change) * fade);
        spin = (spin - quickness * change) * fade;
    }
}

version (unittest)
    import engine.client.view.animatortest : sampleBones, sampleSet, frame, running, after, handOf, legOf;

unittest // Refuse the queued strike, the first strike, or a request that no longer owns either.
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    animator.act(Motion.strikeOneHand, 1);
    animator.act(Motion.strikeOffHand, 2);
    animator.refused(2);
    assert(animator.shows(Motion.strikeOneHand) && !animator.hasNext && animator.action.rate == 1);
    animator.act(Motion.strikeOffHand, 3);
    animator.refused(1);
    assert(animator.shows(Motion.strikeOffHand) && !animator.hasNext);
    animator.refused(2);
    assert(animator.shows(Motion.strikeOffHand));
    animator.refused(3);
    assert(!animator.acting);
}

unittest // a second strike waits while the first hurries; each marker is passed once; a miss ends slowly
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    string[] names;
    void pass(uint frames)
    {
        foreach (i; 0 .. frames)
        {
            animator.advance(running(0), frame);
            foreach (marker; animator.reached)
                names ~= marker.name;
        }
    }
    animator.act(Motion.strikeOneHand);
    pass(12);                                   // 200 ms
    assert(names == ["react"]);
    animator.act(Motion.strikeOffHand);
    pass(13);                                   // 200 + 433 at twice the speed
    assert(names == ["react", "hit"] && animator.action.motion == Motion.strikeOneHand);
    pass(12);                                   // over at 400 ms after the second blow
    assert(animator.action.motion == Motion.strikeOffHand && names == ["react", "hit"]);
    pass(26);
    assert(names.length == 4);
    animator.swingThrough();
    const before = animator.action.time;
    pass(6);
    assert(abs(animator.action.time - before - 50) < 0.1);
}

unittest // a flinch begins at three quarters and is gone when its clip ends. On the run only the upper body shows it
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(0), 60);
    animator.flinch(Motion.flinch, running(0));
    Mat4[] m;
    animator.show(running(0), m);
    assert(abs(legOf(m) - 0.75f * Motion.flinch) < 0.26 && abs(handOf(m) - legOf(m)) < 1e-5);
    after(animator, running(0), 61);
    assert(animator.wound is null);
    after(animator, running(7), 30);
    animator.flinch(Motion.flinchFighting, running(7));
    animator.show(running(7), m);
    assert(legOf(m) <= Motion.run + 1 && handOf(m) > Motion.run + 1);
    Showing dead = {alive: false};
    animator.wound = null;
    animator.flinch(Motion.flinch, dead);
    assert(animator.wound is null);
}

unittest // sideways, backwards and standing
{
    foreach (rate; [30, 150])
    {
        auto animator = Animator(sampleBones, sampleSet, 0, 1);
        Showing left = {velocity: Vec3(0, 7, 0)};
        foreach (i; 0 .. rate / 10)
            animator.advance(left, 1.0f / rate);
        // after a tenth of a second at 20 a second, (1 + 2) / e^2 of the way is left
        assert(abs(animator.hips - quarter * (1 - 3 * exp(-2.0f))) < 1e-4);       // the same at any frame rate
        Showing backLeft = {velocity: Vec3(-3, 3, 0)};
        foreach (i; 0 .. rate)
            animator.advance(backLeft, 1.0f / rate);
        assert(abs(animator.hips + eighth) < 1e-3 && animator.base.motion == Motion.back);
    }
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing looks = {facing: 1.5, steered: true};
    after(animator, looks, 30);
    assert(animator.hips == 0 && animator.base.motion == Motion.idle);          // the back and the head do it
    looks.facing = 1.7;
    after(animator, looks, 1);
    assert(abs(animator.hips - (1.7 - quarter)) < 1e-5 && animator.base.motion == Motion.turnLeft);
    looks.steered = false;
    after(animator, looks, 4);
    assert(abs(animator.hips - 1.7) < 1e-4);                                    // let go, and the feet catch up
    after(animator, looks, 10);
    assert(animator.base.motion == Motion.idle);
    looks.turning = -1;
    looks.steered = true;
    after(animator, looks, 1);
    assert(animator.base.motion == Motion.turnRight);
}

unittest // jumping, landing on the run, falling off something, dying
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing air = {velocity: Vec3(7, 0, 5), medium: Medium.air};
    after(animator, air, 1);
    assert(animator.base.motion == Motion.jumpUp);
    after(animator, air, 70);
    assert(animator.base.motion == Motion.jumpOn);
    after(animator, running(7), 1);
    assert(animator.base.motion == Motion.landRunning);
    after(animator, running(7), 70);
    assert(animator.base.motion == Motion.run);
    air.velocity.z = -1;
    after(animator, air, 1);
    assert(animator.base.motion == Motion.fall);
    after(animator, running(0), 1);
    assert(animator.base.motion == Motion.landStanding);
    Showing dead = {alive: false};
    assert(abs(legOf(after(animator, dead, 200)) - Motion.dead - 1) < 1e-4);    // and stays down
}

unittest // Holding a variation leaves the legs running. The thrust resumes that same clip.
{
    auto set = sampleSet;
    import engine.assets.animation : BoneMotion;
    Clip clip = {length: 1000, weight: 1, bones: new BoneMotion[4], markers: [Marker("swing", 300), Marker("hit", 400)]};
    set.entries[Motion.strikeDagger].variations = [clip, clip];
    auto a = Animator(sampleBones, set, 0, 1);
    a.aimAtMarker(Motion.strikeDagger);
    const chosen = a.action.clip;
    const first = after(a, running(7), 12), second = after(a, running(7), 6);
    assert(legOf(second) > legOf(first) && handOf(first) == handOf(second));
    const before = a.random;
    a.actTimed(Motion.strikeDagger, 100, 500);
    assert(a.random == before); // no second draw even if it would pick the same variation
    assert(a.action.clip is chosen && a.intoAction == 300 && handOf(after(a, running(7), 0)) == handOf(second));
}
