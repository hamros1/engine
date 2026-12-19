/// Moves the body of one unit: which clips it plays, how they follow each other, and where its hips point.
module engine.client.view.animator;

import engine.assets.animation : Bone, BoneRole, Clip, Marker;
import engine.client.camera : shortWay;
import engine.client.view.bodypose : below, BodyPose, mix, sample, take, toMatrices;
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

/// One clip running, fading in over whatever was shown before it.
private struct Channel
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

/// How many feet come down between two moments of a clip, the second included. Again: it began anew between them.
private uint stepsIn(const ref Clip clip, float from, float to, bool again) pure nothrow @nogc @safe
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
    float hips() const
    {
        return hips_;
    }

    /// Shows this once, or for as long as it loops until stopAction. The legs go on running if the unit does.
    /// A strike does not cut off another: the first runs at twice its speed and the newest waits.
    void act(Motion motion, uint number = 0)
    {
        if (acting && isMelee(action.motion) && isMelee(motion) && !action.ended)
        {
            action.rate = 2;
            next = motion;
            nextRequest = number;
            hasNext = true;
            return;
        }
        begin(motion, number);
    }

    /// Milliseconds into the strike or cast over the legs, or -1.
    float intoAction() const
    {
        return acting ? action.time : -1;
    }

    /// Milliseconds into what the whole body does.
    float intoBase() const
    {
        return base.time;
    }

    /// Is that what it does now?
    bool shows(Motion motion) const
    {
        return acting && action.motion == motion;
    }

    /// The rest of the strike at half speed, because it met nothing.
    void swingThrough()
    {
        if (acting && isMelee(action.motion))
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
                begin(next, nextRequest);
            else
                stopAction();
        }
    }

    private void begin(Motion motion, uint number)
    {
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
        acting = hasNext = false;
    }

    void advance(const Showing unit, float seconds)
    {
        reached = null;
        woundTime += seconds * 1000;
        if (wound && woundTime >= wound.length)
            wound = null;
        const vertical = Vec3(unit.velocity.x, unit.velocity.y, 0);
        const speed = sqrt(vertical.x * vertical.x + vertical.y * vertical.y);
        turnHips(unit, speed, seconds);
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

        if (!unit.alive || unit.stunned)
            acting = hasNext = false;
        if (action.clip)
        {
            action.advance(seconds);
            if (acting && !action.loops)
                reached = action.passed;
            if (action.ended && hasNext)
                begin(next, nextRequest);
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
{
    import engine.assets.animation : BoneMotion, Track;
    import engine.client.view.motions : MotionDef;
    import engine.core.math : length;
    import std.traits : EnumMembers;

    /// Root, a leg, a spine and a hand. In each clip the leg and the hand stand at the number of the motion, plus the share of the clip.
    package const(Bone)[] sampleBones()
    {
        return [Bone(-1, Vec3.init, BoneRole.root), Bone(0), Bone(0, Vec3.init, BoneRole.spine), Bone(2)];
    }

    package MotionSet* sampleSet()
    {
        MotionDef[] defs;
        Clip[] clips;
        foreach (motion; EnumMembers!Motion)
        {
            const number = cast(uint) motion;
            MotionDef def = {motion: motion, clip: number, loops: motion <= Motion.turnRight || motion == Motion.jumpOn};
            def.groundSpeed = motion == Motion.run ? 7 : motion == Motion.walk ? 2.5 : 0;
            defs ~= def;
            Clip clip = {number: number, length: 1000, blend: 100, weight: 1};
            const line = Track!Vec3([0, 1000], [Vec3(number, 0, 0), Vec3(number + 1, 0, 0)]);
            clip.bones = [BoneMotion.init, BoneMotion(line), BoneMotion.init, BoneMotion(line)];
            if (isMelee(motion))
                clip.markers = [Marker("react", 100), Marker("hit", 400)];
            clips ~= clip;
        }
        return new MotionSet(defs, clips);
    }

    private enum float frame = 1.0f / 60;

    private Showing running(float speed)
    {
        Showing unit = {velocity: Vec3(speed, 0, 0)};
        return unit;
    }

    private Mat4[] after(ref Animator animator, const Showing unit, uint frames)
    {
        Mat4[] matrices;
        foreach (i; 0 .. frames)
            animator.advance(unit, frame);
        animator.show(unit, matrices);
        return matrices;
    }

    private float legOf(const Mat4[] m)
    {
        return m[1].at(0, 3);
    }

    private float handOf(const Mat4[] m)
    {
        return m[3].at(0, 3);
    }
}

unittest // a strike on the run: the legs run on, and neither starting nor stopping to run makes the strike leap
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(7), 60);
    animator.act(Motion.strikeOneHand);
    auto m = after(animator, running(7), 12);       // 200 ms
    assert(abs(handOf(m) - (Motion.strikeOneHand + 0.2)) < 0.01);
    assert(legOf(m) >= Motion.run && legOf(m) <= Motion.run + 1);

    float before = handOf(m);
    foreach (i; 0 .. 45)
    {
        m = after(animator, running(i < 20 ? 0 : 7), 1);
        if (i < 30)
        {
            assert(abs(handOf(m) - before - 1.0 / 60) < 1e-3);
            before = handOf(m);
        }
        if (i == 19)
            assert(abs(legOf(m) - handOf(m)) < 1e-3);       // standing, the legs take part
        if (i == 29)
            assert(legOf(m) <= Motion.run + 1);
    }
    m = after(animator, running(7), 20);
    assert(handOf(m) <= Motion.run + 1);                    // over, and the arms run again
}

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

unittest // the same foot stays down between walking and running, and the pace follows the speed
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(7), 75);
    const ran = legOf(after(animator, running(7), 15)) - Motion.run;
    const walks = after(animator, running(2.5), 30);            // half a second later
    const expected = ran + 0.5f - floor(ran + 0.5f);
    assert(abs(legOf(walks) - Motion.walk - expected) < 0.02);
    const slowed = legOf(after(animator, running(5), 15)) - Motion.walk;       // twice as fast: half a round in a quarter second
    assert(abs(shortWay((slowed - expected - 0.5f) * 2 * cast(float) PI)) < 0.15);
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

unittest // running straight the hips do not lag behind a turn; after going sideways they swing back first
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing unit = {velocity: Vec3(0, 7, 0), facing: quarter, steered: true};
    after(animator, unit, 1);
    assert(abs(animator.hips - quarter) < 1e-5);
    unit.velocity = Vec3(7, 0, 0);
    after(animator, unit, 60);
    assert(abs(animator.hips) < 1e-3);
    unit.velocity = Vec3(0, 7, 0);
    after(animator, unit, 1);
    assert(animator.hips < quarter / 2);
    after(animator, unit, 30);
    assert(abs(animator.hips - quarter) < 1e-5);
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

unittest // the fingers close around what a hand holds, and only those of that hand
{
    const bones = sampleBones ~ [Bone(3, Vec3.init, BoneRole.rightFinger), Bone(4), Bone(3, Vec3.init, BoneRole.leftFinger)];
    assert(closedFingers(bones, true, false) == [false, false, false, false, true, true, false]);
    assert(closedFingers(bones, false, true) == [false, false, false, false, false, false, true]);
}

unittest // many changes in a short time never make a bone leap
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    float before = legOf(after(animator, running(0), 30));
    Random random = Random(3);
    foreach (i; 0 .. 600)
    {
        const speeds = [0f, 2.5f, 7, 12];
        const now = legOf(after(animator, running(speeds[random.below(4)]), 1));
        // at most 4 from idle to the fastest run, 1.5 / 100 ms at the steepest of the curve, and the loops begin again at one less
        assert(abs(now - before) < 4 * 1.5 / 6 + 1.1);
        before = now;
    }
}
